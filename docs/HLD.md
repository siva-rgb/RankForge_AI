# RankForge AI — High-Level Design (HLD)

| Field | Value |
|---|---|
| Document version | 0.2 (Draft) |
| Date | 2026-11-27 |
| Status | For review |
| Audience | Engineering team, technical reviewers, stakeholders |

> **JEE Main is the first exam built. RankForge is multi-exam by design: new exams are onboarded through Exam Packs and plugins (see TDD §4), with no core changes.**

**Change log**
- 0.2 (2026-11-27): Architect pass against `gap_analysis.md`.
  - Multi-exam principle and the 12 extension points (G-01, G-25, X-1..X-12). Onboarding procedure in §11 rewritten, replacing the inaccurate "no core changes in Assessment/Adaptive" claim (G-01).
  - Subject families in the data architecture (§7.1, §7.4; gap §3.4, R-7).
  - Generation flow with the Verifier plugin, Blind Solver, two-pass critic and the translation step (G-04, G-07, R-6).
  - Numerical misconception diagnosis via `question_wrong_answer_map` (G-05).
  - Staged learner model, Elo → IRT → BKT (G-15a, D-10).
  - Per-exam purchase with price as Exam Pack config (G-02, D-2).
  - DPDP Rules 2025 consent flow, age-based (G-19).
  - Cloud-agnostic redefined as portable building blocks (D-5). Production-grade deployment from S0 and vertical-slice delivery (G-15, D-3, D-4).
  - ADR-0010..0014 added (§13). Version aligned (G-23).
- 0.1 (2026-11-16): Initial draft.

### Document map

| Document | Answers |
|---|---|
| [`BRD.md`](BRD.md) | *What* we build and *why* (business requirements) |
| **`HLD.md`** (this) | *How the system is shaped*: components, interactions, deployment, data, cross-cutting concerns |
| [`TDD.md`](TDD.md) | *How each part works in detail*: schemas, algorithms, APIs, agent pipeline, milestones |
| [`DATA_SOURCES.md`](DATA_SOURCES.md) | *Which content* we use and for which purpose |
| [`FINETUNING_RESEARCH.md`](FINETUNING_RESEARCH.md) | Model optimization and fine-tuning plan |
| [`gap_analysis.md`](gap_analysis.md) | Gap register (`G-xx`) driving this revision |
| [`adr/`](adr/README.md) | Architecture Decision Records |

---

## 1. Scope

The HLD covers the whole RankForge AI platform. **Release 1 is JEE Main, B2C.** The platform is designed so later exams (NEET, JEE Advanced, Railways, Banking, SSC) plug in through the extension points in §2.1 without changing the architecture. **Railways (RRB NTPC / Group D) is the reference second exam** for checking that each design decision generalises, because it differs from JEE on almost every axis (speed vs. depth, fractional marking, current affairs, bilingual display, multi-stage exams).

---

## 2. Architecture Drivers

| Driver | Source | Architectural response |
|---|---|---|
| **Multi-exam from day one** | BRD BR-EX-*, gap §1, G-01 | Exam-neutral core; everything exam-specific goes through the 12 extension points (§2.1); content owned by **subject families** (§7.4); the generation graph topology is fixed for all exams |
| Exam-grade question quality | BRD BO-1, BR-QG-* | Multi-agent pipeline with a **Verifier plugin** (code-verified keys where possible), an independent **Blind Solver**, a two-pass critic, originality guard, risk-based SME review |
| Low budget, cost recovery | BRD §0, D-2 | Open-source stack; modular monolith; batch AI generation; spend caps; **near-zero per-user LLM cost on the serving path** (pool-first, pre-generated explanations) |
| Cloud-agnostic (D-5) | BRD §0 | **Portable building blocks**: Kubernetes, S3-compatible object storage, PostgreSQL, OCI images. Any provider (AWS, GCP, Azure, VMs), including its managed equivalents, **behind portable interfaces**. No provider-proprietary APIs in application code |
| 2 engineers, production-grade, one feature at a time (D-3, D-4) | Owner decision | Production platform baseline in S0; **vertical-slice delivery** (§8.3); each component introduced in the first slice that needs it |
| Instant test experience on cheap phones | BRD NFR-01, NFR-04 | Pre-generated question pool; session manifest (no request per question); PWA with offline buffer |
| Diagnose *why* students fail | BRD BR-AN-* | Misconception-tagged distractors, a wrong-answer map for numerical answers, a staged learner model (Elo → IRT → BKT) |
| Minors' data & copyright | BRD BR-AC-02, §10.1 | Age-based consent service (DPDP Rules 2025), data classification, tier-based content policy enforced in code |
| Review capacity | BRD BR-QA-03, D-8 | Risk-ordered review queue; template-level approval; generation throttled to review capacity |

### 2.1 Extension points (detail in TDD §4)

**Onboarding an exam = filling in these points.** Anything not listed here is core and stays exam-neutral.

| # | Extension point | Kind | What varies per exam |
|---|---|---|---|
| X-1 | **Exam Pack** (`pack.yaml`) | Config | Subjects, `stages[]`, sections, year patterns, decimal scoring, languages, display mode, pricing |
| X-2 | **Question-type plugin** (`QuestionTypePlugin`) | Code plugin | Payload schema, validation, scoring, rendering |
| X-3 | **Verifier plugin** (`Verifier`) | Code plugin | How the key is proven: `sympy_numeric`, `constraint_solver`, `grounding_check`, `grounding_check_dated`, `figure_rule` |
| X-4 | **Distractor strategy** (`DistractorStrategy`) | Code plugin | `code_mutation`, `misconception_library`, `constraint_flip`, `confusable_entity` |
| X-5 | **Generation profile** | Config | Verifier, distractor strategy and enabled agents per subject × question type |
| X-6 | **Quality rubric** | Config | Critic criteria, difficulty levels, target solve time |
| X-7 | **Grounding policy** | Config | Which tiers and sources may ground which subject |
| X-8 | **Prediction plugin** (`PredictionPlugin`) | Code plugin | Raw score → predicted band (`nta_percentile`; later `rrb_normalised_cutoff`) |
| X-9 | **Remediation policy** | Config | `misconception_quiz` or `spaced_repetition` per subject |
| X-10 | **Freshness policy** | Config | `static`, or validity window + review SLA (current affairs) |
| X-11 | **Language pipeline** | Config + graph step | `translate_and_verify`, skipped for English-only packs |
| X-12 | **Test-player skin** | Frontend config | `nta_cbt` now; `rrb_cbt` later |

---

## 3. System Context (C4 Level 1)

```mermaid
flowchart TB
    student([Student<br/>JEE aspirant now; other exams later])
    guardian([Parent / Guardian<br/>consent for minors])
    sme([SME Reviewer<br/>subject-routed])
    ops([Content Ops / Admin])

    rf[[RankForge AI Platform]]

    claude[(Claude API<br/>generation, critic)]
    owm[(Open-weight model API<br/>bake-off, Blind Solver candidate)]
    pay[(Payment gateway<br/>Razorpay / Cashfree)]
    google[(Google OAuth)]
    smtp[(Email service<br/>OTP & notifications)]
    cdn[(CDN<br/>Cloudflare free)]
    src[(Content sources<br/>OpenStax · NCERT · NTA · books · public coaching material)]

    student -->|practice, mocks, analytics| rf
    guardian -->|verifies consent| rf
    sme -->|reviews questions & templates| rf
    ops -->|exam packs, sources, jobs| rf

    rf --> claude
    rf --> owm
    rf --> pay
    rf --> google
    rf --> smtp
    cdn --> rf
    src -->|ingested by Content Ops| rf
```

---

## 4. Logical Architecture

The platform has **two planes**, which share one database but have very different workloads:

- **Serving plane:** latency-sensitive and student-facing. It must stay fast even when AI generation is busy or down.
- **Content plane:** throughput-oriented background work: ingestion, generation, verification, calibration.

```mermaid
flowchart TB
    subgraph EXP[Experience Layer]
        pwa[Student PWA<br/>Next.js · player skins]
        adm[Admin & Review Console<br/>Next.js /admin]
    end

    subgraph SRV[Serving Plane: Core API, modular monolith]
        idm[Identity & Consent]
        cat[Catalog<br/>Exam Packs · Syllabus · plugin registry]
        asm[Assessment<br/>sessions · scoring]
        adp[Adaptive & Analytics<br/>LearnerModel · prediction · remediation]
        rev[Review & Quality]
        bil[Billing & Entitlements<br/>per-exam purchase]
        admm[Admin]
    end

    subgraph CNT[Content Plane: background workers]
        ing[Ingestion workers]
        gen[Generation workers<br/>LangGraph agents]
        cal[Calibration workers<br/>Elo · IRT · BKT shadow]
        sch[Scheduler<br/>pool filler · retirement]
    end

    subgraph SUP[Supporting Services]
        llm[LLM Gateway<br/>library]
        sbx[Sandbox service<br/>gVisor]
        emb[Embedder<br/>bge-m3]
    end

    subgraph DATA[Data Layer]
        pg[(PostgreSQL + pgvector)]
        vk[(Valkey<br/>cache · queue)]
        obj[(S3-compatible object storage)]
    end

    pwa --> SRV
    adm --> SRV
    SRV --> pg
    SRV --> vk
    sch --> vk
    vk --> ing & gen & cal
    ing --> emb
    gen --> llm
    ing --> llm
    gen --> sbx
    gen --> emb
    CNT --> pg
    ing --> obj
```

### 4.1 Why a modular monolith for the API

With 2 engineers and a low budget, one FastAPI deployable with **strict internal module boundaries** is cheaper to build, run and debug than microservices:
- Each module owns its own tables.
- Modules call each other only through Python interfaces, never by reaching into another module's tables.

A module can be split out later if its load profile requires it. The likely first candidate is **Assessment event ingestion** during all-India mock events.

### 4.2 Plugin registry

The Catalog module loads each Exam Pack and resolves its plugin codes (question types, verifiers, distractor strategies, prediction, player skin) against a **registry** of installed plugins. A pack that names an unknown plugin fails validation at load time, never at runtime. Core modules depend only on the plugin interfaces.

---

## 5. Component Catalogue

| # | Component | Responsibility | Deployed as | Key dependencies | Detail |
|---|---|---|---|---|---|
| C1 | Student PWA | Practice, mock test player with exam-specific **skin** (X-12; NTA CBT palette for JEE Main), offline buffer, results, dashboard, bilingual rendering when the pack sets `display.bilingual` | `web` pods | Core API | TDD §5.7 |
| C2 | Admin & Review Console | Exam packs, sources, generation jobs, risk-ordered review queue, **template approval** | `web` pods (`/admin`) | Core API | TDD §5.5 |
| C3 | Identity & Consent | Google / email-OTP login, JWT, roles, **age-based** minor detection, verifiable guardian consent (DPDP Rules 2025), data-rights requests | API module | Email service, Google | TDD §7, §10 |
| C4 | Catalog | Exam Pack loading and validation (X-1), pattern versions and `stages[]`, syllabus tree, subject families, plugin registry (§4.2) | API module | Postgres | TDD §4 |
| C5 | Assessment | Paper assembly, session manifest, autosave events, submit, **decimal** scoring engine, re-scoring, wrong-answer-map lookup for numerical answers | API module | Postgres, Valkey | TDD §4.3, §5.7 |
| C6 | Adaptive & Analytics | **Staged `LearnerModel`** (Elo at launch → IRT → BKT, chosen per scope by `learner_model_stage`), misconception state, probe items, item selection, remediation per pack policy (X-9), score prediction via `PredictionPlugin` (X-8), attempt-strategy analytics | API module + calibration workers | Postgres | TDD §5.6 |
| C7 | Review & Quality | Question state machine, review modes (FULL/LIGHT/SAMPLED), template approval with sampled variant checks, reports, category policy, freshness review lane | API module | Postgres | TDD §5.5 |
| C8 | Billing & Entitlements | **Per-exam purchase** that unlocks attempting that exam's tests; price, inclusions and free allowance read from the Exam Pack `pricing` block (**₹50 is a placeholder**); checkout, webhooks, entitlement checks | API module | Payment gateway | BRD §6.7, TDD §17 |
| C9 | Ingestion workers | Tier check and acquisition-record gate, parsing (Docling/MinerU), chunking, syllabus mapping, graph edges, embeddings | `workers-ingest` | Embedder, LLM Gateway, object storage | TDD §5.1, DATA_SOURCES |
| C10 | Generation workers | Fixed-topology LangGraph pipeline with pluggable Verifier and DistractorStrategy, Blind Solver, two-pass critic, originality guard, dedup, archetype tagging, template variants, initial Elo rating | `workers-generate` | LLM Gateway, Sandbox, Embedder | TDD §5.2 |
| C11 | Scheduler | Pool-deficit computation from the pool-sizing model; enqueues jobs throttled to review capacity; nightly retirement of items past `valid_until` | Celery Beat | Postgres, Valkey | TDD §5.2, §5.5 |
| C12 | Calibration workers | Elo maintenance; IRT/BKT fits in **shadow mode** with held-out evaluation; stage switching per scope; anomaly detection (likely wrong keys); misconception probe validity | `workers-calibrate` | Postgres | TDD §5.6 |
| C13 | LLM Gateway | Model routing per agent (including a different model for the Blind Solver), batching, caching, structured output, spend caps, `llm_calls` metering | Python library inside workers/API | Claude API, open-weight API | TDD §5.4 |
| C14 | Sandbox service | Executes AI-written verifier code (SymPy, constraint solvers, figure rules) in isolation (no network, 5 s, 256 MB) | `sandbox-svc` pods (gVisor) | — | TDD §5.3 |
| C15 | Embedder | bge-m3 embeddings on CPU | `embedder` pods | — | TDD §5.1 |
| C16 | Knowledge store | Syllabus graph per subject family, chunks + vectors, PYQs, misconception library, problem archetypes; entity graph hook for GA (R-8) | Postgres schemas | — | TDD §5.1, §6 |

---

## 6. Key Flows

### 6.1 Content ingestion

```mermaid
sequenceDiagram
    actor Ops as Content Ops
    participant ADM as Admin Console
    participant API as Core API
    participant Q as Valkey queue
    participant ING as Ingestion worker
    participant OBJ as Object storage
    participant EMB as Embedder
    participant PG as Postgres

    Ops->>ADM: Upload document + tier + source record + acquisition record
    ADM->>API: POST /admin/sources
    API->>API: Tier check (T6 → reject); no acquisition record → reject
    API->>OBJ: Store file (restricted bucket for T2–T5)
    API->>Q: enqueue ingest(doc_id)
    Q->>ING: ingest(doc_id)
    ING->>OBJ: fetch file
    ING->>ING: Parse (Docling) → Markdown + LaTeX → structural chunks
    ING->>ING: Map chunks to subject-family syllabus nodes; extract concepts & edges (LLM)
    ING->>EMB: embed chunks
    ING->>PG: upsert chunks, vectors, edges (with tier)
    ING-->>ADM: status + spot-check sample
```

### 6.2 Question generation → review → publish

The graph topology is **the same for every exam**. The generation profile (X-5) selects the Verifier, DistractorStrategy and rubric.

```mermaid
sequenceDiagram
    participant SCH as Scheduler
    participant GEN as Generation worker
    participant KS as Knowledge store
    participant LLM as LLM Gateway
    participant SBX as Sandbox
    participant PG as Postgres
    actor SME as SME
    participant REV as Review Console

    SCH->>SCH: Compute pool deficits (pool-sizing model), cap by review capacity
    SCH->>GEN: generation job (exam pack, subject, type, difficulty) → generation profile
    GEN->>KS: Agent 1: hybrid retrieval (graph + vector; tier & grounding policy applied)
    GEN->>LLM: Agent 2: draft stem + solution
    GEN->>LLM: Agent 3: Verifier plugin writes check (e.g. SymPy / constraint model)
    GEN->>SBX: execute verifier
    SBX-->>GEN: authoritative answer (+ uniqueness proof where applicable)
    GEN->>LLM: Agent 3c: Blind Solver (different model; no solution, key or distractors)
    GEN->>GEN: compare blind answer with key; disagreement → raise risk, force FULL review
    GEN->>LLM: Agent 4: DistractorStrategy plugin (numerical: write wrong-answer map)
    GEN->>LLM: Agent 5 pass A: key-blind critic (solvable, unambiguous, single answer)
    GEN->>LLM: Agent 5 pass B: key-aware critic (pack rubric, difficulty, target solve time)
    alt critic fails (≤ 3 retries)
        GEN->>LLM: back to Agent 2 with feedback
    end
    GEN->>GEN: Originality guard + dedup + archetype tag
    GEN->>GEN: translate_and_verify (skipped for English-only packs)
    GEN->>GEN: Pre-calibrate: initial Elo rating from difficulty rubric
    GEN->>PG: save PENDING_REVIEW + risk score + provenance
    SME->>REV: open risk-ordered queue
    REV->>PG: approve / edit / reject (item or template)
    PG-->>PG: APPROVED → PUBLISHED (pool)
```

**Template path:** an approved `item_template` produces isomorphic variants, each run through the Verifier and Blind Solver. Variants inherit the template's approval and get sampled review.

**Wording rule:** published keys are described as *computationally verified and independently cross-checked*, never as "guaranteed correct".

### 6.3 Student takes a mock test

```mermaid
sequenceDiagram
    actor S as Student
    participant PWA as PWA (IndexedDB)
    participant API as Core API (Assessment)
    participant PG as Postgres
    participant VK as Valkey

    S->>PWA: Start JEE Main mock
    PWA->>API: POST /sessions {mode: mock}
    API->>API: Entitlement check (per-exam purchase or free allowance)
    API->>PG: Assemble paper from published pool (pack stage/pattern blueprint, unseen, valid items)
    API-->>PWA: Session manifest (questions, no answer keys) + server deadline + player skin
    loop during test
        S->>PWA: answer / change / mark for review
        PWA->>PWA: save locally (works offline)
        PWA->>API: batched events every ~10 s
        API->>VK: buffer events
        VK-->>PG: flushed in batches
    end
    S->>PWA: Submit (or deadline reached)
    PWA->>API: POST /sessions/{id}/submit (final answer set)
    API->>PG: Score with the pack's decimal marking scheme
    API-->>PWA: Result + solutions + misconception feedback + attempt-strategy analysis
```

### 6.4 Wrong answer → misconception feedback → remediation

```mermaid
flowchart LR
    A[Student answers wrong] --> T{Question type}
    T -- MCQ --> B{Chosen option tagged<br/>with misconception?}
    T -- numerical --> W{Answer matches an entry in<br/>question_wrong_answer_map<br/>within tolerance?}
    B -- yes --> C[Show targeted explanation<br/>e.g. 'forgot km/h → m/s']
    W -- yes --> C
    B -- no --> G0[Generic solution only]
    W -- no --> D[Later: classifier fallback<br/>for unmatched answers]
    D --> G0
    C --> E[Update misconception strength<br/>+ LearnerModel mastery]
    E --> F{Strength above<br/>threshold?}
    F -- yes --> P[Queue remediation per pack policy:<br/>misconception micro-quiz with probe item,<br/>or spaced repetition]
    F -- no --> H[Continue]
    P --> V[Probe result recorded →<br/>misconception validity metric]
```

The wrong-answer map is written by the Distractor Engineer, which runs its code mutations for numerical items too. No classifier is needed at launch; the classifier (FINETUNING D9) only handles numerical answers that match no stored mutation.

### 6.5 Sign-up with guardian consent (minors)

Consent depends on **age, not exam**. Most JEE users are minors; most Railways users are adults.

```mermaid
sequenceDiagram
    actor S as Student
    participant API as Identity & Consent
    actor G as Guardian
    S->>API: Sign up (Google / email OTP) + date of birth
    alt age < 18
        API->>G: Consent request
        G->>API: Verifiable consent (mechanism per DPDP Rules 2025, pending legal opinion)
        API->>API: Record consent (purpose-bound, policy version, verification method)
        Note over API: Until consent, only onboarding data is processed
    end
    API-->>S: Account active
```

- The **DPDP Rules 2025** were notified in November 2025 with obligations phased in over about 18 months (verify the exact dates). "Verifiable" consent may need more than an email link, e.g. verifying that the guardian is an identifiable adult. The mechanism is chosen after the legal opinion (BRD §13; gap G-11, G-19).
- Consent drop-off is measured as a funnel step (gap G-18).

### 6.6 Nightly calibration

Calibration workers read the previous day's responses and then:
1. Update Elo ratings (also updated online after each session).
2. Fit IRT and BKT **in shadow mode** for scopes with enough data, and score them against the current stage on held-out responses.
3. Switch a scope (item, subject or concept) to the next stage when its data threshold is met **and** the new model wins; record it in `learner_model_stage`. Fallback is a config switch.
4. Recompute misconception statistics, including which distractors students actually pick and probe validity.
5. Flag anomalous items (e.g. negative discrimination, a likely wrong key) and move them to `SUSPENDED` for SME re-review.
6. Retire items past `valid_until` (freshness policy, X-10).

---

## 7. Data Architecture

### 7.1 Data domains and ownership

| Domain | Owner module | Main entities | Store |
|---|---|---|---|
| Exam configuration | Catalog | exams, pattern versions and stages, **subject families**, syllabus nodes, exam ↔ node map | Postgres |
| Knowledge | Ingestion / Knowledge store | source documents (with acquisition record), chunks + vectors, concept edges, PYQs, misconceptions, problem archetypes | Postgres (+ files in object storage) |
| Question bank | Review & Quality | questions, versions (with `valid_from`/`valid_until`, language), options, item templates and families, wrong-answer map, provenance, verifications (incl. blind solve) | Postgres |
| Generation ops | Generation | jobs, `llm_calls` | Postgres |
| Users & compliance | Identity & Consent | users, consents, guardian consents | Postgres (PII schema) |
| Assessment | Assessment | sessions, responses (decimal marks), events | Postgres (partitioned) |
| Learner model | Adaptive | Elo ratings, IRT item params, ability θ, mastery, misconception state, probe results, `learner_model_stage`, reported exam results | Postgres |
| Billing | Billing | exam purchases, entitlements | Postgres |
| Hot state | Assessment / API | rate limits, event buffer, session cache | Valkey (non-durable) |

### 7.2 Data classification

| Class | Examples | Controls |
|---|---|---|
| **Restricted content** | T2–T5 source files and chunks | Restricted bucket, access-logged, never served to clients, tier-purpose policy |
| **Personal data (PII)** | Name, email, DOB, guardian contact | Separate schema, least-privilege DB roles, encryption at rest, DPDP rights workflow |
| **Learning data** | Responses, events, mastery | Pseudonymous IDs in analytics/training exports; retention limits |
| **Published content** | Approved questions, solutions | Served to students with watermarking + rate limits |
| **Operational** | Logs, metrics, LLM call logs | No PII in logs; 30–90 day retention |

### 7.3 Data flow summary

```mermaid
flowchart LR
    SRC[Content sources] -->|ingest + tier| KN[(Knowledge<br/>per subject family)]
    KN -->|retrieve under tier policy| GEN[Generation]
    GEN --> QB[(Question bank<br/>per subject family)]
    SME[SME review] --> QB
    QB -->|pack selection + eligibility| ASM[Assessment]
    ASM --> RESP[(Responses & events)]
    RESP --> CAL[Calibration] --> QB
    RESP --> LM[(Learner model)]
    LM --> ASM
    QB & RESP -->|pseudonymised, tier-checked exports| TR[Training datasets]
```

### 7.4 Subject families

Content is owned by a **subject family**, not by an exam: `STEM_PCM`, `STEM_BIO`, `GOVT_QUANT`, `GOVT_REASONING`, `GOVT_GA`, `GOVT_ENGLISH`.

- Syllabus nodes, items, misconceptions and archetypes belong to a family (`syllabus_nodes.subject_family_id`).
- An Exam Pack is a **thin selection layer**. `exam_node_map` scopes the nodes in syllabus, and `question_exam_eligibility` marks which items fit the exam's pattern, style and difficulty.
- One item can serve several exams. A Govt Quant arithmetic item can serve RRB NTPC, Group D, SSC and IBPS; a PCM item can serve JEE Main and NEET (Physics, Chemistry).
- This is what makes BO-5 ("new exam in ≤ 8 weeks") realistic for the second and later exams in a family.

---

## 8. Deployment Architecture

### 8.1 Runtime topology (Kubernetes)

The platform runs on **k3s or a provider-managed Kubernetes service** (D-5); the Helm charts are the same either way. Provider-managed equivalents (managed Postgres with pgvector, the provider's S3-compatible storage) are allowed where they save engineer time, behind the same portable interfaces.

```mermaid
flowchart TB
    internet((Internet)) --> cf[Cloudflare CDN / TLS]
    cf --> tr

    subgraph cluster[Kubernetes cluster: k3s or managed]
        subgraph edge[ns: edge]
            tr[Traefik ingress]
            cm[cert-manager]
        end
        subgraph app[ns: app]
            web[web ×2+]
            api[api ×2+ HPA]
        end
        subgraph workers[ns: workers]
            wi[ingest]
            wg[generate]
            wc[calibrate]
            beat[beat]
        end
        subgraph sandbox[ns: sandbox, no egress]
            sb[sandbox-svc · gVisor]
        end
        subgraph ml[ns: ml]
            em[embedder]
        end
        subgraph data[ns: data]
            pgp[(Postgres primary<br/>CloudNativePG or managed)]
            pgr[(Postgres replica)]
            vk[(Valkey)]
            sw[(S3-compatible storage<br/>SeaweedFS or provider)]
        end
        subgraph obs[ns: observability]
            prom[Prometheus · Grafana · Loki · GlitchTip]
        end
    end

    tr --> web & api
    api --> pgp & vk
    workers --> pgp & vk & sb & em
    pgp -->|WAL + base backups| off[(Off-cluster object storage)]
    workers -->|HTTPS| ext[(LLM APIs)]
```

### 8.2 Environments

| Environment | Infrastructure | Purpose |
|---|---|---|
| Local | k3d on a developer laptop, Tilt hot-reload; heavy components optional | Development |
| Staging / beta | 1 node (~8 vCPU / 32 GB) or a small managed cluster | Integration, closed beta |
| Production | 3 nodes (k3s HA) or a managed cluster; Postgres primary + replica on separate nodes (or managed HA) | Live from S0 onward |

All environments use the **same Helm charts** with different values files. Images are built in GitHub Actions; deploys happen via Argo CD (GitOps) or `helm upgrade`. Full detail is in TDD §17.

### 8.3 Delivery by vertical slice

Production-grade from the start, built **one feature at a time**: each slice reaches production before the next starts (D-4). Each slice introduces only the components it needs and has a production-readiness checklist. Detail and exit criteria are in TDD §14 (gap G-15, ADR-0013).

| Slice | Target | Scope |
|---|---|---|
| S0 Platform baseline | Dec 2026 – Jan 2027 | Terraform, Kubernetes (k3s or managed), CI/CD, Postgres + pgvector with backups, S3-compatible storage, TLS, metrics and alerts, secrets |
| S1 Exam Pack + syllabus | Feb 2027 | Pack loader with the full X-1 schema, JEE Main pack, syllabus browsable in production |
| S2 Physics generation + review | Feb – Apr 2027 | Staff identity, source registry (tier gate), ingestion, retriever, pipeline with Verifier registry + Blind Solver, sandbox, review console, publish |
| S3 Practice + feedback | Apr – May 2027 | Auth + consent, data rights, practice, solutions, misconception feedback, question reporting, Elo (stage 1), dashboard v1 |
| S4 Content scale-up | May – Jun 2027 | Chemistry + Maths generation, item templates, pool filler, remediation |
| S5 Mock tests | Jun – Jul 2027 | Physics sectional then full PCM mock, NTA CBT skin, decimal scoring, attempt-strategy analytics; free closed beta from mid-July |
| S6 Payments | Jul – Aug 2027 | Per-exam purchase (config price), entitlement checks |
| S7 Metrics + prediction | Aug – Sep 2027 | Metrics/PostHog, prediction plugin, calibration |
| Buffer + hardening | Sep – Oct 2027 | Load test, security/DR, NTA pattern re-check |
| Launch | Oct 2027 (latest mid-Nov) | Public launch for the JEE Main January 2028 session; IRT/BKT in shadow mode as data allows |
| S8+ | 2028 onward | NEET (2029 session), JEE Advanced, Hindi, Android, government exam packs, fine-tuning |

Content and review run as a **continuous track** from S2. Owner and business work runs as a third track from December 2026 (see [`ROADMAP.md`](ROADMAP.md)).

---

## 9. Integration View

| External system | Direction | Protocol | Purpose | Failure handling |
|---|---|---|---|---|
| Claude API | Outbound | HTTPS (Anthropic SDK) | Generation agents, critic | Retries with backoff; batch jobs resume; server-side refusal fallbacks; serving plane unaffected |
| Open-weight model API | Outbound | HTTPS | Bake-off, cheaper generator, Blind Solver candidate (a different model from the generator) | Same gateway interface; can be routed off by config |
| Payment gateway | Both | HTTPS + signed webhooks | Per-exam checkout, purchase status | Idempotent webhook handling; daily reconciliation job |
| Google OAuth | Outbound | OIDC | Login | Email OTP as alternative |
| Email service | Outbound | SMTP / API | OTP, guardian consent, notifications | Queue + retry; check free-tier sending limits before launch |
| Cloudflare | Inbound | HTTPS | CDN, TLS, basic DDoS | Can be bypassed by pointing DNS at the cluster |

---

## 10. Cross-Cutting Concerns

### 10.1 Security
- **Edge:** TLS everywhere, rate limiting at Traefik and in the API.
- **Auth:** short-lived JWT + rotating refresh tokens; RBAC roles `student`, `sme:<subject>`, `content_ops`, `admin`; MFA for internal roles.
- **Untrusted code:** runs only in the gVisor sandbox namespace, with no network egress (NetworkPolicy) and strict resource limits.
- **Prompt injection:** ingested documents are treated as data inside delimited context; agents have no tools that touch the database or the network.
- **Secrets:** SOPS / Sealed Secrets; no secrets in images or git.

### 10.2 Privacy & compliance (DPDP Act 2023 and DPDP Rules 2025)
- Age capture, verifiable guardian consent before full processing for minors, purpose-bound consent records, and data-rights endpoints (access, correction, erasure).
- No behavioural advertising; analytics and training exports are pseudonymised.

### 10.3 Content compliance
- The tier-purpose policy is enforced by the retriever, training exports and the display layer.
- Ingestion refuses documents without an acquisition record (gap G-20).
- Originality guard on every generated item; takedown within 48 hours (DATA_SOURCES §5).

### 10.4 Reliability & disaster recovery

| Item | Target (MVP) | Mechanism |
|---|---|---|
| Availability | 99.5% | 2+ replicas for web/api, HA control plane in production |
| Submitted answers | Zero loss | Client keeps answers in IndexedDB until the server acknowledges; final submit sends the full answer set |
| Database RPO | ≤ 5 min | Continuous WAL archiving to off-cluster object storage (CloudNativePG or managed equivalent) |
| Database RTO | ≤ 4 h | Documented restore runbook, tested quarterly |
| AI outage | No student impact | Students are served from the pre-generated pool; generation simply pauses |

### 10.5 Performance & scalability
- Test navigation needs no per-question requests (session manifest). Events are batched through Valkey.
- Peak events (all-India mocks): papers pre-assembled, caches warmed, API scaled by HPA, analytics on the read replica.
- Generation throughput is limited by the LLM budget and review capacity, not by compute.
- Exams with much larger applicant volumes (e.g. Railways, in the crores) raise peak NFRs; they are set per pack before onboarding.

### 10.6 Observability
- **Metrics:** Prometheus + Grafana dashboards for API SLOs, queue depth, sandbox health, Blind Solver agreement rate, and total cost per published item.
- **Logs and errors:** Loki for logs, GlitchTip for errors.
- **LLM calls:** recorded in the `llm_calls` table; Langfuse comes later.

### 10.7 Cost control
- Batch generation, prompt caching and per-agent model routing.
- Daily spend caps in the LLM Gateway; generation throttled to review capacity.
- **Serving path has near-zero per-user LLM cost**; any per-user LLM feature has a per-user cap.
- Cluster size grows with revenue; unit-economics model with price as an input in TDD §17.

---

## 11. Extensibility: Onboarding a New Exam

Onboarding an exam means **filling in the extension points (§2.1)**. The generation graph topology, the LLM Gateway and the Assessment, Adaptive, Review, Identity and Billing modules do **not** change in code. Assessment and Adaptive behave differently per exam **only through plugins and config**: `PredictionPlugin` (X-8), `LearnerModel` stage thresholds, remediation policy (X-9), player skin (X-12), and the pack's scoring and `stages[]` (X-1).

| Step | Extension point | What the new exam supplies | Example: RRB NTPC |
|---|---|---|---|
| 1 | X-1 Exam Pack | `pack.yaml`: subject-family refs, `stages[]`, patterns, decimal scoring, languages, display, pricing | 2 CBT stages, +1/−⅓, English + Hindi, bilingual display |
| 2 | X-2 Question types | Plugins for genuinely new forms only | `MCQ_SINGLE` (existing) |
| 3 | X-3 Verifiers | Verifier plugins for new kinds of proof | `constraint_solver` (Reasoning), `grounding_check_dated` (GA), `figure_rule` |
| 4 | X-4 Distractor strategies | New strategies if needed | `constraint_flip`, `confusable_entity` |
| 5 | X-5 Generation profiles | Verifier + strategy + agents per subject × type | Quant → `sympy_numeric` + `code_mutation` |
| 6 | X-6 Quality rubric | Difficulty levels, target solve time | ≤ ~60 s per item, "shortcut-solvable" |
| 7 | X-7 Grounding policy | Allowed tiers per subject | GA: dated sources only |
| 8 | X-8 Prediction | Prediction plugin | `rrb_normalised_cutoff` |
| 9 | X-9 Remediation | Mode per subject | GA → `spaced_repetition` |
| 10 | X-10 Freshness | Validity window and review SLA | GA: `valid_days`, `review_sla_hours` |
| 11 | X-11 Language | Enable `translate_and_verify`, glossary, bilingual SMEs | Hindi |
| 12 | X-12 Player skin | CBT interface skin | `rrb_cbt` |
| — | Content | Ingest sources under DATA_SOURCES tiers into the subject family; onboard SMEs; seed the pool; Elo from the first response | `GOVT_QUANT`, `GOVT_REASONING`, `GOVT_GA` |

**Acceptance test:** TDD §18 contains the paper exercise "Onboard RRB NTPC". It passes only if no core module changes. If one would, the extension point is fixed instead.

---

## 12. Technology Summary

| Layer | Choice |
|---|---|
| Frontend | Next.js (TypeScript) PWA, KaTeX + mhchem, IndexedDB, player skins |
| API | Python, FastAPI, Pydantic, SQLAlchemy/Alembic (modular monolith) |
| Background jobs | Celery + Valkey, Celery Beat |
| AI orchestration | LangGraph (fixed topology, plugin-driven); Anthropic SDK and open-weight APIs via LLM Gateway |
| Verification | SymPy/NumPy, `sympy.physics.units`; **Z3 / python-constraint** for constraint puzzles; figure rules; later RDKit; all in the gVisor sandbox |
| Learner model | **Elo** (launch) → IRT (Rasch/2PL with item-family priors) → BKT, behind `LearnerModel` |
| Data | PostgreSQL + pgvector (CloudNativePG or managed), Valkey, S3-compatible object storage (SeaweedFS or provider) |
| ML serving | bge-m3 on CPU; later vLLM + LoRA adapters for fine-tuned models |
| Document parsing | Docling, MinerU |
| Platform | Terraform (cloud resources), Kubernetes (k3s / k3d, or managed), Helm, Traefik, cert-manager, Argo CD, SOPS |
| Observability | Prometheus, Grafana, Loki, OpenTelemetry, GlitchTip; product analytics (e.g. self-hosted PostHog) from S7 |
| External | Claude API, open-weight model API, payment gateway, Google OAuth, email service, Cloudflare |

---

## 13. Key Architecture Decisions

| ADR | Decision | Alternatives rejected | Rationale |
|---|---|---|---|
| ADR-0001 | Postgres-first for graph + vectors | Neo4j + Qdrant at launch | One database to run on a low budget; switch only when the TDD §3 triggers are hit |
| ADR-0002 | Exam Packs + question-type plugins | Per-exam code paths | Adding a new exam becomes configuration and content work |
| ADR-0003 | gVisor sandbox service | Firecracker now; hosted code execution | Strong isolation at low ops cost; we must be able to re-run stored verification code |
| ADR-0004 | LLM Gateway with batch-first generation and model bake-off | Direct SDK calls from agents | Central cost control, swappable models |
| ADR-0005 | Risk-based SME review | Review everything forever / no review | Keeps review effort where errors are likely |
| ADR-0006 | Linear mocks + adaptive practice | Full adaptive testing everywhere | Real exams are linear; adaptivity where it helps learning |
| ADR-0007 | Cloud-agnostic via portable building blocks (Kubernetes, S3-compatible storage, Postgres, OCI); provider-managed equivalents allowed behind portable interfaces | Provider-proprietary services in application code | Freedom to move providers; use managed services where they save engineer time |
| ADR-0008 | Modular monolith API | Microservices | Small team; split only on proven load |
| ADR-0009 | Tier-based content policy enforced in code | Convention-only policy | Copyright risk management (DATA_SOURCES) |
| [ADR-0010](adr/0010-extension-points-and-subject-families.md) | 12 extension points; content owned by subject families; fixed graph topology | Per-exam code paths; exam-owned content | Any exam onboards through config and plugins (G-01) |
| [ADR-0011](adr/0011-verifier-registry-and-blind-solver.md) | Verifier plugin registry + independent Blind Solver + two-pass critic | Numeric/non-numeric switch; single-model self-check | Code proves arithmetic, not modelling; independent solve catches errors and ambiguity (G-04, G-07) |
| [ADR-0012](adr/0012-staged-learner-model.md) | Staged learner model: Elo → IRT → BKT, switched per scope on data | 3PL/BKT at launch | Works from the first response; adopts richer models when data supports them (G-15a, D-10) |
| [ADR-0013](adr/0013-vertical-slice-delivery.md) | Vertical-slice delivery, production-grade from S0 | Horizontal layer milestones | 2 engineers; each feature reaches production before the next (G-15) |
| [ADR-0014](adr/0014-per-exam-config-pricing.md) | Per-exam purchase; price and inclusions as Exam Pack config | Freemium + Pro subscription; hard-coded prices | Cost-recovery model; ₹50 is a placeholder (G-02) |

---

## 14. Architecture Risks

| Risk | Mitigation |
|---|---|
| Single-node beta is a single point of failure | Acceptable for closed beta; production uses 3 nodes or managed HA plus off-cluster backups |
| Self-managed Postgres operational burden for 2 engineers | CloudNativePG automates failover/backups, or a managed Postgres with pgvector (D-5); restore drills each quarter |
| LLM provider dependency | Gateway abstraction plus open-weight alternatives; the serving plane works without AI |
| Review capacity limits pool growth | Risk-ordered queue, template approval, LIGHT/SAMPLED modes, generation throttling |
| Copyright exposure of T2–T5 usage | Policy enforced in code, acquisition-record gate, originality guard, takedown process, legal opinion before slice S2 ingestion |
| Extension points prove insufficient for a new exam | "Onboard RRB NTPC" paper exercise (TDD §18) run before each new exam; fix the extension point, not the core |
| Blind Solver shares the generator's blind spots | Use a different model family for the Blind Solver; track the agreement rate; SME review on disagreement |
| Learner-model stage switch degrades predictions | Shadow mode, held-out evaluation, per-scope switching, config fallback |

---

## 15. Requirements Traceability (summary)

| BRD requirement area | Components |
|---|---|
| BR-EX (multi-exam) | C4 Catalog, plugin registry (§4.2), extension points (§2.1), subject families (§7.4), onboarding (§11) |
| BR-QG (generation & quality) | C9–C11, C13–C16; Verifier registry and Blind Solver (§6.2) |
| BR-QA (quality assurance) | C7 Review & Quality, C12 anomaly detection |
| BR-TP (testing experience) | C1 PWA (player skins), C5 Assessment |
| BR-AN (diagnostics & analytics) | C6 Adaptive & Analytics (LearnerModel, prediction, probes), C12, wrong-answer map (§6.4) |
| BR-AC (accounts, billing, admin) | C3 Identity & Consent, C8 Billing (per-exam purchase), C2 Admin |
| Per-exam pricing (D-2) | C8 Billing, Exam Pack `pricing` block, ADR-0014 |
| Content freshness (X-10) | C11 Scheduler (retirement), C7 freshness review lane |
| Learner model staging (D-10) | C6, C12, `learner_model_stage`, ADR-0012 |
| NFRs | §8 Deployment, §10 Cross-cutting |
