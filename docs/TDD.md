# RankForge AI — Technical Design Document (TDD)

| Field | Value |
|---|---|
| Document version | 0.3 (Draft) |
| Date | 2026-11-27 |
| Status | For review |
| Inputs | `project_spec.md`, `docs/BRD.md` (v0.3), `docs/gap_analysis.md` (v1.0) |
| Companion docs | `docs/HLD.md` (architecture overview), `docs/DATA_SOURCES.md`, `docs/FINETUNING_RESEARCH.md`, `docs/adr/` |

> **JEE Main is the first exam built. RankForge is multi-exam by design: new exams are onboarded through Exam Packs and plugins (see TDD §4), with no core changes.** (G-25)

**Change log**
- 0.3 (2026-11-27): Architect pass against `gap_analysis.md`.
  - Multi-exam standard: extension points X-1 to X-12, subject families, full Exam Pack schema, new plugin protocols `Verifier`, `DistractorStrategy`, `PredictionPlugin`, `LearnerModel` (G-01, G-07, G-17, R-1, R-4, R-7).
  - Pipeline: Verifier registry, Blind Solver, two-pass key-blind Critic, wrong-answer map for numericals, item templates, archetype tagging, `translate_and_verify` step (G-04, G-05, G-06, G-08, G-09, G-12, G-14, R-6).
  - Content freshness `valid_from`/`valid_until`, decimal marks, test-player skin (R-2, R-5, R-9, R-10).
  - Pool sizing model (G-13); staged learner model Elo → IRT → BKT (G-15a, D-10).
  - PYQ practice mode as a feature flag, legal opinion before S2 ingestion (G-11); ingestion pre-check for acquisition records (G-20); DPDP Rules (G-19).
  - Vertical-slice delivery plan for 2 engineers (G-15, D-3, D-4); portable "cloud-agnostic" definition (D-5).
  - Unit-economics model with price as input (G-02); blind-solver cost (G-04).
  - Exam Pack example leads with JEE Main; ADR list reordered, ADR-0010 to ADR-0014 added (G-23); fine-tuning gate TBD (G-24).
  - New §18: "Onboard RRB NTPC" paper exercise (gap_analysis §3.5).
- 0.2 (2026-11-16): Applies BRD §0 decisions. JEE Main first; **open-source, cloud-agnostic stack on Kubernetes (k3s)** replaces AWS managed services; PostgreSQL (CloudNativePG) as the main datastore; open-source document parsing instead of Mathpix/Textract; LLM model bake-off and cost model; risk-based SME review for a 2–3 person team; new §17 Deployment & Cost.
- 0.1 (2026-11-14): Initial draft.

---

## 1. Purpose & Design Principles

This document turns the BRD into a buildable architecture. It keeps the core ideas of `project_spec.md`: GraphRAG grounding, a multi-agent generation pipeline, symbolic verification, misconception-engineered distractors, and adaptivity (Elo first, then IRT and BKT). It also **phases the infrastructure and the delivery**, so a 2-engineer team ships each feature to production before starting the next (§14).

**Principles**

1. **Exam-agnostic core, exam-specific packs.** No `if exam == "NEET"` in core code. Everything that varies by exam goes through one of the twelve extension points in §4.0. If a new exam needs a core change, the extension point is fixed instead (G-01).
2. **Code computes, LLM writes, and a second solver cross-checks.** For anything code can verify, the authoritative answer comes from executed code, never from model text. Code proves the arithmetic, not the modelling, so every item is also solved blind by an independent solver (§5.2). Published items are described as *computationally verified and independently cross-checked*, never as "guaranteed correct" (G-04).
3. **Every artifact is traceable.** Each question stores its sources, prompts and model versions, verification output, and review history.
4. **Async by default.** Students consume a pre-verified pool; the generation path is separate from the serving path. The serving path has near-zero per-user LLM cost (G-02).
5. **Swappable infrastructure behind interfaces.** Graph store, vector store, sandbox, LLM provider and learner model each sit behind an interface, so the MVP choice can be replaced without touching business logic.
6. **Boring technology first.** One relational database for as long as possible.
7. **Open-source and cloud-agnostic (portable).** We use portable building blocks: Kubernetes, S3-compatible object storage, PostgreSQL and OCI images. They can run on AWS, GCP, Azure or any VM provider, **including that provider's managed equivalents** (managed Kubernetes, managed Postgres with pgvector, S3/GCS/Blob through an S3-compatible API) when that saves engineer time. Application code never calls provider-proprietary APIs directly (D-5).
8. **Content belongs to subject families; exams are thin layers.** Syllabus nodes, items and misconceptions belong to a subject family (e.g. `STEM_PCM`, `GOVT_QUANT`). An Exam Pack selects from family pools and adds pattern, scoring, style and difficulty tags (§4.0.2).
9. **Business values are config.** Price, bundle contents, free allowance, review thresholds and learner-model switch thresholds are config, never constants in code.

---

## 2. System Context

```mermaid
flowchart LR
    Student((Student<br/>Web/PWA)) --> CDN[CDN<br/>free tier]
    CDN --> ING_GW[Traefik<br/>ingress]
    ING_GW --> FE[Next.js Frontend]
    ING_GW --> API[FastAPI Core API]
    FE --> API
    SME((SME Reviewer)) --> ADM[Admin / Review Console]
    Admin((Content Ops)) --> ADM
    ADM --> API

    API --> PG[(PostgreSQL + pgvector)]
    API --> RD[(Valkey<br/>cache / queue)]
    API --> S3[(S3-compatible storage)]

    subgraph Content & Generation Plane
      ING[Ingestion Workers] --> PG
      ING --> S3
      GEN[Generation Workers<br/>LangGraph] --> PG
      GEN --> SBX[Code Sandbox Service]
      CAL[Calibration Jobs<br/>Elo / IRT / BKT] --> PG
    end

    RD --> GEN
    RD --> ING
    GEN --> LLM[LLM Gateway]
    ING --> LLM
    ING --> OCR[Doc parsing:<br/>Docling / MinerU]
    LLM --> ANTH[Claude API]
    LLM -.bake-off / blind solver.-> OWP[Open-weight models<br/>via hosted API]
    LLM -.later.-> OSS[Self-hosted fine-tuned models]
    LLM --> OBS[llm_calls log in Postgres<br/>Langfuse later]
    API --> PAY[Payment Gateway]
    API --> MAIL[Email OTP / Google OAuth]
```

There are two planes:
- **Serving plane** (latency-sensitive): Frontend → Core API → Postgres/Valkey.
- **Content plane** (throughput-oriented, async): ingestion, generation, verification, calibration.

---

## 3. Phased Architecture Decisions

The spec's end-state stack is correct for scale, but too heavy to launch with. This table records what we build now and what triggers a change. Each component is introduced in the first delivery slice that needs it (§14).

| Concern | MVP (Slices S0–S7) | End-state | Trigger to evolve |
|---|---|---|---|
| Knowledge graph | Postgres tables (`syllabus_nodes`, `concept_edges`) + recursive CTEs | Neo4j | Graph > ~1M edges, or traversal queries > 200 ms p95, or need for graph algorithms (community detection, path ranking) |
| Vector store | `pgvector` (HNSW) in the same Postgres | Qdrant / Milvus | > 10M vectors or vector QPS starts hurting OLTP latency |
| Code sandbox | Dedicated sandbox service: pods with the gVisor `RuntimeClass` (fallback: nsjail), no network, CPU/mem/time limits | Firecracker microVMs (e.g. Kata Containers) | Sandbox throughput or isolation audit requires it |
| Orchestration | LangGraph `StateGraph` running inside Celery workers; **one fixed graph topology for all exams** | Same | — |
| Compute | Kubernetes from S0: **k3s** on 1–3 VMs, or the chosen provider's managed Kubernetes (D-5); **k3d** for local development; Helm charts | Larger cluster or managed Kubernetes (same Helm charts) | Sustained CPU > 70% or the need for HA across zones / GPU nodes |
| Datastore | **PostgreSQL 16 + pgvector**, via the CloudNativePG operator or a managed Postgres that supports pgvector, with backups to S3-compatible storage | Same, plus read replicas | — |
| LLM | Claude API via an internal LLM Gateway; open-weight models via hosted APIs evaluated in the S2 bake-off (§5.4) | Hybrid: fine-tuned open-weight models for bulk work, strongest model for critic/hard items | See `FINETUNING_RESEARCH.md` §6–7 gates |
| Learner model | **Elo** (stage 1) for students, items and concepts | **IRT** (Rasch/2PL → 3PL where data allows), then **BKT** | Per scope: data threshold met **and** the new model beats the current one on held-out prediction (§5.6) |
| LLM tracing | `llm_calls` table in Postgres + Grafana dashboards | Self-hosted Langfuse (MIT core; requires ClickHouse + object storage) | When prompt iteration needs trace UIs that SQL dashboards can't provide |
| Prompt optimisation | Hand-written prompts + offline eval harness | DSPy optimisation | Eval harness stable, ≥ 1k labelled items per category |
| Languages | English only; `translate_and_verify` step present but skipped | Hindi and regional languages | First pack with `languages` beyond `[en]` (§5.2) |

---

## 4. Exam-Agnostic Domain Model

### 4.0 The multi-exam standard

#### 4.0.1 Extension points

Onboarding any exam means filling in these twelve extension points. **Anything not on this list is core and must stay exam-neutral.** §18 walks through them for RRB NTPC as the acceptance test.

| # | Extension point | Kind | What it varies | Where it lives |
|---|---|---|---|---|
| X-1 | **Exam Pack** | Config | Subjects, `stages[]`, sections, patterns per year, decimal scoring, languages, display, pricing | `exam_packs/<exam>/pack.yaml` (§4.1) |
| X-2 | **Question-type plugin** | Code plugin | Payload schema, validation, scoring, rendering | `packages/core/question_types/` (§4.2) |
| X-3 | **Verifier plugin** | Code plugin | How the key is proven | `packages/generation/verifiers/` (§4.2, §5.2) |
| X-4 | **Distractor strategy** | Code plugin | How wrong options are built and mapped to mistakes | `packages/generation/distractors/` (§4.2) |
| X-5 | **Generation profile** | Config | Agents enabled, verifier and distractor strategy per `(subject, question_type)` | `pack.yaml: generation_profiles` |
| X-6 | **Quality rubric** | Config | Critic criteria, difficulty levels, target solve time | `pack.yaml: quality_rubric` |
| X-7 | **Grounding policy** | Config | Which tiers/sources may ground which subject | `pack.yaml: grounding_policy` |
| X-8 | **Prediction plugin** | Code plugin | Raw score → predicted band | `packages/adaptive/prediction/` (§4.2, §5.6) |
| X-9 | **Remediation policy** | Config | Primary remediation mode per subject | `pack.yaml: remediation` |
| X-10 | **Content freshness policy** | Config | Validity window, retirement, review SLA | `pack.yaml: freshness` + `question_versions.valid_until` |
| X-11 | **Language pipeline** | Config + graph step | Translation, verification, glossary | `pack.yaml: languages, display` + `translate_and_verify` node |
| X-12 | **Test-player skin** | Frontend config | Exam-specific CBT interface | `pack.yaml: player_skin` → `apps/web/skins/` |

#### 4.0.2 Subject families

Content belongs to a **subject family**, not to an exam:

| Subject family | Used by (now / later) |
|---|---|
| `STEM_PCM` | JEE Main (now); JEE Advanced, NEET (Physics, Chemistry) later |
| `STEM_BIO` | NEET (later) |
| `GOVT_QUANT`, `GOVT_REASONING`, `GOVT_GA`, `GOVT_ENGLISH` | Railways, SSC, Banking (later) |

- `syllabus_nodes`, `misconceptions`, `item_templates` and `problem_archetypes` carry `subject_family_id`.
- An Exam Pack lists its `subject_family_refs`. `exam_node_map` scopes nodes per exam (in syllabus, weightage). `question_exam_eligibility` marks which exams and pattern versions an item may serve, with exam-specific style and difficulty tags.
- One arithmetic item can therefore serve RRB NTPC, SSC CGL and IBPS Clerk; one mechanics item can serve JEE Main and NEET where the syllabi overlap (closes TDD v0.2 open question #3: share where `exam_node_map` and the quality rubric both allow).

### 4.1 Exam Pack

An Exam Pack is a versioned, declarative bundle stored in the repo (`exam_packs/<exam>/`) and loaded into the database by a migration/seed command. The loader validates it against a Pydantic schema and refuses to load a pack that references an unknown plugin code.

```yaml
# exam_packs/jee_main/pack.yaml
code: JEE_MAIN
name: JEE Main
conducting_body: NTA
subject_family_refs: [STEM_PCM]
languages: [en]                  # X-11; later: hi, gu, ...
display: {bilingual: false}
question_types: [MCQ_SINGLE, NUMERICAL_VALUE]     # X-2

stages:                          # X-1; single-stage exam
  - code: PAPER_1
    name: Paper 1 (B.E./B.Tech)
    patterns:
      - version: "2025"          # re-verify every cycle
        duration_min: 180
        sections:
          - {subject: PHY, parts: [{type: MCQ_SINGLE, count: 20}, {type: NUMERICAL_VALUE, count: 5}]}
          - {subject: CHE, parts: [{type: MCQ_SINGLE, count: 20}, {type: NUMERICAL_VALUE, count: 5}]}
          - {subject: MAT, parts: [{type: MCQ_SINGLE, count: 20}, {type: NUMERICAL_VALUE, count: 5}]}
        scoring:                 # decimals, never integers (R-5)
          MCQ_SINGLE:      {correct: 4.0, wrong: -1.0, unattempted: 0.0}
          NUMERICAL_VALUE: {correct: 4.0, wrong: -1.0, unattempted: 0.0,
                            answer_format: integer, tolerance: 0}

generation_profiles:             # X-5
  - match: {subject: PHY, question_type: NUMERICAL_VALUE}
    verifier: sympy_numeric
    distractor_strategy: code_mutation      # writes question_wrong_answer_map
    agents: [architect, synthesizer, verifier, blind_solver, distractor, critic]
    answer_constraints: {integer_only: true, range: [0, 9999]}   # G-09
  - match: {subject: PHY, question_type: MCQ_SINGLE, form: numeric}
    verifier: sympy_numeric
    distractor_strategy: code_mutation
  - match: {subject: PHY, question_type: MCQ_SINGLE, form: conceptual}
    verifier: grounding_check
    distractor_strategy: misconception_library
  - match: {subject: CHE, question_type: MCQ_SINGLE, form: organic}
    verifier: grounding_check            # rdkit_chem later (G-06)
    distractor_strategy: misconception_library
  - match: {subject: MAT, question_type: "*"}
    verifier: sympy_numeric              # symbolic answers: evaluate every option
    distractor_strategy: code_mutation

quality_rubric:                  # X-6 (G-08)
  criteria: [solvable, single_correct, in_syllabus, unambiguous, distractor_plausible,
             difficulty_match, no_answer_leak, realistic_values]
  multi_concept_allowed: true
  difficulty:
    easy:   {concepts: 1,    steps: "1-2", traps: 0,     target_solve_time_s: [45, 90],  initial_elo: 1300}
    medium: {concepts: "1-2", steps: "2-4", traps: "0-1", target_solve_time_s: [90, 180], initial_elo: 1500}
    hard:   {concepts: "2-3", steps: "3-6", traps: "1+",  target_solve_time_s: [150, 300], initial_elo: 1700}
  reject_if: [solve_time_over_max, tedious_arithmetic_only]

grounding_policy:                # X-7
  PHY: syllabus_bounded
  CHE: syllabus_bounded
  MAT: syllabus_bounded

freshness: static                # X-10

prediction: nta_percentile       # X-8
remediation:                     # X-9
  PHY: misconception_quiz
  CHE: misconception_quiz
  MAT: misconception_quiz
player_skin: nta_cbt             # X-12

pyq_practice: {enabled: false}   # G-11: switched on per source after legal clearance

pricing:                         # G-02; ALL values are placeholders (owner D-2)
  price_inr: 50.00
  includes: {scope: all_mocks_and_practice, valid_for: exam_cycle}   # Q-1 default
  free_allowance: {mocks: 1}
```

A second pack (later) shows the shape for a different exam family:

```yaml
# exam_packs/neet_ug/pack.yaml (excerpt, Release 2)
code: NEET_UG
subject_family_refs: [STEM_PCM, STEM_BIO]
question_types: [MCQ_SINGLE, ASSERTION_REASON, STATEMENT_BASED, MATCH_LIST]
grounding_policy:
  BIO: strict_ncert          # generation may only use NCERT-scoped chunks
  PHY: syllabus_bounded
  CHE: syllabus_bounded
stages:
  - code: UG
    patterns:
      - version: "2025"
        duration_min: 180
        sections:
          - {subject: PHY, count: 45, compulsory: true}
          - {subject: CHE, count: 45, compulsory: true}
          - {subject: BIO, count: 90, compulsory: true}
        scoring: {MCQ_SINGLE: {correct: 4.0, wrong: -1.0, unattempted: 0.0}}
```

> Pattern facts must be re-verified against the official notification every cycle. Content Ops owns this.

### 4.2 Plugin Interfaces

Each plugin implements one interface and registers under a `code`. Packs refer to plugins only by `code`.

```python
class QuestionTypePlugin(Protocol):          # X-2
    code: str                                 # "MCQ_SINGLE", "NUMERICAL_VALUE", "DI_SET"...
    payload_schema: type[BaseModel]           # Pydantic schema of stem/options/answer
    def validate(self, q: QuestionPayload) -> list[ValidationError]: ...
    def score(self, q: QuestionPayload, response: ResponsePayload, rule: ScoringRule) -> Score: ...  # Decimal marks
    def render_hints(self) -> RenderSpec: ...   # tells the frontend which component to use
    def generation_profile(self) -> GenProfile: ...  # defaults; overridden by pack generation_profiles

class Verifier(Protocol):                     # X-3 (G-07, R-1)
    code: str      # "sympy_numeric", "constraint_solver", "grounding_check", "grounding_check_dated", "figure_rule"
    def verify(self, draft: DraftQuestion, ctx: VerifyContext) -> VerificationResult: ...

class VerificationResult(BaseModel):
    passed: bool
    authoritative_answer: Answer | None       # the key, when the verifier can compute it
    uniqueness_proven: bool                   # constraint_solver: exactly one solution
    evidence: dict                            # code, solver model, cited chunk ids, dates
    confidence: float

class DistractorStrategy(Protocol):           # X-4
    code: str      # "code_mutation", "misconception_library", "constraint_flip", "confusable_entity"
    def build(self, item: VerifiedItem, library: MisconceptionLibrary, n: int) -> list[Distractor]: ...
    def wrong_answer_map(self, item: VerifiedItem) -> list[WrongAnswerEntry]: ...   # numeric entry (G-05)

class PredictionPlugin(Protocol):             # X-8 (G-17)
    code: str      # "nta_percentile", "rrb_normalised_cutoff"
    def predict(self, ability: AbilityEstimate, pattern: PatternVersion, ref: ReferenceData) -> PredictionBand: ...

class LearnerModel(Protocol):                 # packages/adaptive (G-15a, D-10)
    stage: Literal["ELO", "IRT", "BKT"]
    def update(self, response: ResponseEvent) -> None: ...
    def ability(self, user_id: UUID, scope: Scope) -> tuple[float, float]: ...       # (theta, se)
    def item_difficulty(self, question_id: UUID) -> tuple[float, float]: ...         # (b, se)
    def mastery(self, user_id: UUID, concept_id: UUID) -> tuple[float, float]: ...   # (p, se)
```

**Registered implementations**

| Interface | Now (JEE Main) | Later |
|---|---|---|
| QuestionTypePlugin | `MCQ_SINGLE`, `NUMERICAL_VALUE` | `MCQ_MULTI`, `ASSERTION_REASON`, `STATEMENT_BASED`, `MATCH_LIST`, `INTEGER`, `PARAGRAPH_SET` (JEE Adv), `DI_SET`, `PUZZLE_SET` (Banking/Railways) |
| Verifier | `sympy_numeric`, `grounding_check` | `constraint_solver`, `grounding_check_dated`, `figure_rule`, `rdkit_chem` |
| DistractorStrategy | `code_mutation`, `misconception_library` | `constraint_flip`, `confusable_entity` |
| PredictionPlugin | `nta_percentile` | `rrb_normalised_cutoff` |
| LearnerModel | `EloModel` | `IrtModel`, `BktModel` |

### 4.3 Scoring Engine

A pure function `score_test(pattern_version, responses) -> TestResult` driven by the scoring rules in the pack. All marks are `Decimal` and stored as `NUMERIC(6,3)`, so fractional negative marking (e.g. −⅓) is exact (R-5). It handles negative marking, per-type rules, bonus/dropped questions (when the exam body drops a question), multi-stage exams (`stages[]`, scored per stage), and re-scoring when an answer key changes (BR-QA-04).

---

## 5. Component Design

### 5.1 Ingestion & Knowledge Layer

**Pipeline (Celery chain per document):**

```
upload → acquisition pre-check → licence_tier check → parse (Docling; MinerU for formula-heavy pages)
      → normalise (Markdown + LaTeX + mhchem) → structural chunking (by heading / sub-topic)
      → syllabus mapping (LLM + embedding similarity → syllabus_node ids)
      → entity & relation extraction (LLM, structured output)
      → embed chunks → upsert graph + vectors → human spot-check sample
```

- **Acquisition pre-check (G-20):** ingestion refuses any file that has no `source_documents` row with a non-empty `acquisition_record` (purchase record, official URL, or licence URL) and a tier. Book files (T3) must reference a purchase record. Files from piracy sites, Telegram dumps and the like are T6 and are never stored. Source corpora live in object storage or a local `data/` / `corpus/` folder that is excluded from git.
- **Legal gate (G-11):** the legal opinion (PYQ display, T2/T3/T5 training use, DPDP consent) is obtained **before S2 ingestion starts**. Until then only T1, T4-for-syllabus and T7 sources are ingested.
- **Document parsing (open source):**

  | Tool | Licence (verify at adoption) | Role |
  |---|---|---|
  | **Docling** | MIT (IBM / LF AI & Data) | Primary: layout, reading order, tables, formulas → LaTeX |
  | **MinerU** | Custom licence based on Apache 2.0: commercial use allowed below large-scale thresholds; requires attribution if its output is exposed in an online service | Fallback for formula-dense pages. We store its output internally only |
  | Marker | Code Apache 2.0, but model weights restricted above a revenue/funding threshold | Not adopted (licence risk as we grow) |
  | Nougat | Model weights CC-BY-NC (non-commercial) | **Not allowed** (paid product) |

  A parse-quality check (LaTeX compiles with KaTeX; table cell counts are consistent) routes failures to a manual-fix queue.
- **Licence gate:** every `source_document` has `licence_tier` (`T1_OPEN`, `T2_NCERT`, `T3_REFERENCE`, `T4_OFFICIAL_EXAM`, `T5_COACHING_PUBLIC`, `T7_OWN`), as defined in [`DATA_SOURCES.md`](DATA_SOURCES.md). T6 (excluded) content is rejected at upload.
  - A `tier_purpose_policy(tier, purpose, allowed, requires_controls)` table mirrors the DATA_SOURCES purpose matrix. The retriever (grounding / few-shots), training-export jobs and the display layer all check it before using a chunk.
  - T5 is never retrieved into generation prompts. T2–T5 are never displayed.
  - **PYQ practice mode (G-11):** T4 PYQs are stored with `display_allowed = false`. After legal clearance, Content Ops sets `display_allowed = true` per source and turns on `pyq_practice.enabled` in the pack. No code change. Prefer official NTA papers (2019 onward, current pattern) over third-party compilations; pre-2013 AIEEE papers are tagged as a different exam and pattern.
  - The **originality guard** (embedding similarity + long verbatim-overlap + same-numbers check against T2–T5) runs before SME review. Flagged items are regenerated.
  - T2/T3/T5 files live in a restricted, access-logged storage bucket.
- **Chunking** follows document structure (chapter → section → sub-topic), not token windows. Max ~1,500 tokens, with heading lineage kept in metadata.
- **PYQs** are ingested as structured items (`pyq_items`) with year, exam, shift, topic tags, and answer key. They are used for style few-shots, as dedup references, archetype mining (§5.2), and to compute `CO_OCCURS_IN_PYQ` edges.
- **Graph schema (MVP in Postgres):**
  - `syllabus_nodes(id, subject_family_id, subject_id, parent_id, level, name, ncert_ref, is_in_syllabus)`. Levels: subject → unit → chapter → topic → concept.
  - `concept_edges(src_id, dst_id, type, weight, evidence)`, where `type ∈ {PREREQUISITE_OF, SHARES_FORMULA_WITH, CO_OCCURS_IN_PYQ, DERIVED_FROM, APPLIES_IN}`.
  - Concepts are shared across exams through subject families (e.g., "Ohm's law" serves both NEET and JEE). `exam_node_map` scopes them per exam.
  - **Entity graph hook (R-8):** for general-awareness subjects (later), the same tables hold entity nodes (people, places, schemes, dates) with `SIBLING_OF` / `SAME_CATEGORY` edges, used by the `confusable_entity` distractor strategy. Not populated for JEE.
- **Embeddings:** `bge-m3` (self-hosted; multilingual, which helps Hindi/regional expansion) in a 1024-dim pgvector column with an HNSW index. The model is wrapped behind `Embedder` so it can be swapped.
- **Hybrid retrieval** (`KnowledgeRetriever`):
  1. Pick seed node(s) from the job spec.
  2. Run a graph query for a 1–2 hop neighbourhood with edge-type filters (for multi-concept items: two nodes joined by a `SHARES_FORMULA_WITH` path).
  3. Run a vector search restricted to chunks mapped to those nodes, with the pack's grounding policy applied (e.g., NCERT-only for BIO).
  4. Fetch the top-k similar PYQs for style calibration.

### 5.2 Question Generation Pipeline (LangGraph)

The graph **topology is fixed for all exams**. The Exam Pack's `generation_profiles` (X-5) choose which verifier, distractor strategy and rubric each node uses. A node can be disabled by a profile, but no exam adds or reorders nodes.

```mermaid
flowchart TD
    START([Generation job<br/>or template variant]) --> A[1. Syllabus Architect<br/>pattern, Bloom level, nodes,<br/>context + 3 PYQ few-shots, archetype]
    A --> B[2. Stem Synthesizer<br/>stem + derivation + solution plan]
    B --> C[3. Verifier plugin<br/>sympy_numeric · constraint_solver ·<br/>grounding_check · grounding_check_dated · figure_rule]
    C -- fails --> B
    C --> BS[3c. Blind Solver<br/>different model, sees stem only]
    BS --> D[4. Distractor Engineer<br/>strategy plugin; numeric → wrong-answer map]
    D --> E1[5A. Critic pass A, key-blind<br/>solvable · ambiguous · single answer]
    E1 --> E2[5B. Critic pass B, key-aware<br/>pack rubric · difficulty · solve time]
    E2 -- fail & retries < 3 --> B
    E2 -- fail & retries = 3 --> X([Discard + log])
    E2 -- pass --> G[Originality guard + dedup<br/>+ archetype tag]
    G -- duplicate --> X
    G -- unique --> T[translate_and_verify<br/>skipped if pack is en-only]
    T --> H[Pre-calibrate<br/>initial Elo rating from rubric]
    H --> Q([Store as PENDING_REVIEW<br/>with risk score])
```

**State object (Pydantic, strict):**

```python
class QuestionGenerationState(BaseModel):
    job_id: UUID
    exam_code: str
    pattern_version: str
    subject_family: str
    question_type: str
    profile: GenProfileRef                      # resolved from pack generation_profiles
    target_difficulty: Literal["easy", "medium", "hard"]
    bloom_level: Literal["remember", "understand", "apply", "analyze", "evaluate"]
    topic_nodes: list[NodeRef]
    archetype_id: UUID | None = None
    template_id: UUID | None = None             # set when generating a template variant
    context_chunks: list[ChunkRef]
    few_shot_pyqs: list[PyqRef]
    draft: DraftQuestion | None = None          # stem (Markdown+LaTeX), solution steps
    python_code: str | None = None
    verification: VerificationResult | None = None
    blind_solve: BlindSolveResult | None = None # answer, agreement, solve effort
    distractors: list[Distractor] = []          # each: value/text, misconception_id, mutation_code
    wrong_answer_map: list[WrongAnswerEntry] = []
    final_options: list[OptionOut] = []
    critic_report: CriticReport | None = None   # pass A + pass B scores, is_valid, feedback
    translations: dict[str, DraftQuestion] = {}
    attempts: int = 0
    trace_id: str | None = None
```

**Agent responsibilities & guardrails**

| Agent | Input → Output | Key controls |
|---|---|---|
| 1. Syllabus Architect | Job spec → nodes, chunks, few-shots, archetype, blueprint | Deterministic retrieval code; the LLM only picks among retrieved candidates. Rejects nodes with `is_in_syllabus = false`. Picks an under-covered archetype (G-14). |
| 2. Stem Synthesizer | Blueprint → `DraftQuestion` | Structured output (JSON schema). Must cite the chunk IDs it used. Units are explicit. For `NUMERICAL_VALUE`, it back-solves parameters so the answer meets `answer_constraints` (e.g. integer only) (G-09). |
| 3. Verifier (plugin) | Draft → `VerificationResult` | Chosen by the generation profile. `sympy_numeric`: script prints one JSON result, runs in the sandbox (5 s, 256 MB, no network); the answer is the code's output; physics numerics also pass a dimensional check with `sympy.physics.units` (G-04). For MCQs with symbolic answers, every option is evaluated so exactly one is true. `constraint_solver` must prove `uniqueness_proven = true`. `grounding_check`: every factual claim entailed by cited chunks. `grounding_check_dated`: same, plus every time-sensitive fact has an as-of date and sets `valid_until`. |
| 3c. Blind Solver (G-04) | Stem + options only → `BlindSolveResult` | Uses a **different model** from the Synthesizer (or the same model with an independent prompt), with **no access** to the solution, key, code or distractors. Its answer is compared with the authoritative answer within tolerance. Disagreement: `risk_score` rises and the item is forced into `FULL` review with both solutions shown. Its measured solve effort (tokens / steps) feeds the solve-time check. |
| 4. Distractor Engineer | Verified item + misconception library → 3 distractors | Strategy plugin. `code_mutation`: each distractor = a code mutation tied to a `misconception_id` (e.g., `UNIT_KMH_MS`, `SIGN_CONV_LENS`, `MISSING_HALF`). Values must differ from the key and from each other beyond tolerance and be plausible (same unit/order of magnitude). **For `NUMERICAL_VALUE` items** the same mutations run and their outputs are stored in `question_wrong_answer_map` instead of as options (G-05). |
| 5A. Critic pass A (key-blind) | Stem + options, no key | Solvable? Ambiguous wording? Exactly one defensible answer? Prevents the Critic from being anchored to the key (G-04). |
| 5B. Critic pass B (key-aware) | Full item → `CriticReport` | The pack's `quality_rubric` (X-6): in syllabus, distractor plausibility, difficulty match against the rubric's concept/step/trap counts, **target solve time** (from the blind solve), realistic values, no answer leakage. Uses a different prompt (and ideally a different model or effort) than the Synthesizer. |
| Originality guard + dedup | Item → pass/fail + archetype | Embedding similarity vs. pool + PYQs; long-overlap and same-numbers checks vs. T2–T5; archetype tag assigned (G-14). |
| `translate_and_verify` (R-6) | Item → per-language versions | Skipped while `languages == [en]`. When on: translate, back-translate, compare meaning, apply the subject glossary, store one `question_version` per language; review routes to a bilingual SME. |
| Pre-calibrate | Item → initial rating | Initial Elo rating from the rubric's `initial_elo` for the target difficulty (§5.6). |

**Verification coverage per subject (G-06; estimates, to be measured by tagging ~300 recent JEE Main PYQs in S2)**

| Subject | Question form | Share (estimate) | Verifier | Fallback |
|---|---|---|---|---|
| Physics | Numerical calculation | ~70% | `sympy_numeric` + units check | — |
| Physics | Conceptual / statement | ~20% | `grounding_check` | FULL review |
| Physics | Graph / figure-based | ~10% | `figure_rule` (later) | SME-authored items |
| Chemistry | Physical chemistry numericals | ~35% | `sympy_numeric` | — |
| Chemistry | Organic | ~35% | `grounding_check` now; `rdkit_chem` later (structures from SMILES, reaction checks) | FULL review |
| Chemistry | Inorganic | ~30% | `grounding_check` | FULL review |
| Maths | Calculation / symbolic | ~85% | `sympy_numeric` (option-by-option evaluation) | — |
| Maths | Statement / logic | ~15% | `sympy_numeric` per statement where possible; else `grounding_check` | FULL review |

Roughly 60% of a JEE Main paper is code-verifiable at launch. Items that are not code-verifiable always get `FULL` review (BR-QG-09).

**Item templates (G-12).** A verified item can be promoted to an `item_template`: its verifier code is parameterised (`param_schema_jsonb` gives ranges and constraints, e.g. "answer must be an integer"). The template generator samples parameters, runs the verifier and the Blind Solver for each variant, and runs the Distractor Engineer and the originality guard. An SME approves the **template** once (`item_templates.status = APPROVED`). Variants inherit approval and enter `SAMPLED` review (10–20%). All variants share `item_family_id`, which also gives the learner model family-level priors (§5.6).

**Problem archetypes (G-14).** `problem_archetypes` holds the problem patterns per topic (e.g. "block on incline with friction", "projectile from height"), mined from PYQs and books (P5). Every item gets an `archetype_id`. Pool health tracks coverage of archetypes × topics; the scheduler favours under-covered archetypes; dedup treats "same archetype, same numbers" as a duplicate.

**Misconception library:** a curated table (`misconceptions`) per subject family and topic, seeded by SMEs and grown from data (distractors that students pick often become candidates). Each entry has a code, description, the explanation template shown to students, and optional mutation hints for Agent 4.

**Job sources**
- *Pool filler* (scheduler): computes deficits per `exam × subject × topic × difficulty × type × archetype` against the pool-sizing targets below and enqueues jobs or template-variant runs.
- *On-demand micro-quiz*: served **from the pool only** in the MVP. On-demand generation is deferred, because the full pipeline (with Blind Solver and a two-pass Critic) cannot meet a 15 s budget and its items would be unreviewed.

**Pool sizing model (G-13)**

For each cell `c = (exam, subject, topic, difficulty, type)`:

$$P_c = \max\Big(P_{\min},\ \big\lceil d_{seg} \times W \times s_c \times f \big\rceil\Big)$$

- $d_{seg}$: daily questions per subject for the heaviest user segment we serve without repeats.
- $W$: no-repeat window in days (BRD business rule 3; config).
- $s_c$: the cell's share of that segment's practice (from topic weightage × difficulty mix).
- $f$: safety factor for selection freedom and exposure control (1.2–1.5).
- $P_{\min}$: minimum items per cell so the adaptive selector can choose (≥ 15).

Mock tests draw from a **separate mock partition**, so practice never exposes mock items.

*Worked JEE Main numbers (estimates):*

| Input | Value |
|---|---|
| Heavy user (dropper) | 100 questions/day across 3 subjects → $d_{seg}$ ≈ 33 per subject |
| No-repeat window $W$ | 90 days (beta: 45 days) |
| Safety factor $f$ | 1.2 |
| Cells per subject | ~30 chapters × 3 difficulties × 2 types ≈ 180 cells → $P_{\min}$ floor ≈ 2,700 |
| Practice pool per subject | max(2,700, 33 × 90 × 1.2 ≈ 3,600) ≈ **3,600** (beta, 45 days: ≈ 1,800) |
| Mock partition per subject | 2 mocks/week × 20 weeks × 25 items ≈ **1,000** |
| **Total, production** | 3 × (3,600 + 1,000) ≈ **13.8k items** |
| **Total, closed beta** | 3 × (1,800 + 1,000) ≈ **8.4k items**, or ~5k if the beta serves Physics + Maths first |

Chemistry and Maths generation starts in S4 (mid-May 2027), so BRD BO-3 sets the targets as ≥ 2.8k Physics items when the beta opens (mid-July), ≈ 8.4k across PCM at launch (45-day no-repeat window) and ≈ 13.8k by December 2027 (G-28, G-31). Template variants filling practice cells are the main supply lever for reaching them, because `LIGHT` review needs ≥ 95% approval and early categories will stay in `FULL` review.

### 5.3 Code Sandbox Service

- Separate internal service (`sandbox-svc`) with one endpoint: `POST /execute {language: "python", code, timeout_ms, memory_mb}` → `{stdout, stderr, exit_code, duration_ms}`.
- MVP isolation: a pre-warmed pool of gVisor (`runsc`) containers with a read-only root filesystem, **no network**, seccomp, non-root user, CPU 1 vCPU, memory 256 MB, wall-clock 5 s, output capped at 64 KB. Allowed imports: `sympy`, `numpy`, `fractions`, `math`, `json`; later `z3` and `constraint` (for `constraint_solver`), `rdkit` (for `rdkit_chem`), and plotting libraries (for `figure_rule`). Each container is destroyed after one execution.
- Every verifier plugin that runs code uses this service; no worker ever `exec`s model code.
- Phase 4 option: replace the backend with Firecracker microVMs behind the same API.
- All executions are logged (code hash, result, duration) for audit and for the Critic.
- Alternative considered: the Claude API's server-side code execution tool. Rejected as the *authoritative* verifier, because we need to re-run stored verification code ourselves (re-scoring, audits) in an environment we control. It is acceptable for exploratory prototyping.

### 5.4 LLM Gateway

A thin internal library (`llm_gateway`) that every agent calls. It centralises:

- **Model routing per task** (configurable; the low budget makes this a measured decision, not a fixed one):

  | Task | Starting model | Bake-off challengers | Notes |
  |---|---|---|---|
  | Critic (Agent 5, passes A and B) | `claude-opus-5-5` (effort `high`) | — | Last line of defence; kept on the strongest model |
  | Stem synthesis, verifier code, distractors (Agents 2–4) | `claude-sonnet-5-5` | `claude-opus-5-5`; open-weight models via hosted API (e.g. DeepSeek V4 Flash, Qwen3.6) | Chosen by **cost per published item** |
  | Blind Solver (Agent 3c) | A model **different from the Synthesizer's**, e.g. a strong open-weight reasoning model, or `claude-opus-5-5` when the Synthesizer is open-weight | — | Independence matters more than raw strength |
  | Bulk extraction, syllabus tagging, parse clean-up | `claude-haiku-5-5` | Small open-weight model | Validated against an SME-labelled sample |
  | Serving-path explanations ("ask about this solution", later) | `claude-haiku-5-5` | Small open-weight model | **Per-user call cap** in config (G-02) |

- **S2 model bake-off:** run 150 JEE Main blueprints (50 per subject; Physics first) through the pipeline with each candidate generator, keep the critic fixed, and have the SMEs blind-review a sample. Compare verifier pass rate, blind-solve agreement, critic pass rate, SME approval, and cost per published item. A useful side effect: items produced by open-weight (MIT/Apache) generators can later go into fine-tuning datasets without the provider-terms question (see `FINETUNING_RESEARCH.md` §1).
- **Structured outputs** (`output_config.format` with JSON schemas generated from Pydantic models). Responses are validated again on receipt.
- **Message Batches API** for pool-filler and template jobs (not latency-sensitive; roughly 50% cheaper). The LangGraph step becomes "submit batch → poll → resume" for those nodes.
- **Prompt caching:** stable system prompts, rubric, and exam-pack instructions go first, with volatile job content last.
- **Refusal handling:** check `stop_reason` before reading content; server-side `fallbacks` enabled.
- **Budgets & metering:** per-job token accounting written to `generation_jobs`, with daily spend caps per pipeline and per-user caps on any serving-path LLM feature.
- **Provider abstraction:** a `LLMClient` interface, so self-hosted fine-tuned models (later) can be routed per task without changing agent code.

> **Fine-tuning plan is gated** on: (a) a legal review of the provider's terms on using model outputs to train other models, (b) enough SME-approved items: **threshold TBD at implementation; indicative 30–50k** (D-9, G-24), and (c) an eval showing the fine-tuned model matches the Critic pass rate and SME approval rate of the API pipeline. SFT/DPO data comes from SME-approved vs. rejected items, which naturally yields preference pairs. Full plan: [`FINETUNING_RESEARCH.md`](FINETUNING_RESEARCH.md).

### 5.5 Review & Quality Service

- **State machine** for questions:

  `DRAFT → PENDING_REVIEW → (APPROVED → PUBLISHED) | REJECTED | NEEDS_EDIT → PENDING_REVIEW`

  Further transitions: `PUBLISHED → SUSPENDED` (report threshold reached or a stats anomaly) `→ PENDING_REVIEW` or `RETIRED`. **`PUBLISHED → RETIRED` also happens automatically** when `valid_until` passes (nightly job, R-2).
- **Review console:** side-by-side rendered question, sources, verifier code and output, **blind-solve answer and agreement**, distractor rationale, wrong-answer map, critic report (passes A and B), and a one-click approve / edit / reject with a reason code. Edits create a new `question_version` and keep the pre-edit version (training signal). **Template review:** an SME approves or rejects an `item_template` with a sample of its variants (G-12).
- **Quality metrics** per category: critic pass rate, blind-solve agreement rate, SME approval rate, edit rate, post-publish report rate, and item misfit. These drive the review policy (BR-QA-03).
- **Risk-based review:**
  - **Routing by subject** (and by language when bilingual packs arrive).
  - **Queue priority:** `risk_score` = f(critic margin, blind-solve disagreement, non-code-verifiable item, multi-concept, new category, similarity to a previously rejected item). High-risk items come first; low-risk items wait or get sampled.
  - **Review modes:**
    - `FULL`: everything is checked. Always used for blind-solve disagreements and non-code-verifiable items.
    - `LIGHT`: the verifier and the Blind Solver agree on the key, so the SME checks wording, syllabus fit and distractors. Target about 2× faster.
    - `SAMPLED`: auto-publish with 10–20% random review. Also the default for variants of an approved template.
  - **Fast lane (R-9):** packs with a `freshness.review_sla_hours` value get a separate queue ordered by deadline. Not used for JEE Main.
  - Category promotion follows the BR-QA-03 thresholds, with automatic demotion when the report rate or misfit spikes.
- **Capacity planning:** SME capacity is sourced by the owner (D-8) and is not a design blocker. The generator is throttled to roughly 1.5× measured review throughput, so no money is spent on items nobody can review. Track **total cost per published item** (LLM + review + rework) even while review is informal.
- **Statistical anomaly detection** (nightly): flags items where high-ability students do worse than low-ability ones (negative correlation between item correctness and ability). This often signals a wrong key.

### 5.6 Assessment & Adaptive Engine

#### 5.6.1 Staged learner model (D-10, G-15a)

All three models are used over the product's life, behind one `LearnerModel` interface (§4.2). Assessment, selectors, remediation and the dashboard read only the interface's outputs (ability θ ± se, item difficulty ± se, concept mastery ± se), so a stage change never touches them.

| Stage | Model | Used when | Why |
|---|---|---|---|
| **1 (launch)** | **Elo** for students (per exam × subject), items, and student × concept mastery | From the first response | Works with sparse data; updates online after every answer |
| **2** | **IRT**: Rasch/2PL first, with **item-family (hierarchical) priors** from templates; 3PL only for items with enough data to estimate guessing | Per item or subject, once data thresholds are met | Calibrated difficulty and discrimination; better test assembly and prediction |
| **3** | **BKT** (or a successor knowledge-tracing model) for concept mastery | Per concept, once enough students have enough responses on it | Mastery probabilities with learning dynamics |

**Stage 1: Elo**

- Probability of a correct answer: $P = \dfrac{1}{1 + 10^{(R_i - R_s)/400}}$, where $R_s$ is the student rating and $R_i$ the item rating.
- After a response with outcome $y \in \{0, 1\}$: $R_s \leftarrow R_s + K_s (y - P)$ and $R_i \leftarrow R_i - K_i (y - P)$.
- $K$ shrinks as the entity gets more observations: $K = K_0 / (1 + \alpha n)$ (config), so new items and students move quickly and settle later.
- For MCQs, $P$ includes a guessing floor of $1/k$ for $k$ options.
- Initial item rating comes from the rubric's `initial_elo` (§4.1); variants of a template start from the template family's mean rating.
- Concept mastery: an Elo-style rating per (student, concept), updated by each tagged item weighted by tag weight, with **time decay** toward the student's subject rating (models forgetting). Reported as a probability with uncertainty from $n$.
- Ratings are mapped onto the θ scale so later stages share the output contract.

**Stage 2: IRT (3PL shown; Rasch/2PL are special cases)**

$$P_i(\theta) = c_i + (1-c_i)\,\frac{1}{1+e^{-a_i(\theta-b_i)}}$$

- Rasch: $a_i = 1, c_i = 0$. 2PL: $c_i = 0$. Elo ratings seed starting values; template families give hierarchical priors, so a new variant borrows strength from its family.
- **Calibration:** nightly marginal maximum likelihood (or Bayesian) fit with priors (library: `girth`/`py-irt`, wrapped). Parameters are versioned in `item_params`.
- **Student ability θ:** per exam × subject, estimated by EAP after each session, and stored with its standard error.

**Stage 3: BKT per skill (syllabus concept)**

For each concept: `p_L0`, `p_T`, `p_G`, `p_S` (defaults per subject, later fitted with EM). After each response:

- correct: $P(L\mid c)=\frac{P(L)(1-S)}{P(L)(1-S)+(1-P(L))G}$
- wrong: $P(L\mid w)=\frac{P(L)S}{P(L)S+(1-P(L))(1-G)}$
- then: $P(L_{t+1}) = P(L\mid\cdot) + (1-P(L\mid\cdot))\,T$

A question tagged with several concepts updates each concept, weighted by tag weight.

**Switching rule (per scope, data-driven)**

- `learner_model_stage(scope_type, scope_id, stage)` records the active stage for each item, subject or concept. Different parts of the pool can be on different stages at the same time.
- A scope moves to the next stage only when **both** hold:
  1. It meets a data threshold (config). Starting values: IRT per item ≥ 200 responses (≥ 50 with a template-family prior); BKT per concept ≥ 30 students with ≥ 10 responses each.
  2. In **shadow mode**, the next-stage model beats the current one on held-out responses (lower log-loss and no worse AUC) over a rolling evaluation window.
- Results are stored in `learner_model_stage.eval_metrics_jsonb`. Falling back to the previous stage is a config switch.
- Elo keeps running in the background for all scopes, as a fallback and a sanity check.

#### 5.6.2 Misconception tracking and validity (G-16)

- `student_misconception_state(user, misconception_id, count, last_seen, strength)`, with exponential decay. A misconception is observed from a chosen distractor's tag or, for numerical answers, from a match in `question_wrong_answer_map` (G-05). Unmatched numerical answers get no diagnosis until the D9 classifier exists.
- When `strength` passes a threshold, the Remediation Planner enqueues a micro-quiz of items whose *correct* answer requires avoiding that misconception. Each such quiz includes at least one **probe item** for that misconception.
- **Validity check:** `probe_results` records whether flagged students fail the probe. Per misconception code, compare the probe failure rate of flagged vs. unflagged students. Codes with low validity are demoted (no longer shown as a diagnosis) and sent to SMEs to rewrite.
- **Remediation policy per subject** comes from the pack (X-9): `misconception_quiz` (JEE) or `spaced_repetition` (memory-heavy subjects such as GA, later).

#### 5.6.3 Selection policies (pluggable `Selector` interface)

| Mode | Policy |
|---|---|
| Full mock test | **Linear fixed-form**, assembled from the mock partition to the pack blueprint (section counts, topic coverage, target difficulty distribution matching the real exam). The real exams are not adaptive, so mocks are not either. |
| Adaptive practice | Stage 1: items whose expected success $P$ is near a target (≈ 0.6–0.7); later stages: maximum Fisher information at θ. Both with *randomesque* exposure control (pick randomly from the top 5), content and archetype balancing, and no repeats within the window. |
| Weak-topic micro-quiz | Lowest-mastery concepts × difficulty just above the student's level (desirable difficulty), plus misconception-targeted items and probes. |
| Revision | Spaced repetition over previously-wrong items. |

#### 5.6.4 Score prediction (X-8, G-17)

- Prediction is a pack-level `PredictionPlugin`. **`nta_percentile` (JEE Main):** map θ to the expected score on a reference blueprint (a sum over items of $P_i(\theta)$ × marks, minus the negative-marking expectation), then to a percentile band calibrated against official NTA percentile/score data. Later Railways uses `rrb_normalised_cutoff` (shift normalisation + category-wise cutoffs).
- Always shown as a range, with an "estimate" label.
- **Post-exam calibration:** after each real exam session, the app asks users to report their actual result (`exam_results_reported`, optional and consented). These outcomes recalibrate the mapping over time.

#### 5.6.5 Attempt-strategy analytics (G-10)

Computed per mock from `responses` and `attempt_events`: accuracy vs. attempt rate per section, time sinks (questions with time well above the item's median), net marks lost to negative marking, and a recommended skip threshold (attempt when the estimated $P$ of being right exceeds the break-even probability implied by the marking scheme, e.g. 0.2 for +4/−1). The break-even probability is computed from the pack's scoring rules, so the same logic works for any exam.

### 5.7 Test Delivery (Serving Plane)

- On test start, the server assembles the paper (fixed-form selection happens in < 500 ms from indexed pool queries) and returns a **session manifest** with all question payloads for the section. The client then navigates locally, with no network round-trip per question.
- **Autosave:** the client keeps answers in IndexedDB and syncs a batch of events every 10 s and on every answer change (debounced). The server is the source of truth at submit. Timers are server-authoritative (`started_at`, `deadline`), and the client displays local countdown time.
- **Answer keys are never sent before submission.** Solutions are fetched after submit.
- **Event telemetry** (`attempt_events`): `view`, `answer`, `change`, `clear`, `mark_review`, `focus_lost`, with client timestamps. These are used for time-per-question, attempt-strategy and behaviour analytics, and feed the product-analytics event taxonomy (BRD metrics section).
- **Test-player skin (X-12, R-10):** the pack's `player_skin` selects a frontend skin. `nta_cbt` replicates the NTA CBT interface: question palette with the five states (not visited / not answered / answered / marked for review / answered & marked for review), section tabs, the "Save & Next" / "Mark for Review & Next" / "Clear Response" actions, and the NTA layout. Other skins (e.g. `rrb_cbt`) are added as new skin modules, not by changing the player.
- **Bilingual display (X-11):** when `display.bilingual` is true, the player shows each question's language versions with a toggle or side by side. Not used for JEE Main.
- **Rendering:** KaTeX + `mhchem`, with server-side pre-rendering to HTML for low-end devices. Images go through the CDN in WebP format with width variants.
- **Entitlements:** session creation checks `exam_purchases` (or the pack's `free_allowance`) for the student and exam.

---

## 6. Data Model (PostgreSQL)

Core tables (simplified; all include `created_at`, `updated_at`, UUID primary keys). All marks and scores are `NUMERIC(6,3)`.

```
-- Exam configuration
exams(id, code, name, family)                                    -- family: MEDICAL, ENGINEERING, BANKING...
exam_pattern_versions(id, exam_id, stage_code, version, config_jsonb, active_from, active_to)
subject_families(id, code, name)                                 -- STEM_PCM, STEM_BIO, GOVT_QUANT, ...
subjects(id, code, name, subject_family_id)
syllabus_nodes(id, subject_family_id, subject_id, parent_id, level, name, ncert_ref, meta_jsonb)
exam_node_map(exam_id, node_id, in_syllabus bool, weightage)
concept_edges(src_id, dst_id, type, weight, evidence_jsonb)

-- Content sources
source_documents(id, title, publisher, source_url, acquisition_record NOT NULL, licence_tier, licence_note, s3_key, checksum, disabled_at)
tier_purpose_policy(tier, purpose, allowed, requires_controls)
chunks(id, document_id, node_ids uuid[], heading_path, content_md, embedding vector(1024), tokens)
pyq_items(id, exam_id, year, shift, payload_jsonb, answer_jsonb, node_ids uuid[], embedding vector(1024), display_allowed bool default false)
misconceptions(id, subject_family_id, subject_id, code, description, explanation_template, node_ids uuid[], validity_status)
problem_archetypes(id, subject_family_id, node_id, code, description)

-- Questions
questions(id, subject_family_id, primary_node_id, question_type, status, current_version_id, origin, item_family_id null, archetype_id null)
                                                                  -- origin: AI_GEN, AI_TEMPLATE, SME_AUTHORED, LICENSED, PYQ
question_versions(id, question_id, version, language, payload_jsonb, solution_md, embedding vector(1024), valid_from, valid_until null)
question_options(id, question_version_id, label, content_md, is_correct, misconception_id null)
question_wrong_answer_map(question_version_id, wrong_value, tolerance, misconception_id)   -- numeric-entry diagnosis
question_tags(question_id, node_id, weight)
question_exam_eligibility(question_id, exam_id, pattern_version, style_tags, difficulty_tag)  -- one item may serve several exams
question_provenance(question_version_id, chunk_ids uuid[], pyq_ids uuid[], template_id null, prompt_versions jsonb, model_ids jsonb, trace_id)
question_verifications(question_version_id, kind, verifier_code, code, result_jsonb, passed, sandbox_ms)
                                                                  -- kind: verify, blind_solve (answer, agreement, solve_effort), translation
item_templates(id, family_id, subject_family_id, param_schema_jsonb, verifier_code, generator_prompt_version, status, approved_by, approved_at)
item_params(question_id, version, model ['ELO'|'RASCH'|'2PL'|'3PL'], a, b, c, se_b, n_responses, fit_stats_jsonb, calibrated_at)

-- Generation & review
generation_jobs(id, kind, spec_jsonb, status, attempts, tokens_in, tokens_out, cost_usd, error, trace_id)
review_tasks(id, question_version_id, template_id null, reviewer_id, review_mode, risk_score, decision, reason_code, notes, decided_at)  -- review_mode: FULL, LIGHT, SAMPLED
category_review_policy(exam_id, subject_id, question_type, mode, reviewed_n, approval_rate, report_rate, updated_at)
llm_calls(id, job_id, agent, provider, model, effort, tokens_in, tokens_out, cache_read_tokens, cost_usd, latency_ms, stop_reason, created_at)  -- partitioned by month
question_reports(id, question_id, user_id, reason, details, status)

-- Users & compliance
users(id, email, google_sub, phone_e164 null, name, dob, is_minor, locale, status)
guardian_consents(id, user_id, guardian_contact, method, verification_ref, verified_at, revoked_at)
consent_records(id, user_id, purpose, granted bool, policy_version, at)
user_exam_targets(user_id, exam_id, pattern_version, target_date)
exam_purchases(id, user_id, exam_id, price_inr NUMERIC(8,2), includes_jsonb, gateway_ref, status, valid_until)   -- replaces subscriptions
exam_results_reported(user_id, exam_id, session_label, reported_percentile, reported_score, at)

-- Assessment
test_sessions(id, user_id, exam_id, stage_code, mode, pattern_version, blueprint_jsonb, started_at, deadline, submitted_at, score_jsonb)
session_items(session_id, position, question_version_id, section)
responses(id, session_id, question_version_id, response_jsonb, is_correct, chosen_option_id, misconception_id, time_ms, changes, marks NUMERIC(6,3))
attempt_events(id, session_id, question_version_id, type, client_ts, server_ts, data_jsonb)   -- partitioned by month

-- Learner model
learner_model_stage(scope_type, scope_id, stage, switched_at, eval_metrics_jsonb)   -- scope_type: item, subject, concept; stage: ELO, IRT, BKT
elo_ratings(entity_type, entity_id, scope_id, rating, k_factor, n, updated_at)       -- entity_type: student, item, student_concept
student_ability(user_id, exam_id, subject_id, model, theta, se, updated_at)
student_skill_state(user_id, node_id, model, p_mastery, se, n_obs, updated_at)
student_misconception_state(user_id, misconception_id, strength, count, last_seen)
probe_results(user_id, misconception_id, probe_question_id, failed bool, at)
seen_items(user_id, question_id, last_seen_at)
```

Indexing notes: HNSW indexes on the `embedding` columns. Composite index `questions(status, question_type, primary_node_id)`. A partial index on `status = 'PUBLISHED'`. An index on `question_versions(valid_until)` for the nightly retirement job. Monthly partitions for `attempt_events` and `responses`.

---

## 7. API Design (Core API, REST/JSON, versioned `/v1`)

| Area | Endpoint | Purpose |
|---|---|---|
| Auth | `POST /v1/auth/email-otp/request`, `POST /v1/auth/email-otp/verify`, `POST /v1/auth/google` (SMS OTP later) | Login; JWT access token (15 min) + rotating refresh token |
| Consent | `POST /v1/consent/guardian`, `POST /v1/consent/guardian/verify` | Parental consent flow for minors |
| Catalog | `GET /v1/exams`, `GET /v1/exams/{code}/syllabus`, `GET /v1/exams/{code}/offer` | Exam packs, syllabus tree, price and inclusions (from pack config) |
| Profile | `PUT /v1/me/targets` | Target exam(s) and date |
| Practice | `POST /v1/sessions` `{mode, exam, stage, filters}` | Create practice / mock / micro-quiz session → manifest (entitlement checked) |
| Delivery | `POST /v1/sessions/{id}/events` (batched), `POST /v1/sessions/{id}/submit` | Autosave, submit |
| Results | `GET /v1/sessions/{id}/result`, `GET /v1/sessions/{id}/solutions`, `GET /v1/sessions/{id}/strategy` | Score, per-item solutions + misconception feedback, attempt-strategy analytics |
| Analytics | `GET /v1/me/mastery`, `GET /v1/me/misconceptions`, `GET /v1/me/prediction` | Dashboard |
| Outcomes | `POST /v1/me/exam-results` | Optional report of the actual exam result |
| Recommendations | `GET /v1/me/next` | Next best activity |
| Reports | `POST /v1/questions/{id}/report` | Flag a question |
| Billing | `POST /v1/billing/checkout {exam}`, `POST /v1/billing/webhook` | Per-exam purchase via the payment gateway |
| Admin | `/v1/admin/exam-packs`, `/v1/admin/sources`, `/v1/admin/generation-jobs`, `/v1/admin/review-queue`, `/v1/admin/templates`, `/v1/admin/questions/{id}`, `/v1/admin/learner-model/stages` | Content ops, review, template approval, learner-model stage status (RBAC: `admin`, `content_ops`, `sme:<subject>`) |

An OpenAPI spec is generated by FastAPI. A typed TypeScript client is generated for the frontend.

---

## 8. Technology Stack

| Layer | Choice | Rationale |
|---|---|---|
| Frontend | Next.js (React, TypeScript), PWA, Tailwind, KaTeX + mhchem, IndexedDB (Dexie); skin modules per `player_skin` | SEO for marketing pages, offline-tolerant test player |
| Admin console | Same Next.js app, `/admin` routes | One frontend codebase |
| Core API | Python 3.12, FastAPI, Pydantic v2, SQLAlchemy 2 + Alembic | Shares models with the AI pipeline |
| Async jobs | Celery + **Valkey** (BSD-licensed Redis fork) as broker; Celery Beat for schedules | Mature; permissive licence |
| AI orchestration | LangGraph, Anthropic Python SDK (via `llm_gateway`) | Explicit graph state; fixed topology |
| Verification | SymPy (+ `sympy.physics.units`), NumPy in `sandbox-svc` (gVisor RuntimeClass); later Z3 / python-constraint, RDKit | Deterministic answers; plugin per verifier |
| Learner model | Own Elo implementation; `girth` / `py-irt` for IRT; `pyBKT` or own EM for BKT | Staged (§5.6) |
| Database | PostgreSQL 16 + pgvector, run by the **CloudNativePG** operator (Apache 2.0) or a portable managed Postgres; Barman backups to object storage | One store for OLTP, graph-lite, vectors |
| Cache | Valkey | Sessions, rate limits, hot pool indexes |
| Object storage | Any **S3-compatible** store: the provider's (S3, GCS via S3 API, Blob via gateway) or **SeaweedFS** (Apache 2.0). *Not MinIO CE: it is in maintenance mode, with no official binaries or images* | Documents, images, DB backups |
| CDN | Cloudflare free plan in front of the cluster (optional) | Static assets, TLS, basic DDoS protection at zero cost |
| Document parsing | Docling (primary), MinerU (fallback). See §5.1 | No per-page fees |
| Embeddings | bge-m3 served on CPU (sentence-transformers or HF text-embeddings-inference) | Multilingual, no API cost |
| Ingress / TLS | **Traefik** (bundled with k3s; Gateway API capable) + cert-manager + Let's Encrypt. *Not ingress-nginx: retired in March 2026* | Free TLS, maintained controller |
| Observability | Prometheus + Grafana + Loki, OpenTelemetry Collector; `llm_calls` table for LLM cost/latency; GlitchTip (Sentry-compatible, open source) for errors | Fully self-hosted |
| Product analytics | Self-hosted PostHog (from S7), behind consent | Funnel, cohorts, experiments |
| Secrets / deploy | SOPS or Sealed Secrets; Helm charts; GitHub Actions (build/push images) + Argo CD (GitOps) or `helm upgrade` from CI | Free tiers / open source |
| Infrastructure as code | **Terraform** for cloud resources (VMs or managed Kubernetes, network, firewall, DNS, buckets, managed Postgres if used); one module per provider; remote state in the provider's object storage with locking; `plan` on PR, approved `apply` on `main`. Helm/Argo CD manage everything inside the cluster. *Licence: Terraform is BSL 1.1, free for managing our own infrastructure; OpenTofu (MPL 2.0) is a drop-in fork if needed* | Reproducible environments; provider swap = new module (D-5) |
| Local dev | **k3d** (k3s in Docker) + Tilt for hot reload; the same Helm charts as production | Dev/prod parity |
| Hosting | Any provider (AWS, GCP, Azure or VM providers; credits or cheapest), preferring an Indian region for latency and data residency | Portable (D-5) |
| Payments / auth | Razorpay (or Cashfree), pay per transaction; Google OAuth + email OTP (SMTP via a free-tier email service; check daily sending limits before launch); SMS OTP later | Indian market fit, minimal fixed cost |

---

## 9. Repository Structure (Monorepo)

```
RankForge_AI/
├── docs/                      # BRD, HLD, TDD, gap analysis, ADRs (docs/adr/NNNN-*.md)
├── exam_packs/                # jee_main/ (pack.yaml, syllabus.yaml, misconceptions.yaml); neet_ug/ later
├── subject_families/          # stem_pcm/ (shared syllabus nodes, misconceptions, archetypes)
├── apps/
│   ├── web/                   # Next.js student app + admin console; skins/ (nta_cbt, ...)
│   └── api/                   # FastAPI service
├── services/
│   ├── workers/               # Celery: ingestion, generation, templates, calibration
│   ├── sandbox/               # sandbox-svc
│   └── embedder/              # bge-m3 serving
├── packages/
│   ├── core/                  # domain models, exam pack loader + schema, scoring, question-type plugins
│   ├── knowledge/             # retriever, graph & vector repositories
│   ├── generation/            # LangGraph graph, agents, prompts (versioned), verifiers/, distractors/
│   ├── adaptive/              # LearnerModel (elo/, irt/, bkt/), selectors, prediction/
│   └── llm_gateway/           # model routing, batching, caching, metering
├── evals/                     # golden sets, eval runners, reports
├── deploy/                    # terraform/ (modules + staging/prod roots), helm charts, k3d config, Tiltfile, environment values (local/staging/prod)
└── tests/                     # incl. fixtures/exam_packs/rrb_ntpc_fixture (§18)
```

`data/` and `corpus/` (local source files) are listed in `.gitignore` and must never be committed (G-20).

---

## 10. Security & Compliance

- **AuthN/Z:** JWT with short TTL, refresh rotation, RBAC for admin/SME roles, MFA for internal users.
- **Sandbox** as described in §5.3. The generation workers themselves never `exec` model code.
- **Prompt-injection hygiene:** ingested documents are data, not instructions. They are placed in clearly delimited context blocks, and agents use fixed tool sets (none can access the network or the DB directly).
- **DPDP Act 2023 and DPDP Rules (G-19):**
  - The DPDP Rules were notified in November 2025 with obligations phased in over about 18 months (around May 2027). **Verify the exact dates and rule numbers before S3**, because S3 ships accounts and consent.
  - Age capture at sign-up. Minors go through **verifiable** guardian consent before any processing beyond what onboarding requires. The Rules expect the platform to confirm the guardian is an identifiable adult, e.g. through identity details already held or a virtual token from an authorised provider such as DigiLocker. An email link alone may not be enough. The mechanism is decided with the legal opinion (§5.1 legal gate) and recorded in `guardian_consents.method` / `verification_ref`.
  - Consent rules are **age-based, not exam-based**: adult users (most Railways candidates later) skip the guardian step.
  - Consent-flow drop-off is a measured funnel step (BRD metrics section).
  - Purpose-bound consent records with policy versions; data-principal rights endpoints (access, correction, erasure); a grievance officer contact.
  - No tracking-based advertising or behavioural profiling of minors beyond educational adaptivity disclosed in consent.
  - Breach response runbook.
- **Data protection:** encryption at rest (encrypted volumes; encrypted backups) and in transit (TLS 1.2+). Kubernetes NetworkPolicies isolate the database and the sandbox namespace. PII columns are separated and access-logged. Analytics/training exports are pseudonymised.
- **Content protection:** watermarking per user and session on question payloads, plus rate limits on session creation, to deter scraping of the pool.
- **Source hygiene (G-20):** acquisition pre-check at ingestion (§5.1); local corpora excluded from git.
- **Payments:** no card data touches our servers (gateway-hosted checkout); webhooks are signature-verified. Minors' purchases are paid through the guardian's payment method where the gateway requires it.

---

## 11. Observability & Evaluation

- **Generation dashboards (Grafana over `llm_calls` and the job tables; Langfuse later):** verifier pass rate per verifier plugin, **blind-solve agreement rate**, critic pass rate (A and B) per category, retries per item, sandbox duration and failure rate, cost per published item (LLM, and total including review), dedup rejection rate, archetype coverage, SME approval and edit rate, template variant yield.
- **Serving SLOs:** API p95 < 300 ms, test-start p95 < 2 s, submit success ≥ 99.95%, event ingestion lag < 30 s.
- **Offline eval harness (`evals/`):**
  - A golden set of SME-validated items per category, plus a set of known-bad items (ambiguous, wrong key, out of syllabus, wrong physical model).
  - The Critic must catch ≥ 95% of known-bad items; the Blind Solver must disagree with ≥ 80% of the wrong-key items. Any prompt or model change must not regress approval-predictive metrics.
  - Runs in CI on changes to `packages/generation/prompts/**`, verifier plugins or the routing config.
- **Learner-model health:** held-out log-loss and AUC per stage and scope; shadow-mode comparisons; stage status per scope (§5.6.1).
- **Misconception validity:** probe failure rate of flagged vs. unflagged students per misconception code (§5.6.2).
- **Psychometric health:** item misfit, exposure rates, pool coverage heatmap (topic × difficulty × archetype) against the pool-sizing targets (§5.2), and θ distribution drift.
- **Content freshness:** items expiring in the next 30 days, retired items per week (relevant once a pack uses `freshness`).

---

## 12. Scalability & Performance

- **Serving plane is stateless** (FastAPI pods behind Traefik, Horizontal Pod Autoscaler on CPU/RPS). The session manifest design removes per-question requests.
- **Peak events** (all-India mocks): pre-assemble papers, warm Valkey, use queue-buffered event ingestion (events land in Valkey Streams and are flushed to Postgres in batches), and use a read replica for analytics queries.
- **Generation throughput** is governed by LLM rate limits, budget and review throughput, not compute. The pool filler adapts the concurrency of Batches API submissions.
- **Learner-model updates:** Elo updates run inline at submit (cheap); IRT/BKT fits run nightly in calibration workers.
- **Capacity sketch (MVP):** 5k concurrent test-takers × 1 event batch / 10 s ≈ 500 writes/s. This is comfortable for a single Postgres primary on a 4–8 vCPU node, provided events are written in batches. Exams with much larger candidate volumes (Railways later) revisit NFR-02 when their pack is onboarded.

---

## 13. Testing Strategy

| Level | What |
|---|---|
| Unit | Scoring engine with decimal marks (property-based tests against pack rules, incl. −⅓), Elo/IRT/BKT math (against reference values), question-type plugins, distractor uniqueness checks, break-even skip threshold |
| Contract | OpenAPI schema tests; Pydantic schemas for every LLM structured output; Exam Pack schema validation; every `Verifier`, `DistractorStrategy`, `PredictionPlugin` and `LearnerModel` implementation passes a shared contract test suite |
| Multi-exam | CI loads `tests/fixtures/exam_packs/rrb_ntpc_fixture` and runs pack load, paper assembly and scoring with no core-module changes (§18) |
| Pipeline | LangGraph run with a recorded/mocked LLM (fixtures) for deterministic CI; real-LLM smoke run nightly on a small budget |
| Sandbox | Escape and abuse tests (network, fork bombs, file system writes, infinite loops) must all fail safely |
| Learner model | Stage switching: shadow evaluation, threshold gating, fallback switch |
| Load | k6 scenarios for test start, event ingestion, and submit at 2× expected peak |
| E2E | Playwright: sign-up → consent → purchase → mock test (NTA skin) with network drop → resume → submit → solutions → strategy view |
| Quality | Eval harness (§11) gates releases of generation changes |

---

## 14. Delivery Plan: Vertical Slices (G-15)

**Constraints:** 2 engineers (D-3). Infra is production-grade from S0. **Slices reach production in order** (D-4). With two engineers, the next slice may be built while the previous one is hardened, but nothing from it ships first (restatement G-29, owner to confirm). Each slice introduces only the components it needs. Target: public launch in **October 2027** (latest **mid-November 2027**, G-30) for the **JEE Main January 2028 session**. A **free** closed beta runs from **mid-July to August 2027**.

The plan has three parallel tracks (G-27 to G-33). The feature-level breakdown is in [`ROADMAP.md`](ROADMAP.md).
- **Track A, engineering slices:** the table below.
- **Track B, content and review:** continuous from S2.
  - Physics from March: ≥ 2.8k items by beta open.
  - Chemistry and Maths from mid-May: ≈ 8.4k PCM at launch (45-day no-repeat window).
  - ≈ 13.8k by December 2027 (90-day window), per §5.2.
- **Track C, owner and business:** legal opinion (from Dec 2026), PRD (Jan 2027), business entity and gateway KYC (Apr 2027), beta recruiting (May 2027), marketing (Aug 2027).

| Slice | Target | Scope | Components introduced | Production exit criteria |
|---|---|---|---|---|
| **S0 Platform baseline** | Dec 2026 – Jan 2027 | Terraform; Kubernetes (k3s or managed, D-5); CI/CD; Postgres + pgvector with backups; S3-compatible storage; TLS; metrics and alerts; secrets | Terraform, cluster, Traefik, cert-manager, Postgres (CloudNativePG or managed), object storage, Prometheus/Grafana/Alertmanager, SOPS, GitHub Actions + `helm upgrade`. *Loki/OTel arrive in S2, GlitchTip in S3; Argo CD is optional (G-33)* | Hello-world API and web deployed through CI; staging rebuilt from Terraform; backup restored in a drill; alerts firing |
| **S1 Exam Pack + syllabus** | Feb 2027 | Pack loader with the full X-1 schema; plugin registry; JEE Main pack; `STEM_PCM` syllabus; syllabus browsable | `packages/core`, Catalog module, `/v1/exams` | JEE Main pack loads; RRB NTPC fixture loads in CI (§18); syllabus visible in production |
| **S2 Physics generation + review** | Feb – Apr 2027 | Legal opinion before T2/T3/T5 ingestion; staff identity + admin shell; source registry + tier gate + takedown; ingestion; retriever; pipeline with Verifier registry and Blind Solver; sandbox; review console + policy engine (manual promotion); publish + provenance; bake-off. *Item templates moved to S4 (G-33)* | Ingestion + generation workers, Valkey, sandbox-svc (gVisor), embedder, LLM Gateway, Loki/OTel, review console | ≥ 70% SME approval on the first 500 Physics numericals; Critic catches ≥ 95% of the bad set; blind-solve agreement, cost per published item and coverage measured; Track B Physics review starts |
| **S3 Practice + feedback** | Apr – May 2027 | PRD done; auth + guardian consent; data-rights endpoints + legal pages; practice; solutions; misconception feedback; Elo stage 1; **question reporting**; dashboard v1 | Identity & Consent, Assessment (practice), Adaptive (Elo), PWA, GlitchTip | A real student (incl. a minor with consent) signs up, practises Physics, gets misconception feedback and can report an item |
| **S4 Content scale-up** | May – Jun 2027 | Chemistry + Maths generation profiles and misconception libraries; item templates; pool filler; misconception remediation with probes; SME authoring | Scheduler targets, template generator | Chemistry and Maths items in review; templates producing variants; deficits drive jobs |
| **S5 Mock tests** | Jun – Jul 2027 | **Physics sectional mock first, then full PCM mock** (G-27); NTA CBT skin; decimal scoring; offline buffer; attempt-strategy analytics; re-scoring; watermarking; pre-beta load test; beta ops | Test player + `nta_cbt` skin, scoring engine, session manifest, offline buffer | E2E passes with a network drop; scoring verified; full PCM mock live by end of July; beta cohort onboarded |
| **S6 Payments** | Jul – Aug 2027 (during the free beta) | Per-exam purchase with config price; entitlements; free allowance; GST invoices; reconciliation; refunds | Billing module, gateway webhooks, reconciliation job | Test purchases in production; entitlements enforced; beta-to-paid conversion at beta end |
| **S7 Metrics + prediction** | Aug – Sep 2027 | PostHog + North Star; `nta_percentile` prediction; calibration workers; automatic review promotion; admin completion; "ask about this solution" | PostHog, prediction plugin, calibration workers | Funnel and North Star dashboards live; prediction shown |
| **Buffer + launch hardening** | Sep – Oct 2027 | 3–4 weeks of buffer; HA; load test at 2× peak; IRT/BKT shadow; security/DR review; **NTA bulletin pattern re-check** (G-30); marketing site; support | IRT/BKT shadow | SLOs met at 2× peak; pack matches the latest NTA bulletin |
| **Post-launch** | Nov 2027 – Apr 2028 | Grow the pool to ≈ 13.8k; January peak operations; February result collection (G-17); April-session sales | — | — |
| **S8+** | 2028 onward | NEET pack for the **2029** session; JEE Advanced; Hindi; Android; Railways/Banking packs; fine-tuning; Neo4j/Qdrant/Firecracker if triggers hit | Per ADR | Per ADR |

**Production readiness checklist (every slice):** deployed through CI from main; Helm values for staging and production; dashboards and alerts for the new components; backup/restore covered for any new data; runbook entry; security review of new endpoints; rollback tested.

---

## 15. Architecture Decision Records

ADR-0001 to ADR-0009 are summarised in HLD §13. The new ADRs live in `docs/adr/`.

1. ADR-0001: Postgres-first for graph + vectors (vs. Neo4j + Qdrant at launch).
2. ADR-0002: Exam Pack + question-type plugin model.
3. ADR-0003: Self-managed gVisor sandbox (vs. Firecracker now, vs. hosted code execution).
4. ADR-0004: LLM gateway, model routing, and batch-first generation.
5. ADR-0005: Risk-based SME review and the criteria for sampled review.
6. ADR-0006: Linear mocks + adaptive practice (vs. full CAT).
7. ADR-0007: Cloud-agnostic, portable open-source stack on Kubernetes (vs. provider-proprietary services).
8. ADR-0008: Modular monolith API (vs. microservices).
9. ADR-0009: Tier-based content policy enforced in code.
10. ADR-0010: Extension points X-1 to X-12 and subject families (G-01).
11. ADR-0011: Verifier registry and Blind Solver (G-04, G-07).
12. ADR-0012: Staged learner model, Elo → IRT → BKT (G-15a, D-10).
13. ADR-0013: Vertical-slice delivery, production-grade from S0 (G-15).
14. ADR-0014: Per-exam pricing as config (G-02).

---

## 16. Open Technical Questions

1. Diagram questions: which tool should SMEs use to author figures (e.g., SVG editor, ChemDraw export), and what is the storage format? Code-rendered figures (`figure_rule`) cover part of this later.
2. ~~Numerical tolerance rules for JEE numerical-value answers~~: closed. `answer_format` and `tolerance` are per pattern version in the pack; the generator back-solves to meet `answer_constraints` (G-09).
3. ~~Same item across NEET and JEE~~: closed. Shared through subject families where `exam_node_map` and the rubric allow (§4.0.2).
4. Self-host bge-m3 on CPU or GPU? This depends on ingestion volume.
5. Data retention period for `attempt_events`, given DPDP data minimisation.
6. Which provider for staging and production (sizing in §17)? Any portable option (D-5).
7. What exactly one exam purchase includes (owner Q-1); default: all mocks and practice of that exam for one exam cycle.
8. Guardian-consent verification mechanism under the DPDP Rules (pending the legal opinion).

---

## 17. Deployment Topology & Cost Model (Low Budget)

### 17.1 Kubernetes layout

| Namespace | Workloads |
|---|---|
| `edge` | Traefik, cert-manager |
| `app` | `web` (Next.js), `api` (FastAPI), HPA on both |
| `workers` | Celery workers: `ingest`, `generate` (incl. template variants), `calibrate`; Celery Beat |
| `sandbox` | `sandbox-svc` pods with `runtimeClassName: gvisor`; NetworkPolicy denies all egress |
| `data` | Postgres + pgvector (CloudNativePG, unless a managed Postgres is used), Valkey, SeaweedFS (unless provider S3-compatible storage is used) |
| `ml` | `embedder` (bge-m3, CPU) |
| `observability` | Prometheus, Grafana, Loki, OTel Collector, GlitchTip; PostHog from S7 |

### 17.2 Environments & sizing (estimates, to be validated with load tests)

| Environment | Where | Size |
|---|---|---|
| Local | Developer laptop, k3d | 16 GB RAM recommended; heavy components (embedder, observability) can be toggled off in Helm values |
| Staging / closed beta | 1 VM | ~8 vCPU / 32 GB RAM / 200 GB SSD runs the whole stack for a few hundred concurrent users |
| Production (launch) | 3 VMs (k3s HA control plane on all three) or managed Kubernetes | e.g. 3 × 8 vCPU / 32 GB; Postgres primary + 1 replica on separate nodes; nightly backups to off-cluster object storage |

Scale-out path: add worker nodes. Move to managed Kubernetes or a managed Postgres when it saves engineer time; the Helm charts stay the same (D-5).

### 17.3 LLM cost model (rough; replace with measured values from `llm_calls`)

Prices are Anthropic list prices as cached in Nov 2026, per million tokens (input / output):
- Opus 5.5: $4 / $20
- Sonnet 5.5: $2 / $10
- Haiku 5.5: $0.10 / $0.50

The Batch API halves these rates.

Assumptions for one generation attempt across all agents: about 25k input and 6k output tokens; about 60% of attempts pass the critic; about 80% of those pass SME review (≈ 48% of attempts become published items).

**Blind Solver (G-04):** about 5k input and 3k output tokens per attempt. On a Sonnet-class model in batch: 5k × $1 / 1M + 3k × $5 / 1M ≈ **$0.02 per attempt**, or ≈ **$0.04 per published item**. An open-weight solver via a hosted API is likely cheaper; measure in the bake-off. The second Critic pass (key-blind) adds roughly 20–30% to Critic input tokens; it is included in the 25k assumption.

| Generator setup | Approx. cost per attempt (batch) | Approx. cost per published item | 5k published items |
|---|---|---|---|
| All agents on Opus 5.5, plus Blind Solver | ~$0.13 | ~$0.27 | ~$1,350 |
| Agents 2–4 on Sonnet 5.5, critic on Opus 5.5, plus Blind Solver | ~$0.09 | ~$0.19 | ~$950 |
| Agents 2–4 on a cheap open-weight hosted model, critic on Opus 5.5 | lower; measured in the bake-off | — | — |
| **Template variants** (verifier + blind solve + distractors + originality guard only) | ~$0.03 | ~$0.04 | — |

Prompt caching of the stable prefix (system prompt, rubric, exam-pack instructions) should cut input cost further. Hard daily spend caps in the LLM Gateway stop runaway jobs. The generator is throttled to review throughput (§5.5), which keeps spend tied to what can actually be published.

### 17.4 Unit economics with price as an input (G-02)

**All figures are estimates.** Price is a config value (`pricing.price_inr`); ₹50 is a placeholder (D-2). A purchase gives access to one exam for one exam cycle (Q-1 default), so "paying users per month" means **new purchases per month**. Exchange rate assumed: ₹85 per USD.

**Fixed monthly cost (estimates; actual provider prices vary widely, credits may cover part)**

| Item | Beta (1 VM) | Production (3 VMs) |
|---|---|---|
| Compute (8 vCPU / 32 GB per VM) | ₹8,000 | ₹24,000 |
| Object storage, off-cluster backups | ₹500 | ₹1,500 |
| Domain, email, misc. | ₹500 | ₹1,500 |
| **Infra subtotal** | **₹9,000** | **₹27,000** |
| Content generation (amortised) | ~5k items generated during the beta period (2.8k Physics at open, plus early Chemistry/Maths; BRD BO-3) × ~$0.19 ≈ ₹81k, spread over 12 months ≈ ₹6,700 | Pool growth ~1.5k items/month × ~$0.19 ≈ ₹24,000 (less if templates supply most variants) |
| **Total fixed per month** | **≈ ₹15,700** | **≈ ₹51,000** |

SME review cost is excluded, because review is sourced by the owner (D-8). If reviewers are paid, add it here: it can exceed LLM cost per item.

**Variable cost per paying user**

| Item | Estimate |
|---|---|
| Payment gateway fee | ~2% of price + 18% GST on the fee ≈ **2.36% of price** |
| Serving-path LLM (capped "ask about this solution", later; ~20 Haiku calls per user per cycle) | ≈ ₹2.00 |
| Email, misc. | ≈ ₹0.50 |

Contribution per purchase = price × (1 − 0.0236) − ₹2.50.

**Break-even new purchases per month**

| Price (config) | Contribution per purchase | Beta (≈ ₹15,700/month) | Production (≈ ₹51,000/month) |
|---|---|---|---|
| ₹30 | ₹26.79 | **≈ 590** | **≈ 1,900** |
| ₹50 (placeholder) | ₹46.32 | **≈ 340** | **≈ 1,100** |
| ₹99 | ₹94.16 | **≈ 170** | **≈ 540** |

**Minimum viable price** for an expected volume $N$ purchases per month: $\text{price}_{min} = \dfrac{F/N + 2.50}{1 - 0.0236}$, where $F$ is the fixed monthly cost. For example, at production cost and 2,000 purchases/month, $\text{price}_{min}$ ≈ ₹29; at 500 purchases/month, ≈ ₹107.

**Design rules that keep these numbers true**
- The serving path makes no unbounded LLM calls: explanations and misconception feedback are pre-generated; any live LLM feature has a per-user cap in config.
- Templates are the cheapest supply of new items; the scheduler prefers them where the archetype allows.
- Re-run this model at the end of every slice with measured `llm_calls` costs and the actual provider bill.

---

## 18. Onboarding Exercise: RRB NTPC (paper test of the multi-exam standard)

**Purpose:** prove that a structurally different exam can be onboarded by filling in X-1 to X-12 only (gap_analysis §3.5). Pattern figures are from memory and must be **verified against the current RRB notification**.

**Assumed pattern (verify against notification):** CBT-1: 100 questions, 90 minutes (General Awareness 40, Mathematics 30, General Intelligence & Reasoning 30), +1 / −⅓. CBT-2: 120 questions, 90 minutes (GA 50, Maths 35, Reasoning 35), +1 / −⅓. Followed by a typing or aptitude test (out of scope) and document verification. Bilingual English/Hindi display.

| # | Extension point | What RRB NTPC supplies | Files / tables / plugins touched |
|---|---|---|---|
| X-1 | Exam Pack | `stages: [CBT_1, CBT_2]`, sections above, scoring `{correct: 1.0, wrong: -0.333, unattempted: 0.0}`, `languages: [en, hi]`, `display.bilingual: true`, `subject_family_refs: [GOVT_QUANT, GOVT_REASONING, GOVT_GA]`, `pricing` | `exam_packs/rrb_ntpc/pack.yaml`; rows in `exams`, `exam_pattern_versions` (two `stage_code`s) |
| X-2 | Question-type plugin | `MCQ_SINGLE` only (existing) | None |
| X-3 | Verifier | Maths: `sympy_numeric` (existing). Reasoning: `constraint_solver` (new plugin, proves uniqueness). Non-verbal reasoning: `figure_rule` (new plugin). GA: `grounding_check_dated` (new plugin) | `packages/generation/verifiers/constraint_solver.py`, `figure_rule.py`, `grounding_check_dated.py`; sandbox image adds `z3`, `constraint`, plotting libraries |
| X-4 | Distractor strategy | Maths: `code_mutation` (existing). Reasoning: `constraint_flip` (new). GA: `confusable_entity` (new) | `packages/generation/distractors/constraint_flip.py`, `confusable_entity.py` |
| X-5 | Generation profiles | One profile per (subject, form): Maths, seating/puzzles, series, coding-decoding, syllogism, non-verbal, static GA, current affairs | `pack.yaml: generation_profiles` |
| X-6 | Quality rubric | Speed-oriented: `target_solve_time_s` ≈ [20, 60], `multi_concept_allowed: false`, criterion `shortcut_solvable`, reject over 90 s | `pack.yaml: quality_rubric` |
| X-7 | Grounding policy | Maths/Reasoning: `syllabus_bounded`; GA: dated sources only (T1, official government releases; news sites per their tier) | `pack.yaml: grounding_policy`; `source_documents` rows |
| X-8 | Prediction | `rrb_normalised_cutoff` (new plugin): shift normalisation + category-wise cutoffs | `packages/adaptive/prediction/rrb_normalised_cutoff.py` |
| X-9 | Remediation | Maths/Reasoning: `misconception_quiz`; GA: `spaced_repetition` | `pack.yaml: remediation` |
| X-10 | Freshness | GA current affairs: `{valid_days: 180, review_sla_hours: 48}`; static GA, Maths, Reasoning: `static` | `pack.yaml: freshness`; uses existing `question_versions.valid_until`, nightly retirement, fast-lane queue |
| X-11 | Language pipeline | `translate_and_verify` enabled for `hi`; Hindi maths/reasoning glossary | `subject_families/govt_*/glossary_hi.yaml`; existing graph node; bilingual SMEs in review routing |
| X-12 | Test-player skin | `rrb_cbt` skin (new skin module) | `apps/web/skins/rrb_cbt/` |

**Content work (not core changes):** `subject_families/govt_quant`, `govt_reasoning`, `govt_ga` syllabus trees, misconception libraries, archetypes; GA entity graph rows (R-8); source ingestion under the tier policy.

**Core modules checked for changes**

| Core module | Change needed? | Why not |
|---|---|---|
| Assessment (sessions, scoring, manifest) | No | `stages[]` and decimal marks already in the pack schema and scoring engine (§4.3) |
| Adaptive (learner model, selectors) | No | `LearnerModel` is exam-neutral; remediation mode and prediction come from the pack |
| Review & Quality | No | Fast lane and language routing are driven by pack config (§5.5) |
| Identity & Consent | No | Consent is age-based; adults skip the guardian step |
| Billing | No | Price and inclusions are pack config |
| LangGraph topology | No | Same nodes; profiles select plugins; `translate_and_verify` already present |
| LLM Gateway | No | Routing is config per task |

**Result: PASS**, provided the extension points above are implemented as specified in S1 (schema) and the plugins are added when the pack is onboarded. Known non-core work that remains: higher peak-scale NFRs for crore-scale candidate volumes (§12), and the RRB-specific content sources (RRB does not consistently publish papers, so many available "PYQs" are T5 memory-based papers).

**CI guard:** `tests/fixtures/exam_packs/rrb_ntpc_fixture` (with stub plugins) is loaded, assembled and scored in CI from S1 onward, so a JEE-only assumption that sneaks into core fails the build.
