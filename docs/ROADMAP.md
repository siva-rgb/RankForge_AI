# RankForge AI — Product Roadmap (feature by feature)

| Field | Value |
|---|---|
| Document version | 0.2 (Draft) |
| Date | 2026-11-27 |
| Status | For review |
| Audience | Engineering team (2 engineers), owner, SMEs |

> This is the **build order** for the full product. Every component in the HLD/TDD and every requirement in the BRD maps to a feature here (see §13). We build **one feature at a time**. Slices reach production in order (ADR-0013, as amended).

**Change log**
- 0.2 (2026-11-27): Restructured into three parallel tracks after the roadmap review (G-27 to G-33).
  - Full PCM mocks moved after Chemistry and Maths content exists (G-27).
  - Content and review became a continuous track starting in S2, with Chemistry and Maths starting in May (G-28).
  - The D-4 overlap rule is now explicit (G-29).
  - Added a launch buffer and an NTA pattern re-check; mid-Nov 2027 is the latest launch (G-30).
  - Launch pool target set (G-31).
  - Owner/business lead-time track starts now (G-32).
  - S0 trimmed; S2 de-scoped; post-launch operations added (G-33).
  - Terraform added (F0.3).
- 0.1 (2026-11-27): First feature-by-feature roadmap.

### How to use this document
- **Features** (`F<slice>.<n>`) are the unit of work. Each one should fit in about 1–2 weeks for one engineer, and each will become one bounded Genesis task with executable gates.
- A feature is **done** only when it meets its own *Done when* line **and** the production readiness checklist (§1).
- **Three tracks run in parallel:**
  - **Track A:** engineering slices (§4–§11).
  - **Track B:** content and review (§3).
  - **Track C:** owner and business work (§2).
- **Ordering rule (D-4, as restated in G-29):** slices reach production **in order**. With two engineers, one may start building slice *n+1* while the other hardens slice *n*, but nothing from *n+1* ships before *n* passes its exit criteria. ⚠️ *This restatement needs the owner's confirmation.*
- **Dates** are targets. They are re-planned at each slice exit.
- **IDs** refer to: `BR-*` and `NFR-*` (BRD), `C*` (HLD §5 components), `X-*` (extension points, ADR-0010), `G-*` (gap_analysis), and TDD sections.

### Timeline at a glance

| Slice (Track A) | Target | Outcome in production | Blocked by |
|---|---|---|---|
| **S0** Platform baseline | Dec 2026 – Jan 2027 | Cluster, CI/CD, DB with backups, storage, TLS, metrics and alerts | C-CLOUD, C-BRAND (domain) |
| **S1** Exam Pack + syllabus | Feb 2027 | JEE Main pack loads; syllabus browsable | C-SME-PHY |
| **S2** Physics generation + review | Feb – Apr 2027 | First SME-approved Physics items published | **C-LEGAL**, C-CONTENT |
| **S3** Practice + feedback | Apr – May 2027 | Students sign up (with consent), practise, get misconception feedback, report items | **C-PRD**, **C-DPDP**, C-LEGALPAGES |
| **S4** Content scale-up | May – Jun 2027 | Chemistry + Maths generation, item templates, pool filler, remediation | C-SME-CHEM, C-SME-MATH |
| **S5** Mock tests | Jun – Jul 2027 | Physics sectional mock, then full PCM mock in the NTA CBT interface | Track B mock partition |
| **Beta** (free) | mid-Jul – Aug 2027 | Closed beta cohort using practice + mocks | C-BETA |
| **S6** Payments | Jul – Aug 2027 | Per-exam purchase built during the free beta; paid conversion at beta end | **C-PAY** |
| **S7** Metrics + prediction | Aug – Sep 2027 | Analytics, North Star, score prediction, calibration | — |
| **L** Buffer + launch hardening | Sep – Oct 2027 | Load test 2× peak, security/DR, **NTA pattern re-check** | C-MKT |
| **Launch** | **Oct 2027** (latest **mid-Nov 2027**) | For the JEE Main January 2028 session | — |
| **P** Post-launch operations | Nov 2027 – Apr 2028 | Jan exam-peak ops, result collection, April-session sales | — |
| **R2+** Expand | 2028 onward | NEET (2029 session), JEE Advanced, Hindi, govt exams, fine-tuning | Per feature |

```mermaid
gantt
    dateFormat YYYY-MM-DD
    axisFormat %b %y
    section A Engineering
    S0 Platform baseline      :2026-12-01, 2027-01-31
    S1 Exam Pack + syllabus   :2027-02-01, 2027-02-28
    S2 Physics gen + review   :2027-02-15, 2027-04-30
    S3 Practice + feedback    :2027-04-15, 2027-05-31
    S4 Content scale-up       :2027-05-15, 2027-06-30
    S5 Mock tests             :2027-06-15, 2027-07-31
    S6 Payments               :2027-07-15, 2027-08-31
    S7 Metrics + prediction   :2027-08-15, 2027-09-30
    L Buffer + hardening      :2027-09-15, 2027-10-31
    section B Content
    Physics generation + review   :2027-03-01, 2027-12-31
    Chemistry + Maths             :2027-05-15, 2027-12-31
    section C Owner
    Legal opinion             :crit, 2026-12-01, 2027-02-15
    PRD                       :2027-01-01, 2027-03-31
    Entity + gateway KYC      :2027-04-01, 2027-06-30
    Beta recruiting           :2027-05-01, 2027-07-15
    Pre-launch marketing      :2027-08-01, 2027-10-31
    section Milestones
    Free closed beta          :2027-07-15, 2027-08-31
    Public launch             :milestone, 2027-10-15, 0d
```

---

## 1. Production readiness checklist (every feature)

A feature is not done until all of these hold:
1. Deployed to production through CI/CD from `main`, with Helm values for staging and production.
2. Tests at the right levels (TDD §13), with contract tests for any new plugin.
3. Dashboards and alerts for new components.
4. Any new data is covered by backups, and a restore has been checked.
5. Runbook entry written; rollback tested.
6. Security review of new endpoints (RBAC, rate limits, input validation).
7. No secrets in git; no copyrighted corpus in git (`data/`, `corpus/` are ignored).
8. Docs updated where the design changed (TDD/HLD/ADR).

---

## 2. Track C — Owner and business work (starts now)

These have long lead times and block engineering slices (G-32).

| ID | Task | Owner | Start | Needed by | Blocks |
|---|---|---|---|---|---|
| C-LEGAL | **Legal opinion:** T2/T3/T5 grounding and training use; T4 PYQ display; DPDP verifiable guardian consent; Anthropic terms for fine-tuning; teacher-model licences (Q-7) | Owner | **Dec 2026** | Feb 2027 | S2 ingestion of T2/T3/T5, S3 consent |
| C-BRAND | Brand and **domain** (Q-8). S0 needs a domain for DNS/TLS; a temporary domain is a fallback | Owner | **Dec 2026** | Jan 2027 | S0 (F0.4) |
| C-CLOUD | Pick the staging/production provider (Q-3); open accounts; use credits | Owner | Dec 2026 | Dec 2026 | S0 |
| C-CONTENT | Lawful sources: buy T3 books; replace the HC Verma/MathonGo PDFs (Q-6); official NTA papers 2019+ and syllabus; OpenStax/NCERT | Owner + Content Ops | Dec 2026 | Feb 2027 | S2 |
| C-SME-PHY | Physics SME: syllabus check, misconception seed, golden/bad sets, review | Owner | Dec 2026 | Feb 2027 | S1 exit, Track B |
| C-PRD | **PRD:** P1/P2 journeys, onboarding + consent flow, low-fi screens (player, results, dashboard), poor-network states (BRD §5.4) | Owner + engineer | **Jan 2027** | Mar 2027 | S3 |
| C-DPDP | Verify DPDP Rules effective dates and rule numbers; appoint a grievance officer; breach-response runbook | Owner | Jan 2027 | Mar 2027 | S3 |
| C-LEGALPAGES | Terms of service, privacy policy, refund policy, grievance contact, copyright takedown page | Owner + legal | Feb 2027 | Apr 2027 | S3 sign-ups, S6 gateway approval |
| C-SME-CHEM / C-SME-MATH | Chemistry and Maths SMEs, same onboarding | Owner | Mar 2027 | May 2027 | S4, Track B |
| C-PAY | **Register the business entity** (gateway KYC needs it); Razorpay/Cashfree onboarding + KYC; GST registration and invoicing; refund policy | Owner | **Apr 2027** | Jul 2027 | S6 |
| C-PRICE | Final price, inclusions, free tier (Q-1, Q-2); defaults exist | Owner | May 2027 | Jul 2027 | S6 |
| C-EMAIL | Email provider for OTP/consent; check daily sending limits | Engineer | Mar 2027 | Apr 2027 | S3 |
| C-BETA | Recruit 500–2,000 beta users (droppers, Class 12) | Owner | **May 2027** | mid-Jul 2027 | Beta |
| C-MKT | Pre-launch marketing: channels, content, launch plan | Owner | **Aug 2027** | Oct 2027 | Launch |

---

## 3. Track B — Content and review (continuous from S2)

Content is a **continuous process, not a slice** (G-28). Review time is the long pole.

| Phase | When | Work | Target |
|---|---|---|---|
| B1 Physics | Mar 2027 → | Generation jobs + SME review; templates from May (F4.3) | **≥ 2.8k Physics items by beta open (mid-Jul)** |
| B2 Chemistry + Maths | mid-May 2027 → | Ingestion, misconception libraries, generation (F4.1, F4.2) + review | Mock partition seeded by Jul; **≈ 8.4k PCM by end of Sep (launch pool)** |
| B3 Production pool | Oct – Dec 2027 | Pool filler (F4.4) against the 90-day no-repeat model | **≈ 13.8k PCM by Dec 2027**, before the Jan session peak |

**Capacity check (G-28)** at ~200 items/week per SME in `FULL` review:
- **Physics:** 1 SME × ~18 weeks (Mar – mid-Jul) ≈ 3.6k ceiling against a 2.8k target. That is tight.
- **Chemistry + Maths:** 2 SMEs × ~16 weeks (mid-May – Sep) ≈ 6.4k ceiling against a ~5.6k target. Also tight.
- Chemistry is mostly not code-verifiable, so it stays in `FULL` review.

⚠️ **Review modes won't save time early.** `LIGHT` review needs ≥ 300 items at **≥ 95% approval**, but the S2 exit criterion is only ≥ 70%. Expect Physics to stay in `FULL` review for months. The real levers are:
1. **Item templates** (F4.3). Variants get `SAMPLED` review.
2. A second Physics reviewer if approval is low.
3. Throttling generation to review throughput, so no LLM money is spent on items nobody can review.

**Launch pool decision (G-31):**
- Launch with **≈ 8.4k PCM**, using the 45-day no-repeat window (`W = 45` in config).
- Grow to **≈ 13.8k** (90-day window) by Dec 2027.
- ⚠️ *Owner to confirm.*

---

## 4. S0 — Platform baseline (Dec 2026 – Jan 2027)

**Goal:** the minimum production-grade infrastructure that S0's exit criteria need. Other components arrive in the first slice that uses them (G-33).
- Moved out of S0: Loki + OTel → S2 (F2.3), GlitchTip → S3 (F3.4).
- Argo CD is optional (FL.7). CD uses `helm upgrade` from CI until then.
- The window includes the holidays, so keep this list minimal.

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F0.1 | **Monorepo scaffold + CI** | Repo layout per TDD §9 (`apps/`, `services/`, `packages/`, `exam_packs/`, `subject_families/`, `evals/`, `deploy/`, `tests/`); Python 3.12 + FastAPI skeleton; Next.js skeleton; lint, type-check and tests in GitHub Actions; image build and push | TDD §8–9 | PR runs CI green; images pushed to a registry |
| F0.2 | **Local dev environment** | k3d + Tilt; the same Helm charts as production; heavy components can be switched off in values | TDD §17.2 | `tilt up` gives a working stack on a 16 GB laptop |
| F0.3 | **Infrastructure as code (Terraform)** | Terraform modules under `deploy/terraform/` with one root per environment (`staging`, `prod`). They provision VMs or managed Kubernetes, network, firewall, DNS (Cloudflare provider), object-storage buckets, and a managed Postgres if one is chosen. Provider-specific code is limited to one module per provider (D-5). Remote state goes in the **provider's object storage** (encrypted, access-restricted, with state locking), not in the in-cluster SeaweedFS. CI runs `fmt`, `validate` and `plan` on every PR; `apply` runs on `main` after a manual approval. Terraform owns cloud resources; Helm owns everything inside the cluster | ADR-0007, D-5 | Staging can be destroyed and rebuilt from code alone; PRs show the `plan` |
| F0.4 | **Cluster + edge** | k3s bootstrapped on the Terraform-provisioned VMs (or managed Kubernetes); namespaces per TDD §17.1; Traefik; cert-manager + Let's Encrypt; Cloudflare DNS/CDN (optional); staging and production | C1 hosting, NFR-06 (TLS) | HTTPS endpoint with a valid certificate in staging and production |
| F0.5 | **Postgres + backups** | PostgreSQL 16 + pgvector via CloudNativePG (or managed); WAL archiving to off-cluster object storage; Alembic migrations from CD | NFR-03, RPO ≤ 5 min, RTO ≤ 4 h | **Restore drill passes** |
| F0.6 | **Object storage** | SeaweedFS or provider S3; buckets: `assets` (public via CDN), `corpus-restricted` (access-logged), `backups` | DATA_SOURCES §5.1 | Access log works on `corpus-restricted`; backups land off-cluster |
| F0.7 | **Secrets + network baseline** | SOPS or Sealed Secrets; default-deny NetworkPolicies for `data`; encrypted volumes | NFR-06, TDD §10 | No plaintext secrets in git; DB reachable only from allowed namespaces |
| F0.8 | **Metrics + alerts** | Prometheus, Grafana, Alertmanager; alert routing to the team | NFR-03 | A test alert reaches the team |
| F0.9 | **Continuous delivery** | `helm upgrade` from CI; hello-world API + web to staging → production; rollback | ADR-0013 | Merge to `main` deploys; rollback tested |

**S0 exit:** hello-world API and web deployed through CI; backup restored in a drill; alerts firing.

---

## 5. S1 — Exam Pack + syllabus (Feb 2027)

**Goal:** the exam-agnostic foundation that every later slice reads from.

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F1.1 | **Exam Pack schema + loader** | Pydantic schema for the **full** `pack.yaml`: subjects, `stages[]`, sections, year-versioned patterns, decimal scoring, `answer_format`/tolerance, languages + display, `player_skin`, `pricing`, `generation_profiles`, `quality_rubric`, `grounding_policy`, `remediation`, `freshness`, `pyq_practice`, `subject_family_refs`. Errors name the file and field | C4; X-1, X-5, X-6, X-7, X-9, X-10, X-11, X-12 (config validated now, used later); BR-EX-01, -03, -05, -06, -08, -10, -11, -12, -13 | Invalid packs fail with clear errors (tests) |
| F1.2 | **Plugin registry + interfaces** | `QuestionTypePlugin`, `Verifier`, `DistractorStrategy`, `PredictionPlugin`, `LearnerModel`, `Selector`; registry; **unknown codes fail at load**; shared contract tests; first plugins `MCQ_SINGLE`, `NUMERICAL_VALUE` | C4; X-2, X-3, X-4, X-8 (interfaces); BR-EX-02, -07 | Unknown code fails in CI; both question types pass contract tests |
| F1.3 | **Catalog data model** | `subject_families`, `subjects`, `exams`, `exam_pattern_versions` (with `stage_code`), `syllabus_nodes`, `concept_edges`, `exam_node_map`; marks `NUMERIC(6,3)` | C4, C16; BR-EX-14 | Pack loads into the DB idempotently |
| F1.4 | **JEE Main pack + STEM_PCM syllabus** | `exam_packs/jee_main/` pack + syllabus (PCM to concept level, `is_in_syllabus`); `subject_families/stem_pcm/`; prerequisite edges | BR-QG-01 | **SMEs confirm the tree against the NTA syllabus** |
| F1.5 | **Multi-exam fixture test** | `tests/fixtures/exam_packs/rrb_ntpc_fixture` (two stages, −⅓, `[en, hi]`, bilingual) loads in CI with no core changes | TDD §18, ADR-0010 | Fixture loads in CI |
| F1.6 | **Catalog API + syllabus browser** | `GET /v1/exams`, `GET /v1/exams/{code}/syllabus`; OpenAPI → typed TS client; public syllabus page | C1, C4 | Syllabus browsable in production |

---

## 6. S2 — Physics generation + review (Feb – Apr 2027)

**Goal:** a working content factory for Physics, with enough review tooling to start Track B in March.
**Blockers:**
- **C-LEGAL** gates ingestion of T2/T3/T5 sources. Until the opinion arrives, only T1, T4-for-syllabus and T7 are ingested.
- C-CONTENT and C-SME-PHY.

⚠️ This is the most under-estimated slice (G-33). Both engineers work on it full-time. Item templates moved to S4 to reduce the load.

### 6.1 Staff access and knowledge layer

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F2.1 | **Staff identity + admin shell** | Google login for staff, JWT + refresh rotation, RBAC (`admin`, `content_ops`, `sme:<subject>`), MFA; `/admin` shell | C3 (staff), C2; NFR-06 | Only staff reach `/admin`; MFA enforced |
| F2.2 | **Source registry + content policy in code** | `source_documents` (`licence_tier`, `acquisition_record NOT NULL`, `disabled_at`); `tier_purpose_policy`; upload rejects T6 and files without acquisition proof; restricted bucket; admin *Sources* page; **takedown switch** (disable source → pull derived items) | C9, ADR-0009; DATA_SOURCES §5, §7; BR-AC-04 (sources) | Upload without proof refused (test); takedown pulls items within 48 h |
| F2.3 | **Ingestion workers + logging** | Celery + Valkey; Docling + MinerU; normalise to Markdown + LaTeX + mhchem; parse-quality check → manual-fix queue; structural chunking; **Loki + OTel Collector** arrive here | C9; HLD §10.6 | A Physics chapter ingests end to end; worker logs searchable |
| F2.4 | **Embedder + mapping + graph** | `embedder` (bge-m3, CPU) behind `Embedder`; HNSW vectors; syllabus mapping; entity/relation extraction → `concept_edges`; spot-check sample | C15, C16 | Chunks mapped, with spot-check accuracy recorded |
| F2.5 | **PYQ ingestion + archetypes + coverage study** | `pyq_items` (`display_allowed = false`); `CO_OCCURS_IN_PYQ` edges; `problem_archetypes`; tag ~300 JEE Main PYQs by verifiability | C16; BR-QG-05; G-06 | Coverage table measured, replacing the estimates |
| F2.6 | **Misconception library (Physics)** | `misconceptions` per family/topic (code, description, explanation template, mutation hints); SME import | C16; BR-QG-03 | Top Physics misconceptions seeded |
| F2.7 | **Knowledge retriever** | Seed nodes → 1–2-hop graph → vector search on mapped chunks → grounding policy + `tier_purpose_policy` → top-k PYQs | C16; X-7 | T5 never appears in prompts (test) |

### 6.2 Generation engine

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F2.8 | **LLM Gateway** | `LLMClient`; per-task routing; structured outputs; Batches; prompt caching; refusal handling; daily spend caps; `llm_calls` metering + cost dashboard | C13; NFR-09 | Spend cap stops a runaway job (test) |
| F2.9 | **Sandbox service** | `sandbox-svc` on gVisor (nsjail fallback); `POST /execute`; no network, 1 vCPU, 256 MB, 5 s, 64 KB; execution audit log | C14; NFR-06 | **Escape/abuse tests** fail safely |
| F2.10 | **Verifier registry: first plugins** | `sympy_numeric` (units check; option-by-option MCQ evaluation), `grounding_check` | X-3; BR-QG-02, BR-EX-07 | Contract tests pass |
| F2.11 | **Pipeline core (agents 1–3c)** | Fixed-topology LangGraph in Celery: Syllabus Architect (under-covered archetypes), Stem Synthesizer (cites chunks; back-solves answer constraints), Verifier + retry, **Blind Solver** (different model, stem only) | C10; ADR-0011; BR-QG-01, -02, -04, -06 | Verified drafts with blind-solve agreement |
| F2.12 | **Pipeline quality (agents 4–5 + guards)** | Distractor Engineer `code_mutation` + numerical wrong-answer map; Critic A (key-blind) + B (rubric, difficulty, solve time); originality guard + dedup + archetype tag; `translate_and_verify` (skipped for `en`); pre-calibrated Elo; `PENDING_REVIEW` with `risk_score` | C10; X-4, X-6, X-11 (hook); BR-QG-03, -05 | Items reach review with all reports |
| F2.13 | **Generation jobs + admin** | `generation_jobs` with token accounting; admin *Jobs* page; throttle to ~1.5× review throughput | C10, C2, C11 (throttle); BR-QG-07; BR-AC-04 (jobs) | Content Ops runs a batch from the console |
| F2.14 | **Offline eval harness** | Golden + known-bad sets; Critic ≥ 95% catch, Blind Solver ≥ 80% wrong-key disagreement; CI gate on prompts/verifiers/routing; nightly smoke run | TDD §11, §13 | A regressing prompt change fails CI |
| F2.15 | **Model bake-off** | 150 blueprints (Physics first); compare verifier pass, blind-solve agreement, critic pass, SME approval, cost per published item | TDD §5.4 | Routing decision recorded |

### 6.3 Review and publishing

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F2.16 | **Review console + state machine** | States `DRAFT → PENDING_REVIEW → APPROVED → PUBLISHED`, `REJECTED`, `NEEDS_EDIT`, `SUSPENDED`, `RETIRED`; side-by-side view (item, sources, verifier code + output, blind solve, distractors, wrong-answer map, critic A/B); approve/edit/reject with reason codes; edits keep the pre-edit version; subject routing; risk-ordered queue | C2, C7; BR-QA-01, BR-QG-09 | SME reviews an item in ~3 min |
| F2.17 | **Review policy engine** | `category_review_policy`; `FULL`/`LIGHT`/`SAMPLED`; forced `FULL` for disagreement, non-verifiable, multi-concept, borderline; per-category quality metrics. **Promotion is applied manually** by Content Ops from the metrics until F7.4 automates it | C7; BR-QA-03, ADR-0005 | New categories start in `FULL` (test) |
| F2.18 | **Publish + provenance + audit** | Publish to the pool; `question_provenance`; per-category **total cost per published item** dashboard | NFR-08; BR-QA-03 | Any item traces to sources and reviewer |
| F2.19 | **Training-data capture** | Provenance/licence columns; `training_export` views that refuse ❌ rows | FINETUNING §3.4, §10 | Export refuses a disallowed row (test) |

**S2 exit:** ≥ 70% SME approval on the first 500 Physics numericals; Critic catches ≥ 95% of the bad set; blind-solve agreement, cost per published item and verification coverage measured. Track B Physics review starts.

---

## 7. S3 — Practice + feedback (Apr – May 2027)

**Goal:** a real student signs up, practises Physics, learns *why* they got it wrong, and can report a bad item.
**Blockers:** C-PRD, C-DPDP, consent mechanism from C-LEGAL, C-LEGALPAGES, C-EMAIL.

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F3.1 | **Student sign-up / login** | Google OAuth + email OTP; JWT + refresh; OTP rate limits; email service | C3; BR-AC-01 | A student signs up in production |
| F3.2 | **Age + verifiable guardian consent** | Age capture; minors held until verified guardian consent (`guardian_consents.method`, `verification_ref`); purpose-bound consent records with policy versions; no behavioural tracking/ads for minors | C3; BR-AC-02, NFR-05 | Minor blocked until verified consent (E2E) |
| F3.3 | **Data rights + legal pages** | Access, correction, erasure; grievance contact; breach runbook linked; PII separated and access-logged; `attempt_events` retention set (TDD Q-5); terms, privacy, takedown pages published | C3; NFR-05; DATA_SOURCES §5.5 | Erasure request completes end to end |
| F3.4 | **Student PWA shell + error tracking** | Next.js PWA; KaTeX + mhchem, server pre-render; WebP via CDN; < 1.5 MB; WCAG 2.1 AA; target exam(s) + date; **GlitchTip** arrives here | C1; BR-TP-06, BR-EX-04, NFR-04, NFR-07 | Lighthouse budget met on a low-end Android profile |
| F3.5 | **Practice sessions + telemetry** | `POST /v1/sessions` (practice); chapter/topic practice with difficulty; session manifest; `attempt_events`; keys withheld until answered | C5; BR-TP-02, BR-AN-01, NFR-01 | Navigation < 300 ms perceived |
| F3.6 | **Solutions + misconception feedback** | Step-by-step solutions; explanation for a tagged distractor **or** a numerical answer matching the wrong-answer map | C5, C6; BR-AN-02 | Matching explanation shown |
| F3.7 | **Elo (stage 1) + adaptive selector** | `LearnerModel` Elo (student, item, concept mastery with decay, guessing floor); selector (P ≈ 0.6–0.7, randomesque exposure, archetype balance, no-repeat window); `learner_model_stage` | C6; BR-TP-03, ADR-0012, ADR-0006 | Elo matches reference values; adaptive practice live |
| F3.8 | **Question reports + suspension** | `POST /v1/questions/{id}/report`; auto-`SUSPENDED` at threshold → re-review. **Ships before any student sees items** | C7; BR-QA-02 | Suspended item leaves new sessions |
| F3.9 | **Student dashboard v1** | Mastery per topic with uncertainty, strengths/weaknesses, misconceptions, weak areas; `/v1/me/next` | C6, C1; BR-AN-04 (part) | Dashboard updates after a session |

---

## 8. S4 — Content scale-up (May – Jun 2027)

**Goal:** the tooling that lets Track B reach its targets. Chemistry and Maths start generating by mid-May (G-28).

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F4.1 | **Chemistry content setup** | Chemistry ingestion; misconception library; generation profiles (`sympy_numeric` for physical; `grounding_check` for organic/inorganic → `FULL`); golden/bad sets | X-5; C9 | First Chemistry items in review |
| F4.2 | **Maths content setup** | Same for Maths; option-by-option SymPy; per-statement logic checks | X-5; C9 | First Maths items in review |
| F4.3 | **Item templates + variants** | Promote a verified item to `item_template` (`param_schema_jsonb`); variants run verifier + Blind Solver + distractors + originality guard; SME approves once; variants `SAMPLED`, starting from the family Elo mean | C10, C7; BR-QG-10 | One template yields verified variants in the pool |
| F4.4 | **Scheduler: pool filler** | Pool-sizing model per cell (exam × subject × topic × difficulty × type × archetype); deficits → jobs/variant runs; favour under-covered archetypes; throttle to review capacity | C11; BR-QG-07; TDD §5.2 | Deficits drive jobs automatically |
| F4.5 | **Misconception remediation** | `student_misconception_state` with decay; remediation planner (X-9 `misconception_quiz`); 5–10-item micro-quizzes from the pool with **probe items**; `probe_results` | C6; BR-AN-03, BR-TP-04, BR-QG-08; X-9 | Repeated misconception queues a micro-quiz with a probe |
| F4.6 | **SME manual authoring** | Authoring form for SME-written items (diagram/figure questions); figure upload; same review flow | C2; BRD §5.3, TDD Q-1 | SME publishes a diagram item |

---

## 9. S5 — Mock tests (Jun – Jul 2027)

**Goal:** a **Physics sectional mock first**, then the **full PCM mock** once Track B has seeded the mock partition for all three subjects (G-27). The beta starts on this slice.

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F5.1 | **Decimal scoring engine** | Pack rules (+4/−1, tolerance, unattempted, fractional marks); property-based tests | C5; BR-EX-06, TDD §4.3 | Property tests pass for JEE and the RRB fixture |
| F5.2 | **Mock partition + paper assembly** | Separate mock partition; fixed-form selector to the blueprint; **sectional** (one subject) and **full** papers; pattern version per target year; stages | C5, C6; BR-EX-03, -05, ADR-0006 | Paper assembled in < 500 ms |
| F5.3 | **Test player + `nta_cbt` skin** | Skin by `player_skin`; NTA 5-state palette, section tabs, Save & Next / Mark for Review & Next / Clear Response; server-authoritative timer | C1; X-12; BR-TP-01, BR-EX-12 | Side-by-side check with the NTA CBT |
| F5.4 | **Offline buffer + resume** | IndexedDB (Dexie); batched autosave; Valkey Streams → Postgres batches; resume after a drop; full answer set at submit | C1, C5; BR-TP-05, NFR-03 | **E2E with a network drop passes** |
| F5.5 | **Submit, results, solutions** | Score and section breakdown; solutions + misconception feedback after submit | C5; BR-TP-01 | Result matches the scoring rules |
| F5.6 | **Attempt-strategy analytics** | Accuracy vs. attempt rate, time sinks, negative-marking losses, break-even skip threshold | C6; BR-AN-07 | Strategy view after each mock |
| F5.7 | **Dashboard v2** | Accuracy and speed trends | BR-AN-04 (complete) | Trends over several sessions |
| F5.8 | **Re-scoring on key change** | A changed key re-scores affected attempts and updates results | C5; BR-QA-04 | Re-score job tested |
| F5.9 | **Content protection** | Per-user/session watermarking; session-creation rate limits | TDD §10 | Scraping-rate test is throttled |
| F5.10 | **Pre-beta load + E2E** | k6 (test start, events, submit) at the beta's expected peak; Playwright flow: sign-up → consent → mock with network drop → resume → submit → solutions → strategy | TDD §13; NFR-01, NFR-02 | Beta-peak SLOs met |
| F5.11 | **Beta operations** | Invite codes/cohorts; in-app feedback; beta is **free** (no payment needed) | C-BETA | Beta cohort onboarded mid-Jul |

**S5 exit:** Physics sectional mock live, then a full PCM mock live (by end of Jul); scoring verified against the pack rules.

---

## 10. S6 — Payments (Jul – Aug 2027, during the free beta)

**Blockers:** C-PAY (entity + KYC), C-PRICE (defaults allowed), C-LEGALPAGES.

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F6.1 | **Pricing as config + offer page** | Pack `pricing` editable from admin without a release; `GET /v1/exams/{code}/offer`; ₹50 placeholder until C-PRICE | C8, C2; BR-EX-13, ADR-0014; BR-AC-04 (pricing) | Price changed without a deploy |
| F6.2 | **Checkout + webhooks + invoices** | Gateway-hosted checkout (UPI, cards, net-banking); signed, idempotent webhooks; guardian payment for minors where required; receipts/GST invoices | C8; BR-AC-03 | Test purchases succeed in production |
| F6.3 | **Entitlements + free tier** | `exam_purchases` checked at session creation; free allowance (default 1 free mock, 20 questions/day); beta users migrated to a paid/free state at beta end | C8, C5; BR-AC-03, BRD §6.7 | Unpaid user blocked after the allowance (test) |
| F6.4 | **Reconciliation + refunds** | Daily reconciliation against the gateway; refunds per policy | C8 | Report matches the gateway |

**S6 exit:** test purchases in production; entitlements enforced; beta-to-paid conversion measured at beta end.

---

## 11. S7 — Metrics + prediction (Aug – Sep 2027)

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| F7.1 | **Product analytics + experiments** | Self-hosted PostHog behind consent (no behavioural experiments on minors); event taxonomy (BRD A.7); funnel, activation, retention, **North Star**; A/B tests | BRD Appendix A; NFR-05 | Funnel and North Star dashboards live |
| F7.2 | **Score prediction** | `nta_percentile` `PredictionPlugin`; range with an "estimate" label; `POST /v1/me/exam-results` (consented) | C6; X-8; BR-EX-09, BR-AN-05 | Prediction band on the dashboard |
| F7.3 | **Calibration workers** | Nightly: Elo maintenance, wrong-key anomaly detection, item misfit, exposure rates, misconception validity with demotion | C12; BR-AN-09 | Anomaly job flags a seeded wrong-key item |
| F7.4 | **Pool health + review automation** | Coverage heatmap in admin; **automatic** promotion to `LIGHT`/`SAMPLED` and demotion on report-rate/misfit spikes | C2, C7; BR-QA-03, BR-AC-04 (pool health) | A category promotes automatically |
| F7.5 | **Admin console completion** | Users, exam packs (validate/upload), sources, pricing, jobs, pool health, learner-model stage status | C2; BR-AC-04 | All BR-AC-04 areas present |
| F7.6 | **"Ask about this solution"** *(Should)* | Constrained chat on one question's solution; Haiku-class model; **per-user daily cap** | C13; BR-AN-08, NFR-09 | Cap enforced; cost per user visible |

---

## 12. L — Buffer + launch hardening (Sep – Oct 2027)

3–4 weeks of buffer are built in (G-30). Launch target: **Oct 2027**. Latest acceptable: **mid-Nov 2027**.

| ID | Feature | Components / scope | Covers | Done when |
|---|---|---|---|---|
| FL.1 | **Production HA + scale** | 3-node HA (or managed); Postgres primary + replica; HPA; analytics read replica; pre-assembled papers, warm Valkey | NFR-02, NFR-03 | 99.5% held through the beta |
| FL.2 | **Load test at 2× peak** | k6 at 2× expected launch peak | NFR-01, NFR-02 | **SLOs met at 2× peak** |
| FL.3 | **IRT/BKT in shadow mode** | IRT (Rasch/2PL → 3PL, family priors), BKT; nightly fits; held-out log-loss/AUC; per-scope switching with fallback | C12; ADR-0012 | Shadow metrics recorded |
| FL.4 | **Security + DR review** | OWASP review / pen test; sandbox escape re-run; DR restore drill; breach runbook rehearsed | NFR-06, NFR-03 | Findings closed or accepted |
| FL.5 | **NTA pattern re-check** | When NTA publishes the next information bulletin (usually Oct–Nov), diff it against the pack; add a new `exam_pattern_version` if anything changed; re-run the mock blueprint and scoring tests | BR-EX-03; G-30 | Pack matches the latest bulletin |
| FL.6 | **Marketing site + support** | Landing pages, SEO, free-mock entry (C-MKT, C-BRAND); support channel; on-call rota for 2 engineers; runbooks complete | BRD A.3 | Landing → sign-up funnel measured |
| FL.7 | **GitOps (optional)** | Argo CD replaces `helm upgrade` from CI if it saves time | TDD §8 | — |

---

## 13. P — Post-launch operations (Nov 2027 – Apr 2028)

| ID | Item | When | Work |
|---|---|---|---|
| P.1 | Grow to the production pool | Oct – Dec 2027 | Track B3: ≈ 13.8k PCM; no-repeat window back to 90 days |
| P.2 | January exam-peak operations | Dec 2027 – Jan 2028 | Change freeze; scale up nodes; all-hands on-call during the session weeks |
| P.3 | Result collection + recalibration | Feb 2028 | Ask users for actual results (G-17); recalibrate `nta_percentile`; measure prediction accuracy |
| P.4 | April-session sales window | Feb – Apr 2028 | Second purchase window; repeat P.2 for the April session |

---

## 14. R2+ — Expansion (2028 onward)

Order is a default (Q-5) and is re-prioritised after launch. Each item is onboarded by pack + plugins, not core changes (HLD §11).

| ID | Feature | Components / scope | Covers |
|---|---|---|---|
| R2.1 | **NEET (UG) pack — target the 2029 session** | NEET runs in May, so a 2028 pack would have to launch around Feb 2028, right after the Jan JEE peak; 2029 is realistic. Needs a Biology SME. `STEM_BIO`; NCERT-only grounding; Assertion–Reason, statement, match-the-list plugins; reuse PCM via `exam_node_map` | BRD §5.2; X-1, X-2, X-7 |
| R2.2 | **PYQ practice mode** *(as soon as legal clears)* | Per-source `display_allowed`; `pyq_practice.enabled`; official NTA 2019+ first | BR-TP-07 |
| R2.3 | **Fine-tuning Stage A** | Tagger + response-diagnosis classifier (D9); vLLM multi-LoRA; `SelfHostedClient`; memorisation test; shadow → 10% → 50% → default | FINETUNING §6–8 |
| R2.4 | **Fine-tuning Stages B and C** | Verifier-code writer, distractor engineer, template author; then generator; Critic stays on the API | FINETUNING §6–7 |
| R2.5 | **JEE Advanced** | Multi-correct, paragraph, matrix-match, integer plugins; variable pattern; partial marking | X-2 |
| R2.6 | **Hindi + regional languages** | `translate_and_verify` on; glossaries; bilingual display; bilingual SME routing | BR-EX-11; X-11 |
| R2.7 | **Railways (RRB NTPC), then Banking, SSC** | `GOVT_*` families; `constraint_solver`, `figure_rule`, `grounding_check_dated`; `constraint_flip`, `confusable_entity`; entity graph; `rrb_normalised_cutoff`; `rrb_cbt`; freshness fast lane + nightly retirement; `spaced_repetition`; Hindi at launch; peak NFRs resized | TDD §18; BR-EX-05, -10; X-3, X-4, X-8, X-9, X-10, X-12 |
| R2.8 | **SMS OTP** | Once revenue covers SMS cost | BR-AC-01 |
| R2.9 | **Native Android app** | Offline mock tests | BRD §5.2 |
| R2.10 | **Parent dashboard + institute B2B** | Guardian view; batch management | BR-AC-05 |
| R2.11 | **Leaderboards + all-India mocks** | Peer ranking; national mock events | BRD §5.2 |
| R2.12 | **Study plan / daily goals** | From exam date and mastery gaps | BR-AN-06 |
| R2.13 | **Advanced generation** | `rdkit_chem`; code-rendered figures; on-demand micro-quiz generation | TDD §5.2, BRD §5.3 |
| R2.14 | **Triggered platform upgrades** | Langfuse, DSPy, Neo4j, Qdrant, Firecracker, GPU node pool, only when TDD §3 triggers fire | TDD §3 |

---

## 15. Coverage check (nothing left out)

### 15.1 Components (HLD §5)

| Component | Introduced in | Completed in |
|---|---|---|
| C1 Student PWA | F1.6 | F3.4, F5.3, F5.4 |
| C2 Admin & Review Console | F2.1 | F2.16, F4.6, F7.5 |
| C3 Identity & Consent | F2.1 (staff) | F3.1–F3.3 |
| C4 Catalog | F1.1–F1.3 | F1.6 |
| C5 Assessment | F3.5 | F5.1–F5.5, F5.8 |
| C6 Adaptive & Analytics | F3.7 | F4.5, F5.6, F7.2, FL.3 |
| C7 Review & Quality | F2.16 | F2.17, F3.8, F7.4 |
| C8 Billing & Entitlements | F6.1 | F6.2–F6.4 |
| C9 Ingestion workers | F2.2 | F2.3–F2.5, F4.1, F4.2 |
| C10 Generation workers | F2.11 | F2.12, F2.13, F4.3 |
| C11 Scheduler | F2.13 (throttle) | F4.4 |
| C12 Calibration workers | F7.3 | FL.3 |
| C13 LLM Gateway | F2.8 | F2.15, F7.6, R2.3 |
| C14 Sandbox service | F2.9 | R2.7 (new libraries) |
| C15 Embedder | F2.4 | — |
| C16 Knowledge store | F1.3 | F2.4–F2.7 |

### 15.2 Extension points (ADR-0010)

| X | Config/interface in | First real use |
|---|---|---|
| X-1 Exam Pack | F1.1 | F1.4 |
| X-2 Question-type plugin | F1.2 | F1.2; R2.1, R2.5 |
| X-3 Verifier | F1.2 | F2.10; R2.7 |
| X-4 Distractor strategy | F1.2 | F2.12; R2.7 |
| X-5 Generation profile | F1.1 | F2.11; F4.1–F4.2 |
| X-6 Quality rubric | F1.1 | F2.12 |
| X-7 Grounding policy | F1.1 | F2.7 |
| X-8 Prediction plugin | F1.2 | F7.2 |
| X-9 Remediation policy | F1.1 | F4.5 |
| X-10 Freshness policy | F1.1 | R2.7 |
| X-11 Language pipeline | F1.1, F2.12 (skipped node) | R2.6 |
| X-12 Test-player skin | F1.1 | F5.3 |

### 15.3 Business requirements (BRD §6) and NFRs (BRD §7)

| Requirement | Feature(s) |
|---|---|
| BR-EX-01, -03, -05, -08, -12 | F1.1, F5.2, F5.3, FL.5 |
| BR-EX-02, -07 | F1.2, F1.5, F2.10 |
| BR-EX-04 | F3.4 |
| BR-EX-06 | F1.3, F5.1 |
| BR-EX-09 | F7.2 |
| BR-EX-10 | F1.1 (field); R2.7 (fast lane, retirement) |
| BR-EX-11 | F2.12 (hook); R2.6 |
| BR-EX-13 | F6.1 |
| BR-EX-14 | F1.3, F1.4 |
| BR-QG-01 | F1.4, F2.11 |
| BR-QG-02 | F2.10, F2.11 |
| BR-QG-03 | F2.6, F2.12 |
| BR-QG-04 | F2.11 |
| BR-QG-05 | F2.5, F2.12 |
| BR-QG-06 | F2.11 |
| BR-QG-07 | F2.13, F4.4 |
| BR-QG-08 | F4.5 |
| BR-QG-09 | F2.16, F2.17 |
| BR-QG-10 | F4.3 |
| BR-QA-01 | F2.16 |
| BR-QA-02 | F3.8 |
| BR-QA-03 | F2.17, F2.18, F7.4 |
| BR-QA-04 | F5.8 |
| BR-TP-01 | F5.3, F5.5 |
| BR-TP-02 | F3.5 |
| BR-TP-03 | F3.7 |
| BR-TP-04 | F4.5 |
| BR-TP-05 | F5.4 |
| BR-TP-06 | F3.4 |
| BR-TP-07 | R2.2 |
| BR-AN-01 | F3.5 |
| BR-AN-02 | F3.6 |
| BR-AN-03 | F4.5 |
| BR-AN-04 | F3.9, F5.7 |
| BR-AN-05 | F7.2, P.3 |
| BR-AN-06 | R2.12 |
| BR-AN-07 | F5.6 |
| BR-AN-08 | F7.6 |
| BR-AN-09 | F7.3 |
| BR-AC-01 | F3.1; R2.8 (SMS) |
| BR-AC-02 | F3.2 |
| BR-AC-03 | F6.2, F6.3 |
| BR-AC-04 | F2.2, F2.13, F6.1, F7.4, F7.5 |
| BR-AC-05 | R2.10 |
| NFR-01 Performance | F3.5, F5.10, FL.2 |
| NFR-02 Scale | F5.10, FL.1, FL.2 |
| NFR-03 Availability | F0.5, F0.8, F5.4, FL.1, FL.4 |
| NFR-04 Mobile | F3.4 |
| NFR-05 Privacy | F3.2, F3.3, F7.1 |
| NFR-06 Security | F0.4, F0.7, F2.1, F2.9, FL.4 |
| NFR-07 Accessibility | F3.4 |
| NFR-08 Auditability | F2.18 |
| NFR-09 Serving cost | F2.8, F7.6 |

---

## 16. Decisions needing the owner

1. **D-4 restatement (G-29):** slices ship to production in order, and the next slice may be *built* while the previous one is hardened.
2. **Launch pool (G-31):** launch at ≈ 8.4k PCM with a 45-day no-repeat window, growing to ≈ 13.8k by Dec 2027.
3. **Latest launch date (G-30):** mid-Nov 2027.
4. **Free beta (G-27):** the beta runs free while payments are built (S6); paid conversion starts at beta end.
5. **NEET target session (G-33):** 2029, not 2028.
6. Items the BRD/TDD didn't list: staff identity in S2 (F2.1), SME authoring (F4.6), GST invoices and refunds (F6.2, F6.4), business entity registration (C-PAY), and the `attempt_events` retention period (F3.3).
