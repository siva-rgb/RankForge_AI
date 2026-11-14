# RankForge AI — Technical Design Document (TDD)

| Field | Value |
|---|---|
| Document version | 0.1 (Draft) |
| Date | 2026-11-14 |
| Status | For review |
| Inputs | `project_spec.md`, `docs/BRD.md` |

---

## 1. Purpose & Design Principles

This document turns the BRD into a buildable architecture. It keeps the core ideas of `project_spec.md`: GraphRAG grounding, a multi-agent generation pipeline, symbolic verification, misconception-engineered distractors, and IRT/BKT adaptivity. It also **phases the infrastructure**, so the team ships an MVP quickly and adds heavier components only when data shows they are needed.

**Principles**

1. **Exam-agnostic core, exam-specific packs.** No `if exam == "NEET"` in core code. Exams, question types, and scoring are plugins and config.
2. **Code computes, LLM writes.** For anything numerical, the authoritative answer comes from executed code, never from model text.
3. **Every artifact is traceable.** Each question stores its sources, prompts and model versions, verification output, and review history.
4. **Async by default.** Students consume a pre-verified pool; the generation path is separate from the serving path.
5. **Swappable infrastructure behind interfaces.** Graph store, vector store, sandbox, and LLM provider each sit behind a repository/adapter, so the MVP choice (e.g., Postgres graph tables) can be replaced (e.g., by Neo4j) without touching business logic.
6. **Boring technology first.** One relational database for as long as possible.

---

## 2. System Context

```mermaid
flowchart LR
    Student((Student<br/>Web/PWA)) --> CDN[CDN]
    CDN --> FE[Next.js Frontend]
    FE --> API[FastAPI Core API]
    SME((SME Reviewer)) --> ADM[Admin / Review Console]
    Admin((Content Ops)) --> ADM
    ADM --> API

    API --> PG[(PostgreSQL<br/>+ pgvector)]
    API --> RD[(Redis<br/>cache / queue)]
    API --> S3[(Object Storage<br/>docs, images)]

    subgraph Content & Generation Plane
      ING[Ingestion Workers] --> PG
      ING --> S3
      GEN[Generation Workers<br/>LangGraph] --> PG
      GEN --> SBX[Code Sandbox Service]
      CAL[Calibration Jobs<br/>IRT / BKT] --> PG
    end

    RD --> GEN
    RD --> ING
    GEN --> LLM[LLM Gateway]
    ING --> LLM
    ING --> OCR[OCR: Mathpix / Nougat]
    LLM --> ANTH[Claude API]
    LLM -.later.-> OSS[Self-hosted fine-tuned models]
    GEN --> OBS[Langfuse tracing]
    API --> PAY[Payment Gateway]
    API --> OTP[SMS OTP Provider]
```

There are two planes:
- **Serving plane** (latency-sensitive): Frontend → Core API → Postgres/Redis.
- **Content plane** (throughput-oriented, async): ingestion, generation, verification, calibration.

---

## 3. Phased Architecture Decisions

The spec's end-state stack is correct for scale, but too heavy to launch with. This table records what we build now and what triggers a change.

| Concern | MVP (Phases 0–3) | End-state (Phase 4+) | Trigger to evolve |
|---|---|---|---|
| Knowledge graph | Postgres tables (`syllabus_nodes`, `concept_edges`) + recursive CTEs | Neo4j | Graph > ~1M edges, or traversal queries > 200 ms p95, or need for graph algorithms (community detection, path ranking) |
| Vector store | `pgvector` (HNSW) in the same Postgres | Qdrant / Milvus | > 10M vectors or vector QPS starts hurting OLTP latency |
| Code sandbox | Dedicated sandbox service: gVisor/nsjail containers, no network, CPU/mem/time limits | Firecracker microVMs | Sandbox throughput or isolation audit requires it |
| Orchestration | LangGraph `StateGraph` running inside Celery workers | Same, plus LangGraph Platform if needed | — |
| Compute | AWS ECS Fargate (ap-south-1, Mumbai) | AWS EKS | > ~15 services or need for GPU node pools for self-hosted models |
| LLM | Claude API via an internal LLM Gateway | Hybrid: fine-tuned open-weight 7–14B models for bulk work, Claude for critic/hard items | Golden dataset ≥ 50k verified items **and** provider terms cleared **and** eval shows parity |
| Prompt optimisation | Hand-written prompts + offline eval harness | DSPy optimisation | Eval harness stable, ≥ 1k labelled items per category |

---

## 4. Exam-Agnostic Domain Model

### 4.1 Exam Pack

An Exam Pack is a versioned, declarative bundle stored in the repo (`exam_packs/<exam>/`) and loaded into the database by a migration/seed command.

```yaml
# exam_packs/neet_ug/pack.yaml
code: NEET_UG
name: NEET (UG)
conducting_body: NTA
languages: [en]              # later: hi, ta, bn, ...
subjects: [PHY, CHE, BIO]
syllabus_ref: syllabus.yaml  # tree of chapters -> topics -> concepts
question_types: [MCQ_SINGLE, ASSERTION_REASON, STATEMENT_BASED, MATCH_LIST]
grounding_policy:
  BIO: strict_ncert          # generation may only use NCERT-scoped chunks
  PHY: syllabus_bounded
  CHE: syllabus_bounded
patterns:
  - version: "2025"
    duration_min: 180
    sections:
      - {subject: PHY, count: 45, compulsory: true}
      - {subject: CHE, count: 45, compulsory: true}
      - {subject: BIO, count: 90, compulsory: true}
    scoring: {scheme: plus_minus, correct: 4, wrong: -1, unattempted: 0}
```

```yaml
# exam_packs/jee_main/pack.yaml (excerpt)
code: JEE_MAIN
subjects: [PHY, CHE, MAT]
question_types: [MCQ_SINGLE, NUMERICAL_VALUE]
patterns:
  - version: "2025"
    duration_min: 180
    sections:
      - {subject: PHY, parts: [{type: MCQ_SINGLE, count: 20}, {type: NUMERICAL_VALUE, count: 5}]}
      - {subject: CHE, parts: [{type: MCQ_SINGLE, count: 20}, {type: NUMERICAL_VALUE, count: 5}]}
      - {subject: MAT, parts: [{type: MCQ_SINGLE, count: 20}, {type: NUMERICAL_VALUE, count: 5}]}
    scoring:
      MCQ_SINGLE:      {correct: 4, wrong: -1}
      NUMERICAL_VALUE: {correct: 4, wrong: -1, tolerance: exact_integer}
```

> Pattern facts must be re-verified against the official notification every cycle. Content Ops owns this.

### 4.2 Question-Type Plugins

Each question type implements one interface, so new exams (e.g., Banking Data Interpretation sets, Reasoning puzzles) add plugins instead of changing core code.

```python
class QuestionTypePlugin(Protocol):
    code: str                                     # "MCQ_SINGLE", "NUMERICAL_VALUE", "DI_SET"...
    payload_schema: type[BaseModel]               # Pydantic schema of stem/options/answer
    def validate(self, q: QuestionPayload) -> list[ValidationError]: ...
    def score(self, q: QuestionPayload, response: ResponsePayload, rule: ScoringRule) -> Score: ...
    def render_hints(self) -> RenderSpec: ...     # tells the frontend which component to use
    def generation_profile(self) -> GenProfile: ... # which agents apply, e.g. no distractors for NUMERICAL
```

Planned plugins: `MCQ_SINGLE`, `MCQ_MULTI`, `ASSERTION_REASON`, `STATEMENT_BASED`, `MATCH_LIST`, `NUMERICAL_VALUE`, `INTEGER`, `PARAGRAPH_SET` (JEE Adv), `DI_SET` and `PUZZLE_SET` (Banking/Railways, later).

### 4.3 Scoring Engine

A pure function `score_test(pattern_version, responses) -> TestResult` driven by the scoring rules in the pack. It handles negative marking, per-type rules, bonus/dropped questions (when NTA drops a question), and re-scoring when an answer key changes (BR-QA-04).

---

## 5. Component Design

### 5.1 Ingestion & Knowledge Layer

**Pipeline (Celery chain per document):**

```
upload → licence_check → OCR (Mathpix for math/chem, Textract for tables)
      → normalise (Markdown + LaTeX + mhchem) → structural chunking (by heading / sub-topic)
      → syllabus mapping (LLM + embedding similarity → syllabus_node ids)
      → entity & relation extraction (LLM, structured output)
      → embed chunks → upsert graph + vectors → human spot-check sample
```

- **Licence gate:** every `source_document` has `licence_status` (`licensed`, `public_domain`, `pending_legal`, `reference_only`). Chunks from non-cleared sources are never retrievable by the generator.
- **Chunking** follows document structure (chapter → section → sub-topic), not token windows. Max ~1,500 tokens, with heading lineage kept in metadata.
- **PYQs** are ingested as structured items (`pyq_items`) with year, exam, shift, topic tags, and answer key. They are used for style few-shots, as dedup references, and to compute `CO_OCCURS_IN_PYQ` edges.
- **Graph schema (MVP in Postgres):**
  - `syllabus_nodes(id, exam_family, subject, parent_id, level, name, ncert_ref, is_in_syllabus)`. Levels: subject → unit → chapter → topic → concept.
  - `concept_edges(src_id, dst_id, type, weight, evidence)`, where `type ∈ {PREREQUISITE_OF, SHARES_FORMULA_WITH, CO_OCCURS_IN_PYQ, DERIVED_FROM, APPLIES_IN}`.
  - Concepts are shared across exams where valid (e.g., "Ohm's law" serves both NEET and JEE). `exam_node_map` scopes them per exam.
- **Embeddings:** `bge-m3` (self-hosted; multilingual, which helps Hindi/regional expansion) in a 1024-dim pgvector column with an HNSW index. The model is wrapped behind `Embedder` so it can be swapped.
- **Hybrid retrieval** (`KnowledgeRetriever`):
  1. Pick seed node(s) from the job spec.
  2. Run a graph query for a 1–2 hop neighbourhood with edge-type filters (for multi-concept items: two nodes joined by a `SHARES_FORMULA_WITH` path).
  3. Run a vector search restricted to chunks mapped to those nodes, with the grounding policy applied (e.g., NCERT-only for BIO).
  4. Fetch the top-k similar PYQs for style calibration.

### 5.2 Question Generation Pipeline (LangGraph)

```mermaid
flowchart TD
    START([Generation job]) --> A[1. Syllabus Architect<br/>pattern, Bloom level, nodes,<br/>context + 3 PYQ few-shots]
    A --> B[2. Stem Synthesizer<br/>stem + derivation + solution plan]
    B --> R{Numeric?}
    R -- yes --> C[3. Symbolic Verifier<br/>LLM writes SymPy → sandbox executes]
    R -- no --> F[3b. Factual Grounding Check<br/>claim ↔ source-chunk entailment]
    C --> D[4. Distractor Engineer<br/>mutate solution code per misconception]
    F --> D2[4b. Conceptual Distractors<br/>from misconception library]
    D --> E[5. Critic & Guardrail]
    D2 --> E
    E -- fail & retries < 3 --> B
    E -- fail & retries = 3 --> X([Discard + log])
    E -- pass --> G[Dedup check<br/>vector sim vs pool + PYQs]
    G -- duplicate --> X
    G -- unique --> H[Pre-calibrate<br/>initial IRT priors]
    H --> Q([Store as PENDING_REVIEW])
```

**State object (Pydantic, strict):**

```python
class QuestionGenerationState(BaseModel):
    job_id: UUID
    exam_code: str
    pattern_version: str
    question_type: str
    target_difficulty: Literal["easy", "medium", "hard"]
    bloom_level: Literal["remember", "understand", "apply", "analyze", "evaluate"]
    topic_nodes: list[NodeRef]
    context_chunks: list[ChunkRef]
    few_shot_pyqs: list[PyqRef]
    draft: DraftQuestion | None = None          # stem (Markdown+LaTeX), solution steps
    python_code: str | None = None
    verified_answer: VerifiedAnswer | None = None
    distractors: list[Distractor] = []          # each: value/text, misconception_id, mutation_code
    final_options: list[OptionOut] = []
    critic_report: CriticReport | None = None   # rubric scores + is_valid + feedback
    attempts: int = 0
    trace_id: str | None = None
```

**Agent responsibilities & guardrails**

| Agent | Input → Output | Key controls |
|---|---|---|
| 1. Syllabus Architect | Job spec → nodes, chunks, few-shots, blueprint | Deterministic retrieval code; the LLM only picks among retrieved candidates. Rejects nodes with `is_in_syllabus = false`. |
| 2. Stem Synthesizer | Blueprint → `DraftQuestion` | Structured output (JSON schema). Must cite the chunk IDs it used. Units are explicit. |
| 3. Symbolic Verifier | Draft → SymPy script → `VerifiedAnswer` | Script must print one JSON result. Runs in the sandbox (5 s, 256 MB, no network). The answer is the code's output. If the LLM's derivation disagrees with the code, the Critic receives both. |
| 3b. Grounding Check (non-numeric) | Draft → entailment report | Each factual claim is checked against the cited chunks. Any unsupported claim fails. This is critical for NEET Biology. |
| 4. Distractor Engineer | Verified script + misconception library → 3 distractors | Each distractor = a code mutation tied to a `misconception_id` (e.g., `UNIT_KMH_MS`, `SIGN_CONV_LENS`, `MISSING_HALF`). Distractor values must differ from the correct answer and from each other beyond tolerance, and be plausible (same unit/order of magnitude). |
| 5. Critic | Full item → `CriticReport` | Rubric: solvable, single correct, in syllabus, unambiguous wording, distractor plausibility, difficulty match, no answer leakage in the stem. Uses a different prompt (and ideally a different model or effort setting) than the Synthesizer. |

**Misconception library:** a curated table (`misconceptions`) per subject and topic, seeded by SMEs and grown from data (distractors that students pick often become candidates). Each entry has a code, description, the explanation template shown to students, and optional mutation hints for Agent 4.

**Job sources**
- *Pool filler* (scheduler): computes deficits per `exam × subject × topic × difficulty × type` against the target pool distribution and enqueues jobs.
- *On-demand micro-quiz*: first tries the pool. Only if the pool lacks suitable unseen items does it run a low-latency generation job (smaller context, single critic pass), and the result is marked `AUTO_VERIFIED_UNREVIEWED`. Whether such items may be shown before SME review is a product decision: off by default, and enabled per category only once that category's quality metrics clear the threshold.

### 5.3 Code Sandbox Service

- Separate internal service (`sandbox-svc`) with one endpoint: `POST /execute {language: "python", code, timeout_ms, memory_mb}` → `{stdout, stderr, exit_code, duration_ms}`.
- MVP isolation: a pre-warmed pool of gVisor (`runsc`) containers with a read-only root filesystem, **no network**, seccomp, non-root user, CPU 1 vCPU, memory 256 MB, wall-clock 5 s, output capped at 64 KB. Allowed imports: `sympy`, `numpy`, `fractions`, `math`, `json`. Each container is destroyed after one execution.
- Phase 4 option: replace the backend with Firecracker microVMs behind the same API.
- All executions are logged (code hash, result, duration) for audit and for the Critic.
- Alternative considered: the Claude API's server-side code execution tool. Rejected as the *authoritative* verifier, because we need to re-run stored verification code ourselves (re-scoring, audits) in an environment we control. It is acceptable for exploratory prototyping.

### 5.4 LLM Gateway

A thin internal library (`llm_gateway`) that every agent calls. It centralises:

- **Model routing per task** (configurable, initial proposal):

  | Task | Model | Notes |
  |---|---|---|
  | Stem synthesis, verifier code, distractor engineering, critic | `claude-opus-5-5` | Adaptive thinking (always on for this model); tune `output_config.effort` per agent (e.g., `high` for critic/verifier, `medium` for synthesis) |
  | Bulk entity extraction, syllabus tagging, OCR clean-up | `claude-haiku-5-5` | High volume, simpler tasks; validated against an SME-labelled sample |
  | On-demand micro-quiz path | `claude-opus-5-5` at lower effort | Latency-sensitive; measure before choosing a cheaper model |

- **Structured outputs** (`output_config.format` with JSON schemas generated from Pydantic models). Responses are validated again on receipt.
- **Message Batches API** for pool-filler jobs (not latency-sensitive; roughly 50% cheaper). The LangGraph step becomes "submit batch → poll → resume" for those nodes.
- **Prompt caching:** stable system prompts, rubric, and exam-pack instructions go first, with volatile job content last.
- **Refusal handling:** check `stop_reason` before reading content; server-side `fallbacks` enabled.
- **Budgets & metering:** per-job token accounting written to `generation_jobs`, with daily spend caps per pipeline.
- **Provider abstraction:** a `LLMClient` interface, so self-hosted fine-tuned models (Phase 4) can be routed per task without changing agent code.

> **Fine-tuning plan (Phase 4) is gated** on: (a) a legal review of the provider's terms on using model outputs to train other models, (b) ≥ 50k SME-approved items, and (c) an eval showing the fine-tuned model matches the Critic pass rate and SME approval rate of the API pipeline. SFT/DPO data comes from SME-approved vs. rejected items, which naturally yields preference pairs.

### 5.5 Review & Quality Service

- **State machine** for questions:

  `DRAFT → PENDING_REVIEW → (APPROVED → PUBLISHED) | REJECTED | NEEDS_EDIT → PENDING_REVIEW`

  Further transitions: `PUBLISHED → SUSPENDED` (report threshold reached or a stats anomaly) `→ PENDING_REVIEW` or `RETIRED`.
- **Review console:** side-by-side rendered question, sources, verifier code and output, distractor rationale, critic report, and a one-click approve / edit / reject with a reason code. Edits create a new `question_version`.
- **Quality metrics** per category: critic pass rate, SME approval rate, edit rate, post-publish report rate, and IRT misfit. These drive the sampled-review policy (BR-QA-03).
- **Statistical anomaly detection** (nightly): flags items where high-ability students do worse than low-ability ones (negative discrimination). This often signals a wrong key.

### 5.6 Assessment & Adaptive Engine

**IRT (3PL)**

$$P_i(\theta) = c_i + (1-c_i)\,\frac{1}{1+e^{-a_i(\theta-b_i)}}$$

- **Cold start priors:** `b` from the target difficulty and Bloom level (mapped onto a θ scale), `a = 1.0`, `c = 1/k` for k options (`c = 0` for numerical).
- **Calibration:** nightly job fits items that have ≥ 200 responses, using marginal maximum likelihood with priors (library: `girth`/`py-irt`, wrapped). Parameters are versioned in `item_params`.
- **Student ability θ:** per exam × subject, estimated by EAP after each session, and stored with its standard error.

**BKT per skill (syllabus concept)**

For each concept: `p_L0`, `p_T`, `p_G`, `p_S` (defaults per subject, later fitted with EM). After each response:

- correct: $P(L\mid c)=\frac{P(L)(1-S)}{P(L)(1-S)+(1-P(L))G}$
- wrong: $P(L\mid w)=\frac{P(L)S}{P(L)S+(1-P(L))(1-G)}$
- then: $P(L_{t+1}) = P(L\mid\cdot) + (1-P(L\mid\cdot))\,T$

A question tagged with several concepts updates each concept, weighted by tag weight.

**Misconception tracking:** `student_misconception_state(user, misconception_id, count, last_seen, strength)`, with exponential decay. When `strength` passes a threshold, the Remediation Planner enqueues a micro-quiz of items whose *correct* answer requires avoiding that misconception.

**Selection policies (pluggable `Selector` interface)**

| Mode | Policy |
|---|---|
| Full mock test | **Linear fixed-form**, assembled to the pack blueprint (section counts, topic coverage, target difficulty distribution matching the real exam). The real exams are not adaptive, so mocks are not either. |
| Adaptive practice | Maximum Fisher information at the current θ, with *randomesque* exposure control (pick randomly from the top 5), content balancing across topics, and no repeats within N days. |
| Weak-topic micro-quiz | Lowest BKT mastery concepts × difficulty just above θ (desirable difficulty), plus misconception-targeted items. |
| Revision | Spaced repetition over previously-wrong items. |

**Score prediction:** map θ to the expected score on a reference blueprint (a sum over items of $P_i(\theta)$ × marks, minus the negative-marking expectation), and then to a percentile band. The percentile mapping is calibrated against official NTA percentile data where available, and against platform cohort data later. It is always shown as a range.

### 5.7 Test Delivery (Serving Plane)

- On test start, the server assembles the paper (fixed-form selection happens in < 500 ms from indexed pool queries) and returns a **session manifest** with all question payloads for the section. The client then navigates locally, with no network round-trip per question.
- **Autosave:** the client keeps answers in IndexedDB and syncs a batch of events every 10 s and on every answer change (debounced). The server is the source of truth at submit. Timers are server-authoritative (`started_at`, `deadline`), and the client displays local countdown time.
- **Answer keys are never sent before submission.** Solutions are fetched after submit.
- **Event telemetry** (`attempt_events`): `view`, `answer`, `change`, `clear`, `mark_review`, `focus_lost`, with client timestamps. These are used for time-per-question and behaviour analytics.
- **Rendering:** KaTeX + `mhchem`, with server-side pre-rendering to HTML for low-end devices. Images go through the CDN in WebP format with width variants.

---

## 6. Data Model (PostgreSQL)

Core tables (simplified; all include `created_at`, `updated_at`, UUID primary keys).

```
-- Exam configuration
exams(id, code, name, family)                                    -- family: MEDICAL, ENGINEERING, BANKING...
exam_pattern_versions(id, exam_id, version, config_jsonb, active_from, active_to)
subjects(id, code, name)
syllabus_nodes(id, subject_id, parent_id, level, name, ncert_ref, meta_jsonb)
exam_node_map(exam_id, node_id, in_syllabus bool, weightage)
concept_edges(src_id, dst_id, type, weight, evidence_jsonb)

-- Content sources
source_documents(id, title, publisher, licence_status, s3_key, checksum)
chunks(id, document_id, node_ids uuid[], heading_path, content_md, embedding vector(1024), tokens)
pyq_items(id, exam_id, year, shift, payload_jsonb, answer_jsonb, node_ids uuid[], embedding vector(1024))
misconceptions(id, subject_id, code, description, explanation_template, node_ids uuid[])

-- Questions
questions(id, exam_family, primary_node_id, question_type, status, current_version_id, origin)  -- origin: AI_GEN, SME_AUTHORED, LICENSED, PYQ
question_versions(id, question_id, version, payload_jsonb, solution_md, language, embedding vector(1024))
question_options(id, question_version_id, label, content_md, is_correct, misconception_id null)
question_tags(question_id, node_id, weight)
question_exam_eligibility(question_id, exam_id, pattern_version)  -- one item may serve NEET and JEE
question_provenance(question_version_id, chunk_ids uuid[], pyq_ids uuid[], prompt_versions jsonb, model_ids jsonb, trace_id)
question_verifications(question_version_id, kind, code, result_jsonb, passed, sandbox_ms)
item_params(question_id, version, a, b, c, n_responses, fit_stats_jsonb, calibrated_at)

-- Generation & review
generation_jobs(id, kind, spec_jsonb, status, attempts, tokens_in, tokens_out, cost_usd, error, trace_id)
review_tasks(id, question_version_id, reviewer_id, decision, reason_code, notes, decided_at)
question_reports(id, question_id, user_id, reason, details, status)

-- Users & compliance
users(id, phone_e164, email, name, dob, is_minor, locale, status)
guardian_consents(id, user_id, guardian_contact, method, verified_at, revoked_at)
consent_records(id, user_id, purpose, granted bool, policy_version, at)
user_exam_targets(user_id, exam_id, pattern_version, target_date)
subscriptions(id, user_id, plan_id, status, period_start, period_end, gateway_ref)

-- Assessment
test_sessions(id, user_id, exam_id, mode, pattern_version, blueprint_jsonb, started_at, deadline, submitted_at, score_jsonb)
session_items(session_id, position, question_version_id, section)
responses(id, session_id, question_version_id, response_jsonb, is_correct, chosen_option_id, misconception_id, time_ms, changes, marks)
attempt_events(id, session_id, question_version_id, type, client_ts, server_ts, data_jsonb)   -- partitioned by month
student_ability(user_id, exam_id, subject_id, theta, se, updated_at)
student_skill_state(user_id, node_id, p_mastery, n_obs, updated_at)
student_misconception_state(user_id, misconception_id, strength, count, last_seen)
seen_items(user_id, question_id, last_seen_at)
```

Indexing notes: HNSW indexes on the `embedding` columns. Composite index `questions(status, question_type, primary_node_id)`. A partial index on `status = 'PUBLISHED'`. Monthly partitions for `attempt_events` and `responses`.

---

## 7. API Design (Core API, REST/JSON, versioned `/v1`)

| Area | Endpoint | Purpose |
|---|---|---|
| Auth | `POST /v1/auth/otp/request`, `POST /v1/auth/otp/verify`, `POST /v1/auth/google` | Login; JWT access token (15 min) + rotating refresh token |
| Consent | `POST /v1/consent/guardian`, `POST /v1/consent/guardian/verify` | Parental consent flow for minors |
| Catalog | `GET /v1/exams`, `GET /v1/exams/{code}/syllabus` | Exam packs, syllabus tree |
| Profile | `PUT /v1/me/targets` | Target exam(s) and date |
| Practice | `POST /v1/sessions` `{mode, exam, filters}` | Create practice / mock / micro-quiz session → manifest |
| Delivery | `POST /v1/sessions/{id}/events` (batched), `POST /v1/sessions/{id}/submit` | Autosave, submit |
| Results | `GET /v1/sessions/{id}/result`, `GET /v1/sessions/{id}/solutions` | Score, per-item solutions + misconception feedback |
| Analytics | `GET /v1/me/mastery`, `GET /v1/me/misconceptions`, `GET /v1/me/prediction` | Dashboard |
| Recommendations | `GET /v1/me/next` | Next best activity |
| Reports | `POST /v1/questions/{id}/report` | Flag a question |
| Billing | `POST /v1/billing/checkout`, `POST /v1/billing/webhook` | Payment gateway |
| Admin | `/v1/admin/exam-packs`, `/v1/admin/sources`, `/v1/admin/generation-jobs`, `/v1/admin/review-queue`, `/v1/admin/questions/{id}` | Content ops and review (RBAC: `admin`, `content_ops`, `sme:<subject>`) |

An OpenAPI spec is generated by FastAPI. A typed TypeScript client is generated for the frontend.

---

## 8. Technology Stack

| Layer | Choice | Rationale |
|---|---|---|
| Frontend | Next.js (React, TypeScript), PWA, Tailwind, KaTeX + mhchem, IndexedDB (Dexie) | SEO for marketing pages, offline-tolerant test player |
| Admin console | Same Next.js app, `/admin` routes | One frontend codebase |
| Core API | Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2 + Alembic | Shares models with the AI pipeline |
| Async jobs | Celery + Redis (broker); Celery Beat for schedules | Matches spec; mature |
| AI orchestration | LangGraph, Anthropic Python SDK (via `llm_gateway`) | Spec alignment; explicit graph state |
| Math verification | SymPy, NumPy in `sandbox-svc` (gVisor) | Deterministic answers |
| Database | PostgreSQL 16 + pgvector (AWS RDS) | One store for OLTP, graph-lite, vectors |
| Cache | Redis (ElastiCache) | Sessions, rate limits, hot pool indexes |
| Storage/CDN | S3 + CloudFront | Documents, images |
| OCR | Mathpix (primary for STEM), AWS Textract (tables), Nougat (fallback/self-hosted) | LaTeX fidelity |
| Embeddings | bge-m3 (self-hosted container) | Multilingual, cost control |
| Observability | Langfuse (LLM traces), OpenTelemetry → CloudWatch/Grafana, Sentry | Spec alignment + standard APM |
| IaC / CI | Terraform, GitHub Actions, Docker | — |
| Hosting | AWS ap-south-1 (Mumbai) | Data residency, latency |
| Payments / OTP | Razorpay (or Cashfree); MSG91 (or similar) for OTP | Indian market fit |

---

## 9. Repository Structure (Monorepo)

```
RankForge_AI/
├── docs/                      # BRD, TDD, ADRs (docs/adr/NNNN-*.md)
├── exam_packs/                # neet_ug/, jee_main/ (pack.yaml, syllabus.yaml, misconceptions.yaml)
├── apps/
│   ├── web/                   # Next.js student app + admin console
│   └── api/                   # FastAPI service
├── services/
│   ├── workers/               # Celery: ingestion, generation, calibration
│   ├── sandbox/               # sandbox-svc
│   └── embedder/              # bge-m3 serving
├── packages/
│   ├── core/                  # domain models, exam pack loader, scoring, question-type plugins
│   ├── knowledge/             # retriever, graph & vector repositories
│   ├── generation/            # LangGraph graph, agents, prompts (versioned)
│   ├── adaptive/              # IRT, BKT, selectors
│   └── llm_gateway/           # model routing, batching, caching, metering
├── evals/                     # golden sets, eval runners, reports
├── infra/                     # terraform, docker-compose for local dev
└── tests/
```

---

## 10. Security & Compliance

- **AuthN/Z:** JWT with short TTL, refresh rotation, RBAC for admin/SME roles, MFA for internal users.
- **Sandbox** as described in §5.3. The generation workers themselves never `exec` model code.
- **Prompt-injection hygiene:** ingested documents are data, not instructions. They are placed in clearly delimited context blocks, and agents use fixed tool sets (none can access the network or the DB directly).
- **DPDP Act 2023:**
  - Age capture at sign-up. Minors go through verifiable guardian consent before any processing beyond what onboarding requires.
  - Purpose-bound consent records with policy versions; data-principal rights endpoints (access, correction, erasure); a grievance officer contact.
  - No tracking-based advertising or behavioural profiling of minors beyond educational adaptivity disclosed in consent.
  - Breach response runbook.
- **Data protection:** encryption at rest (RDS/S3 KMS) and in transit (TLS 1.2+). PII columns are separated and access-logged. Analytics/training exports are pseudonymised.
- **Content protection:** watermarking per user and session on question payloads, plus rate limits on session creation, to deter scraping of the pool.
- **Payments:** no card data touches our servers (gateway-hosted checkout); webhooks are signature-verified.

---

## 11. Observability & Evaluation

- **Generation dashboards (Langfuse + SQL):** critic pass rate per agent and category, retries per item, sandbox duration and failure rate, cost per published item, dedup rejection rate, SME approval and edit rate.
- **Serving SLOs:** API p95 < 300 ms, test-start p95 < 2 s, submit success ≥ 99.95%, event ingestion lag < 30 s.
- **Offline eval harness (`evals/`):**
  - A golden set of SME-validated items per category, plus a set of known-bad items (ambiguous, wrong key, out of syllabus).
  - The Critic must catch ≥ 95% of known-bad items. Any prompt or model change must not regress approval-predictive metrics.
  - Runs in CI on changes to `packages/generation/prompts/**` or the routing config.
- **Psychometric health:** item misfit, exposure rates, pool coverage heatmap (topic × difficulty), and θ distribution drift.

---

## 12. Scalability & Performance

- **Serving plane is stateless** (FastAPI behind an ALB, autoscaled on CPU/RPS). The session manifest design removes per-question requests.
- **Peak events** (all-India mocks): pre-assemble papers, warm Redis, use queue-buffered event ingestion (events land in Redis Streams and are flushed to Postgres in batches), and use a read replica for analytics queries.
- **Generation throughput** is governed by LLM rate limits and budget, not compute. The pool filler adapts the concurrency of Batches API submissions.
- **Capacity sketch (MVP):** 5k concurrent test-takers × 1 event batch / 10 s ≈ 500 writes/s, well within a single RDS instance (db.r7g.large class) with batching.

---

## 13. Testing Strategy

| Level | What |
|---|---|
| Unit | Scoring engine (property-based tests against pack rules), IRT/BKT math (against reference values), question-type plugins, distractor uniqueness checks |
| Contract | OpenAPI schema tests; Pydantic schemas for every LLM structured output |
| Pipeline | LangGraph run with a recorded/mocked LLM (fixtures) for deterministic CI; real-LLM smoke run nightly on a small budget |
| Sandbox | Escape and abuse tests (network, fork bombs, file system writes, infinite loops) must all fail safely |
| Load | k6 scenarios for test start, event ingestion, and submit at 2× expected peak |
| E2E | Playwright: sign-up → consent → mock test with network drop → resume → submit → solutions |
| Quality | Eval harness (§11) gates releases of generation changes |

---

## 14. Delivery Plan (Engineering Milestones)

| Milestone | Scope | Exit criteria |
|---|---|---|
| **M0 — Skeleton** (wk 1–3) | Monorepo, docker-compose (Postgres+pgvector, Redis), FastAPI + Next.js skeletons, CI, Exam Pack loader, NEET + JEE Main packs and syllabus trees | Packs load; syllabus browsable in UI |
| **M1 — Knowledge layer** (wk 3–7) | Ingestion pipeline for cleared sources, chunking, syllabus mapping, graph edges, embeddings, hybrid retriever, PYQ ingestion | Retriever eval: ≥ 90% of chunks mapped to the correct syllabus node on an SME sample |
| **M2 — Generation engine** (wk 6–12) | LangGraph pipeline (agents 1–5), sandbox-svc, misconception library v1, dedup, LLM gateway with batching, Langfuse | ≥ 70% SME approval on first 1k items for Physics/Chem numericals; Critic catches ≥ 95% of the bad set |
| **M3 — Review console** (wk 10–13) | SME queue, editing, versioning, reports | SMEs review at ≥ 30 items/hour |
| **M4 — Student MVP** (wk 12–18) | Auth + consent, practice, mock tests, scoring, solutions + misconception feedback, dashboard v1 | Closed beta with 10k+ published items |
| **M5 — Adaptive & launch** (wk 18–24) | IRT calibration, BKT, adaptive selectors, remediation planner, prediction, payments, load tests | SLOs met at 2× peak; public launch |
| **M6+** | JEE Advanced plugins, Hindi, Android, Banking/Railways packs, Neo4j/Qdrant/Firecracker/EKS if triggers hit, fine-tuning track | Per ADR |

---

## 15. Architecture Decision Records to Write First

1. ADR-0001: Postgres-first for graph + vectors (vs. Neo4j + Qdrant at launch).
2. ADR-0002: Exam Pack + question-type plugin model.
3. ADR-0003: Self-managed gVisor sandbox (vs. Firecracker now, vs. hosted code execution).
4. ADR-0004: LLM gateway, model routing, and batch-first generation.
5. ADR-0005: Mandatory SME review in MVP and the criteria for sampled review.
6. ADR-0006: Linear mocks + adaptive practice (vs. full CAT).

---

## 16. Open Technical Questions

1. Diagram questions: which tool should SMEs use to author figures (e.g., SVG editor, ChemDraw export), and what is the storage format?
2. Numerical tolerance rules for JEE numerical-value answers (decimals vs. integers) per pattern year.
3. Will we serve the same item across NEET and JEE where the syllabi overlap, or keep the pools separate for style reasons?
4. Self-host bge-m3 on CPU or GPU? This depends on ingestion volume.
5. Data retention period for `attempt_events`, given DPDP data minimisation.
