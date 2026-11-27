# RankForge AI — Business Requirements Document (BRD)

| Field | Value |
|---|---|
| Document version | 0.3 (Draft) |
| Date | 2026-11-27 |
| Status | For review |
| Source | `project_spec.md`, `docs/gap_analysis.md` v1.0 |
| Companion docs | `docs/HLD.md`, `docs/TDD.md`, `docs/DATA_SOURCES.md`, `docs/FINETUNING_RESEARCH.md` |

> **JEE Main is the first exam built. RankForge is multi-exam by design: new exams are onboarded through Exam Packs and plugins (see TDD §4), with no core changes.**

**Change log**
- 0.3 (2026-11-27): Architect pass on `gap_analysis.md`.
  - New owner decisions D-2 to D-10 added to §0.
  - Multi-exam goal stated in §1, with Railways as the design reference exam (G-01, G-25).
  - Extension-point and subject-family requirements BR-EX-05 to BR-EX-14 (G-01, X-1 to X-12).
  - Per-exam purchase model replaces freemium/Pro (G-02, D-2); competitive positioning (G-03).
  - NTA CBT interface replica, attempt-strategy analytics, "ask about this solution", PRD requirement, P3 moved to Release 2+ (G-10).
  - Legal opinion moved before ingestion; PYQ mode as a feature flag (G-11).
  - Blind cross-check wording (G-04); probe-item validity (G-16); post-exam result reporting (G-17).
  - Metrics appendix; BO-2 re-measured (G-18). DPDP Rules note (G-19).
  - Tier naming fixed (G-22); calendar roadmap (G-26); open questions Q-1 to Q-6.
- 0.2 (2026-11-16): Stakeholder decisions applied (§0). JEE Main is the first market; B2C only; low budget with an open-source-first, cloud-agnostic stack; publicly available content under a licence-tier policy; 2–3 SMEs; risk-based review; targets resized to match.
- 0.1 (2026-11-14): Initial draft.

---

## 0. Stakeholder Decisions

### 0.1 Decisions of 2026-11-16

| Topic | Decision | Impact on this document |
|---|---|---|
| First market | **JEE Main first** (Physics, Chemistry, Mathematics). NEET follows. | Scope §5, roadmap §12 |
| Business model | **B2C only** for now | B2B items stay as "Could" |
| Budget | **Low development budget.** Use open-source components wherever possible; any cloud provider we can get (credits or cheapest) | §7, §10, §11; TDD §3, §8, §17 |
| Infrastructure | **PostgreSQL** as the main datastore; **containers on Kubernetes** | TDD §8, §17 |
| Content | **Publicly available material** only, under the licence-tier policy in §10.1 | §10.1, §11 |
| Review capacity | **2–3 SMEs** (one per JEE subject) | BR-QG-09, BR-QA-03, §2 targets, §11 |

### 0.2 Decisions of 2026-11-27

| ID | Topic | Decision | Impact |
|---|---|---|---|
| D-1 | Exam strategy | JEE Main is the first exam built, **not the only one**. NEET, JEE Advanced, Railways, Banking, SSC follow through the standard onboarding workflow | §1, §6.1 |
| D-2 | Pricing | Small, cost-recovery project. A student pays a low price **per exam** to attempt that exam's tests. **₹50 is a hypothetical placeholder** and may change before launch. Price is config, never code | BO-4, §6.7, BR-AC-03 |
| D-3 | Team | **2 engineers** | §11, §12 |
| D-4 | Delivery | Infrastructure is **production-grade from the start**, built **one feature at a time** (vertical slices): each feature reaches production before the next starts | §12; TDD §14 |
| D-5 | Cloud-agnostic | Portable building blocks (Kubernetes, S3-compatible object storage, PostgreSQL, OCI images) on AWS, GCP, Azure or any VM provider, including that provider's **managed equivalents**. No provider-proprietary APIs in application code | §10; TDD §8, §17 |
| D-8 | SME capacity | The owner sources SMEs through personal contacts. Not a current blocker | BR-QA-03, §11 |
| D-9 | Fine-tuning gates | Thresholds are tentative; decided at implementation time | §5.2; FINETUNING §6 |
| D-10 | Learner model | **Staged:** Elo first while data is sparse; IRT and BKT are adopted as data grows. All three are used over the product's life | BR-TP-03, BR-AN-04; TDD §5.6 |

---

## 1. Executive Summary

RankForge AI is an AI-powered, **multi-exam** preparation platform for Indian competitive exams. It produces **exam-grade, verified practice questions with clear explanations**, and delivers mock tests that diagnose *why* a student got a question wrong, not just *that* they got it wrong.

Most question-bank apps reuse a fixed set of questions. Simple "LLM wrapper" generators fabricate facts outside the syllabus, get multi-step calculations wrong, and produce weak wrong options. RankForge avoids these problems with a pipeline of three parts:

1. **Grounded generation.** Every question is tied to official syllabus nodes and previous-year question (PYQ) patterns.
2. **Computational verification with an independent cross-check.** The correct answer is computed by code where the question form allows it (numerical, arithmetic, logic puzzles), and an independent solver that never sees the answer key solves the question again. Disagreements go to expert review. Questions are **computationally verified and independently cross-checked**; the platform never claims they are "guaranteed correct".
3. **Misconception-engineered distractors.** Each wrong option is the result of a specific, named student mistake.

That last part powers the main student benefit. When a student picks a wrong option, or enters a wrong numerical value that matches a known mistake, the platform knows which mistake they likely made, explains it, and assigns targeted practice.

**Multi-exam by design.** JEE Main is the first exam built. It is not the only one: NEET (UG), JEE Advanced, Railways (RRB NTPC / Group D), Banking (IBPS/SBI PO & Clerk), SSC and others follow. Adding an exam means supplying an **Exam Pack (configuration) + content + plugins where a genuinely new question form appears**. It never means editing the core engine, the generation pipeline or the test-delivery system. Every requirement written "for JEE" is checked against a structurally different exam; **Railways is the design reference exam** for that check, because it differs from JEE on almost every axis (speed vs. depth, fractional negative marking, current affairs, Hindi, multi-stage exams, normalised results).

**Business model.** A small, low-price product priced to **recover LLM and infrastructure cost**, not to build a large business. Students pay per exam to attempt its tests (§6.7). Quality of questions and explanations is the product.

**Launch scope:** **JEE Main first** (public launch October 2027, for the January 2028 session), then NEET (UG), then JEE Advanced.
**Future scope:** Railways, Banking, SSC, and others.

---

## 2. Business Objectives

| # | Objective | Measure of success (first 12 months after launch) |
|---|---|---|
| BO-1 | Deliver question quality that students trust as "exam-like" | ≥ 95% of published questions pass expert review; < 0.5% of attempts lead to a valid "wrong answer key" report |
| BO-2 | Improve student outcomes measurably | Within each student, misconceptions that received remediation are fixed (correct on a later probe item) significantly more often than comparable misconceptions that were not yet remediated. A raw "score vs own baseline" gain is reported but not used as proof, because coaching also raises scores (see Appendix A) |
| BO-3 | Build a large, unique, continuously growing question pool | ≥ 2.8k reviewed Physics questions when the closed beta opens (Jul 2027), growing to ≈ 8.4k across PCM at public launch (Oct 2027) and ≈ 13.8k by Dec 2027 (G-31), per the TDD §5.2 pool-sizing model; ≥ 25k published by month 12; near-duplicate rate < 2%; problem-archetype coverage tracked per topic |
| BO-4 | **Recover cost at a low per-exam price** | Revenue from per-exam purchases covers LLM + infrastructure + payment fees each month. The unit-economics model (TDD §17) shows the break-even number of paying users at several price points, with price as an input (₹50 is the working placeholder). Total cost per published item (LLM + review + rework) is tracked as the headline cost metric |
| BO-5 | Make adding a new exam cheap | A new exam whose subject family already exists goes live in ≤ 8 weeks, mostly content and configuration work. A new subject family (e.g. the first government exam with GA) is planned separately |
| BO-6 | Grow retention | D30 retention ≥ 25%; ≥ 3 sessions/week for paying users during their exam cycle |

---

## 3. Problem Statement & Positioning

**For students:**
- Free and paid test series reuse the same questions, so serious aspirants run out of fresh practice.
- Test results show *score* and *rank*, not the *specific misconception* behind each error.
- Practice is not personalised: everyone gets the same test regardless of their weak areas.
- Working professionals have limited, fragmented time and need short, high-yield sessions.

**For the market:**
- AI question generators exist, but they produce questions that are outside the syllabus, have ambiguous or wrong answers, or have obviously wrong distractors. Teachers and toppers do not trust them.

### 3.1 Competitive positioning (G-03)

Price ranges below are indicative and **to verify** with a price survey before launch.

| Competitor | Exams | Indicative price (to verify) | Strength | What it lacks relative to RankForge |
|---|---|---|---|---|
| Embibe | JEE, NEET, school | Freemium; paid plans | AI "behavioural/mistake" analytics | Not per-exam low price; diagnosis not tied to verified misconception-built options |
| MathonGo (Marks app) | JEE, NEET | Low annual price | Very large PYQ bank, chapter-wise | Fixed question bank; no fresh generated items; limited misconception diagnosis |
| Physics Wallah (PW) | JEE, NEET, govt exams | Low-price test series | Brand, teachers, huge reach | Mock questions finite; analysis is score/rank-focused |
| Allen | JEE, NEET | Higher (coaching-linked) | Exam-accurate test series, rank benchmarks | Price; generic analysis |
| Testbook / Adda247 / Oliveboard | Railways, Banking, SSC | Very low annual passes | Huge banks, bilingual, current affairs | Little diagnosis of *why*; quality varies |

**Positioning statement.** *For JEE aspirants who want fresh, trustworthy practice, RankForge offers computationally verified and independently cross-checked questions, explanations that address the exact mistake behind each wrong answer, and an exam-accurate test interface, at a per-exam price low enough to buy without thinking twice.* For government exams the same statement applies, with speed analytics, bilingual content and current-affairs freshness added.

---

## 4. Target Users & Personas

| Persona | Release | Description | Key needs |
|---|---|---|---|
| **P1 – School-going aspirant** (16–18 yrs, Class 11/12) | 1 | Preparing for JEE (later NEET) alongside board exams; often attends coaching | Chapter-wise practice synced with school/coaching progress, full mock tests, score prediction. *Often a minor, so parental consent applies.* |
| **P2 – Dropper / repeater** (18–20 yrs) | 1 | Full-time preparation after a failed or unsatisfactory attempt | Large volume of fresh hard questions, weakness elimination, full-length mocks under exam conditions |
| **P3 – Working professional** (22–35 yrs) | **2+** | Preparing for Banking/Railways/SSC, which are not in Release 1 | Short 5–15 minute micro-quizzes on mobile, flexible schedule, progress continuity, Hindi |
| **P4 – Content reviewer / Subject Matter Expert (SME)** (internal) | 1 | Faculty who validate AI-generated questions and item templates | Efficient review queue, edit tools, clear rubric, template approval |
| **P5 – Admin / Content Ops** (internal) | 1 | Manages exams, syllabus, pools, users, pricing config | Exam configuration, pool health dashboards, moderation |
| **P6 – Parent** (secondary, future) | 2+ | Pays for the exam, wants visibility | Progress summaries |

**Device context:** most users are on mid-range Android phones, often on patchy 4G. The product must be mobile-first, light on data, and tolerant of interrupted sessions.

---

## 5. Scope

### 5.1 In Scope — MVP (Release 1)

- Exam: **JEE Main** (current NTA pattern), built on the multi-exam extension points (§6.1).
- Subjects: Physics, Chemistry, Mathematics (Physics first, per the slice plan in §12).
- Question types: single-correct MCQ and numerical-value questions.
- B2C only, with per-exam purchase (§6.7).
- Chapter/topic practice, micro-quizzes on weak topics, full-length mock tests in the official pattern, in an **NTA CBT-accurate interface**.
- Detailed step-by-step solutions plus misconception-specific feedback on each wrong option and on matched wrong numerical answers.
- Student analytics: topic mastery map, accuracy, time per question, attempt-strategy analysis, weak-area list, predicted score band.
- Internal SME review workflow (including item-template approval) and admin console.
- English language.
- Web app (mobile-responsive PWA).

### 5.2 Release 2+

- **NEET (UG)** (Release 2): Biology plus the NEET question types (Assertion–Reason, statement-based, match-the-list). This needs a Biology SME.
- JEE Advanced (multi-correct, paragraph-based, matrix-match, integer types; variable yearly pattern).
- Hindi and other regional languages (NEET and JEE are offered in 13 languages). **For government exams, Hindi is a launch requirement of that exam pack, not an add-on.**
- Native Android app with offline mock tests.
- Railways, Banking, SSC exam packs (Quant, Reasoning, English, GA / current affairs, Data Interpretation).
- Parent dashboard, institute/coaching B2B accounts.
- Peer leaderboards and all-India mock events.
- Fine-tuned in-house models to reduce cost (gates TBD at implementation, D-9).

### 5.3 Out of Scope (for now)

- Live classes or video lectures.
- Descriptive / subjective answer evaluation.
- AI generation of questions that require **new freehand diagrams**. For the MVP, diagram questions come from licensed or SME-authored content. **Code-rendered figures** (graphs, simple circuits, molecular structures rendered from code) are a research track that can reopen part of this scope.
- Open-ended doubt-solving chat tutor. A constrained "ask about this solution" feature is in scope as Should (BR-AN-08).

### 5.4 Required next document: PRD

The BRD goes straight from requirements to architecture. A **Product Requirements Document (PRD)** is required before slice S3 (§12). It should contain: user journeys for P1/P2 (first visit → free mock → purchase → practice loop), the onboarding and consent flow, low-fidelity screens for the test player, results and dashboard, and the empty/error states for poor networks.

---

## 6. Business Requirements

Priority: **M** = Must (MVP), **S** = Should (MVP if time permits), **C** = Could (later).

### 6.1 Multi-Exam Platform

| ID | Requirement | Priority |
|---|---|---|
| BR-EX-01 | The platform must support multiple exams through an **Exam Pack** definition: subjects, syllabus tree, question types, marking scheme, test patterns, duration, language list. | M |
| BR-EX-02 | Adding a new exam must not require changes to core engine code (Assessment, Adaptive, Review, Identity, Billing, the generation pipeline topology, the LLM Gateway). It needs only a new Exam Pack, content ingestion, and plugins where a new question form is needed. | M |
| BR-EX-03 | Exam patterns are versioned by year (e.g., NEET 2025 removed the optional Section B). Mock tests must use the pattern version the student is targeting. | M |
| BR-EX-04 | A user can prepare for more than one exam under one account. | S |
| BR-EX-05 | **Exam stages.** An Exam Pack can define multiple stages (e.g. Railways CBT-1 → CBT-2), each with its own patterns. Single-paper exams have one stage. | M |
| BR-EX-06 | **Decimal marking.** Scoring rules support fractional marks (e.g. +1/−⅓ in Railways). | M |
| BR-EX-07 | **Verification by plugin.** How a question's answer is proven (numerical computation, logic/constraint solving, source grounding, dated-fact grounding, figure rules) is chosen per subject and question type in the Exam Pack, not hard-coded. | M |
| BR-EX-08 | **Quality rubric per exam.** The critic's criteria, the definition of each difficulty level and the **target solve time** are configured per Exam Pack (depth for JEE; speed, ~60 s, for Railways). | M |
| BR-EX-09 | **Score prediction per exam.** The method that maps a score to a predicted band (NTA percentile for JEE; shift normalisation and category cutoffs for Railways) is a per-exam plugin. | M |
| BR-EX-10 | **Content freshness.** Items can carry a validity period; expired items are retired automatically. Exams with current-affairs content use a fast review lane with a configured turnaround time. | M (field and retirement); C (fast lane) |
| BR-EX-11 | **Languages.** Exam Packs declare their languages and display mode (single or bilingual side-by-side). The generation pipeline includes a translation-and-verification step, skipped while a pack is English-only. | M (hook); C (Hindi) |
| BR-EX-12 | **Test-player skin.** The test interface follows the official CBT of each exam (NTA for JEE/NEET; RRB for Railways), selected by config. | M |
| BR-EX-13 | **Pricing as config.** Price, what a purchase includes, and any free allowance are configured per Exam Pack and editable without a release. | M |
| BR-EX-14 | **Subject families.** Content (syllabus concepts, questions, misconceptions) belongs to a shared subject family (e.g. STEM_PCM, GOVT_QUANT, GOVT_REASONING, GOVT_GA). Exam Packs select from family pools and add pattern, scoring, style and difficulty tags, so one item can serve several exams. | M |

### 6.2 Question Generation & Quality

| ID | Requirement | Priority |
|---|---|---|
| BR-QG-01 | Questions must be generated strictly within the official syllabus of the target exam (e.g., NCERT boundaries for NEET Biology). | M |
| BR-QG-02 | Every question's correct answer must be **computationally verified** where its form allows (numerical, arithmetic, logic puzzles), and **independently cross-checked** by a solver that does not see the solution or key. Any disagreement sends the item to full SME review. | M |
| BR-QG-03 | Every MCQ must have exactly one correct answer (unless the type is multi-correct), and each distractor must be linked to a named misconception. For numerical questions, wrong values produced by known mistakes are recorded so a matching student answer can be diagnosed. | M |
| BR-QG-04 | Every question must carry metadata: exam eligibility, subject family, subject, chapter, topic node(s), Bloom's level, difficulty, question type, problem archetype, source lineage, and validity period where relevant. | M |
| BR-QG-05 | Generated questions must not duplicate or near-duplicate existing questions or copyrighted PYQs verbatim. | M |
| BR-QG-06 | Multi-concept questions combining two or more linked topics must be supported for higher difficulty levels. | S |
| BR-QG-07 | Bulk generation runs asynchronously in the background. Students never wait for a full mock test to be generated. | M |
| BR-QG-08 | Personalised micro-quizzes (5–10 questions) are served from the pre-verified pool. On-demand generation is a later option. | S |
| BR-QG-09 | A question can be published only after all automated checks pass **and** it clears the **risk-based review policy**. Every item in a new category gets full SME review. A category moves to light review (wording and key confirmation) and then to sampled review only after it meets the quality thresholds in BR-QA-03. Low-confidence items (critic borderline, blind cross-check disagreement, non-verifiable, multi-concept) always get full review. | M |
| BR-QG-10 | **Item templates.** A question can be generated from a parameterised template whose verifier code produces many verified variants. An SME approves the template once; variants inherit the approval, with sampled review. | S |

### 6.3 Content Quality Assurance

| ID | Requirement | Priority |
|---|---|---|
| BR-QA-01 | SMEs must have a review queue to approve, edit, or reject questions and item templates with a reason code. | M |
| BR-QA-02 | Students can report a question (wrong key, ambiguous, out of syllabus, typo). Reported questions are pulled from circulation after a threshold and re-reviewed. | M |
| BR-QA-03 | The system must track quality metrics per generation category (exam × subject × type) and order the review queue by risk. Thresholds: ≥ 300 reviewed items in the category with ≥ 95% approval without key changes to move to light review; ≥ 1,000 items and a report rate < 0.5% to move to sampled review (10–20%). Total cost per published item (LLM + review + rework) is tracked per category. | M |
| BR-QA-04 | When a question's answer key changes, affected attempts must be re-scored. | S |

### 6.4 Testing & Practice Experience

| ID | Requirement | Priority |
|---|---|---|
| BR-TP-01 | Full-length mock tests in the official pattern, in an **interface that replicates the official CBT** (for JEE Main: the NTA CBT layout and question-palette states *Not Visited, Not Answered, Answered, Marked for Review, Answered & Marked for Review*), with a timer, section navigation, mark-for-review, and the official marking scheme (including negative marking). Delivered through the test-player skin (BR-EX-12). | M |
| BR-TP-02 | Chapter-wise and topic-wise practice with difficulty selection. | M |
| BR-TP-03 | Adaptive practice: the next question's difficulty adapts to the student's estimated ability. At launch the estimate comes from Elo ratings; IRT replaces it per scope as data allows (D-10). | M |
| BR-TP-04 | Micro-quizzes targeting detected weak topics and misconceptions. | M |
| BR-TP-05 | Test sessions must survive network drops and resume without data loss. | M |
| BR-TP-06 | Mathematical, chemical, and scientific notation must render correctly on mobile. | M |
| BR-TP-07 | **PYQ practice mode**, behind a feature flag per source, switched on only after legal clearance (§10.1). Prefer **official NTA papers (2019 onward, current pattern)** over third-party compilations. | S |

### 6.5 Diagnostics, Feedback & Analytics

| ID | Requirement | Priority |
|---|---|---|
| BR-AN-01 | The system records, for every attempt: option chosen or value entered, correctness, time spent, answer changes, and mark-for-review status. | M |
| BR-AN-02 | When a student selects a distractor, or enters a numerical value that matches a known mistake, show a misconception-specific explanation ("You likely forgot to convert km/h to m/s") in addition to the full solution. | M |
| BR-AN-03 | Recurring misconceptions trigger automatically queued follow-up practice, including **probe items** that test the specific misconception. | M |
| BR-AN-04 | Student dashboard: mastery per topic (with uncertainty), strengths and weaknesses, accuracy and speed trends, recurring misconceptions. | M |
| BR-AN-05 | Predicted score / percentile band for the target exam, shown with a clear "estimate" disclaimer. Students may report their actual exam result afterwards, to calibrate future predictions. | S |
| BR-AN-06 | Study plan / daily goal recommendations based on the target exam date and mastery gaps. | C |
| BR-AN-07 | **Attempt-strategy analytics** after each mock: which questions to skip under negative marking, time sinks, accuracy vs. attempt rate, and the score impact of different attempt choices. | M |
| BR-AN-08 | **"Ask about this solution."** A constrained explanation chat tied to one question and its solution, with a per-user daily call cap so serving cost stays bounded. | S |
| BR-AN-09 | **Misconception validity.** For each misconception code, track whether students flagged with it fail the matching probe items more often than unflagged students. Codes with low validity are demoted or rewritten. | M |

### 6.6 Accounts, Monetisation & Admin

| ID | Requirement | Priority |
|---|---|---|
| BR-AC-01 | Sign-up/login via Google and email OTP at launch (no per-message cost). Mobile SMS OTP is added once revenue covers SMS costs. | M |
| BR-AC-02 | **Verifiable parental consent** for users under 18, as required by India's Digital Personal Data Protection Act, 2023 and the DPDP Rules (notified November 2025 with phased obligations; exact effective dates to be verified). The mechanism must verify that the consenting guardian is an identifiable adult; an email link alone may not be enough. The legal opinion (§10.1) confirms the mechanism. No behavioural tracking or targeted advertising for minors. Consent rules depend on age, not on exam. | M |
| BR-AC-03 | **Per-exam purchase** (§6.7) via an Indian payment gateway (UPI, cards, net-banking). A purchase unlocks attempting that exam's tests. Price and bundle contents are config (BR-EX-13). | M |
| BR-AC-04 | Admin console: manage exam packs, syllabus, content sources, users, pricing config, generation jobs, pool health. | M |
| BR-AC-05 | Institute / B2B accounts with batch management. | C |

### 6.7 Pricing Model (per-exam purchase)

The product is priced to **recover LLM, infrastructure and payment cost**, not to maximise revenue (D-2).

| Element | Working default | Notes |
|---|---|---|
| Unit of purchase | **One exam** (e.g. JEE Main) | A purchase unlocks attempting that exam's tests |
| Price | **₹50 (hypothetical placeholder)** | May change before launch. Set per Exam Pack in config |
| What a purchase includes | **All mock tests and practice of that exam for one exam cycle** | Open question Q-1: alternatives are a fixed number of mocks, or a time period |
| Free allowance | **One free mock** per exam | Lets students judge question quality before paying (Q-2) |
| Per-user AI features | Capped per day (e.g. BR-AN-08) | Keeps the serving path's per-user LLM cost near zero |

Price, bundle and free allowance are config values (BR-EX-13). The final price comes from the unit-economics model (TDD §17), which takes price as an input and shows break-even paying users at several price points, plus a short student price survey.

---

## 7. Non-Functional Requirements (Business Level)

| ID | Area | Requirement |
|---|---|---|
| NFR-01 | Performance | Question navigation in a test < 300 ms perceived; test start < 2 s; micro-quizzes served from the pool instantly |
| NFR-02 | Scale | MVP: 50k registered / 5k concurrent test-takers; architecture must scale to 1M registered and 100k concurrent at peak (pre-exam months and all-India mock events). Government exam packs may need far higher peaks (applicants in crores) and are sized when onboarded |
| NFR-03 | Availability | 99.5% MVP, 99.9% target; zero data loss of submitted answers |
| NFR-04 | Mobile | Usable on 3 GB RAM Android devices on 3G/4G; initial load < 1.5 MB |
| NFR-05 | Privacy & compliance | DPDP Act 2023 and DPDP Rules compliance (consent, data-principal rights, breach notification, minors), tracked against the Rules' phased effective dates (to verify); data stored in India |
| NFR-06 | Security | OWASP Top 10 controls; untrusted AI-generated code always runs in an isolated sandbox |
| NFR-07 | Accessibility | WCAG 2.1 AA for core flows |
| NFR-08 | Auditability | Every published question traceable to its sources, model versions, verification and cross-check results, and reviewer |
| NFR-09 | Serving cost | Per-user LLM cost on the serving path near zero: explanations and feedback are pre-generated; any live AI feature is capped per user |

---

## 8. Key Business Rules

1. **Exam pattern source of truth:** marking schemes and patterns come from official notifications (NTA, RRB, etc.) and are reviewed every exam cycle. Examples (to be re-verified for each cycle):
   - NEET (UG) 2025: 180 compulsory questions (Physics 45, Chemistry 45, Biology 90), +4/−1, 180 minutes.
   - JEE Main 2025: 75 questions (25 each in Physics, Chemistry, Mathematics: 20 MCQ + 5 numerical, all compulsory), +4/−1 on both types, 3 hours.
   - RRB NTPC CBT-1 (design reference): 100 questions, 90 minutes, +1/−⅓ (to verify).
2. A question cannot be shown to students unless its status is `PUBLISHED` and it is within its validity period.
3. A student should not see the same question twice within a configurable window, except in deliberate revision mode.
4. Predicted rank or score is always labelled an estimate and is never guaranteed.
5. Minors' data is never used for advertising, and is used for model training only in anonymised and aggregated form, with consent.
6. Price is never hard-coded; it is read from the Exam Pack's pricing config.

---

## 9. Assumptions

- Students will accept AI-generated questions **if** quality is visibly high and errors are fixed quickly. The free mock and the closed beta test this.
- The owner can recruit part-time SMEs (Physics, Chemistry, Mathematics first) through personal contacts (D-8).
- Commercial LLM APIs will be used for the MVP. Fine-tuned open-weight models are a cost optimisation for later, not a launch dependency.
- Licensed or permissible source content can be secured (see Risks).
- Two engineers can deliver the slice plan in §12 because each slice introduces only the components it needs.

---

## 10. Dependencies & Constraints

- **Budget:** low. Open-source components first; paid services only where no workable free option exists (LLM API usage, payment gateway fees, VMs or managed equivalents). See TDD §17 for the cost model.
- **Infrastructure:** cloud-agnostic as defined in D-5: portable building blocks on any provider, including managed equivalents. PostgreSQL is the main datastore.
- **Team:** 2 engineers (D-3); production-grade, slice by slice (D-4).

### 10.1 Content Sourcing Policy ("publicly available" is not the same as "free to reuse")

The full policy, with the source catalogue and the purpose-by-tier matrix, is in **[`DATA_SOURCES.md`](DATA_SOURCES.md)**. Being downloadable does not make content free to copy, so every source gets a tier when it is ingested, and the pipeline enforces the allowed purposes. A source without an acquisition record (purchase proof or public URL) is refused at ingestion.

| Tier | What | Allowed use (summary) |
|---|---|---|
| **T1: Open licence** | OpenStax (CC BY 4.0), CC BY / BY-SA content, public-domain classics | All purposes, including display with attribution. NonCommercial (NC) content is excluded |
| **T2: NCERT** | NCERT textbooks and Exemplar (free to read, © NCERT) | Syllabus boundary, grounding, fact-checking, analysis, AI training (with controls). **Never shown** |
| **T3: Reference books** | HC Verma, RD Sharma, DC Pandey, Irodov, Cengage, JD Lee, etc. (**bought copies only**) | Fact-checking, misconception mining, difficulty ladders, dedup, AI training (with controls). **Never shown** |
| **T4: Official exam material** | NTA syllabus, past papers, answer keys | Syllabus, style, analytics, evaluation, AI training. **Not shown verbatim until legal clearance** |
| **T5: Public coaching material** | Free DPPs, sample papers and notes published openly | Misconception mining, difficulty analytics, dedup, **AI training** (with controls). Never in generation prompts, **never shown** |
| **T6: Excluded** | Pirated (including downloaded book PDFs), paywalled or login-gated content; NC-licensed content; personal data | Not ingested |

Training AI commercially on copyrighted material (T2/T3/T5) is **legally unsettled in India** (ANI v. OpenAI is under appeal; the DPIIT royalty-licence proposal has not been enacted). We accept this as a calculated risk, with safeguards: an originality guard, memorisation tests, internal-only model weights and a takedown process (see `DATA_SOURCES.md` §5–6).

**Legal opinion timing (G-11):** a legal opinion is **required before content ingestion starts (slice S2, February 2027)**, not just before public launch, because its answers shape the product scope and the ingestion pipeline. Scope: (a) displaying PYQs (T4), (b) T2/T3/T5 use for grounding and AI training, (c) the DPDP verifiable-parental-consent mechanism.

- **LLM provider terms:** using one provider's outputs to train other models must be checked against that provider's commercial terms before any such dataset is built.
- **OCR:** open-source document parsers (see TDD §5.1) instead of paid OCR APIs; their model licences must allow commercial use.
- **Payment gateway** onboarding (KYC timelines); pay-per-transaction, no fixed fee.

---

## 11. Risks & Mitigations

| Risk | Impact | Likelihood | Mitigation |
|---|---|---|---|
| Wrong answer keys reach students | Loss of trust, churn | Medium | Computational verification **plus an independent blind cross-check**, key-blind critic pass, risk-based SME review, fast report-and-pull loop |
| Correct arithmetic on a wrong model (the verifier code faithfully computes a mis-modelled problem) | Wrong keys that pass automated checks | Medium | Blind solver on a different model; dimensional checks; disagreement → full review |
| Copyright claims over ingested books, coaching material or PYQs (including use for AI training) | Legal, takedown, possible future royalties | **High** | Tier policy (`DATA_SOURCES.md`) enforced in code; acquisition record required; T2–T5 never displayed; originality guard on every item; memorisation tests before deploying fine-tuned models; internal-only weights; 48-hour takedown process; **legal opinion before ingestion**; monitor the ANI appeal and DPIIT proposals |
| Review throughput (2–3 SMEs) | Slower pool growth | Medium (owner sources SMEs via contacts, D-8) | Risk-based review queue (BR-QA-03); item templates approved once (BR-QG-10); light review for computationally verified items |
| Per-exam price too low to cover cost | Losses | Medium | Unit-economics model with price as input; near-zero per-user serving cost (NFR-09); price is config and can change |
| Two-engineer capacity | Delays | **High** | Vertical slices; each slice adds only the components it needs; managed portable services allowed (D-5) |
| Minors' consent friction and DPDP Rules compliance | Sign-up drop-off; regulatory penalty | Medium | Consent mechanism confirmed by legal opinion; consent drop-off measured as a funnel step (Appendix A) |
| LLM cost overruns | Margin erosion | Medium | Async batch generation, pool reuse, prompt caching, model tiering, spend caps, later fine-tuning |
| JEE assumptions leak into core logic | Costly rework when adding exams | Medium | Extension points (BR-EX-05 to BR-EX-14); paper exercise "Onboard RRB NTPC" in the TDD must pass with no core changes |
| Exam pattern changes mid-cycle | Outdated mocks | Medium | Versioned exam patterns; content ops monitors official notices |
| Peak traffic before exams | Outages | Medium | Load testing, autoscaling, pre-generated pools, CDN for static content |
| Diagram-heavy topics under-served | Coverage gaps (e.g., Optics, Organic) | High | SME-authored and licensed diagram questions in the MVP; research track for code-rendered figures |
| Misconception tags do not reflect real student errors | Diagnosis loses value | Medium | Probe-item validity tracking (BR-AN-09) |

---

## 12. Release Roadmap

Delivered in **three parallel tracks** (G-27 to G-33). The feature-level plan is in [`ROADMAP.md`](ROADMAP.md).
- Slices reach production **in order** (D-4). The next slice may be built while the previous one is hardened (G-29, to confirm).
- Two engineers (D-3). Dates are targets.

| Slice | Target | Outcome in production |
|---|---|---|
| **S0 — Platform baseline** | Dec 2026 – Jan 2027 | Terraform-provisioned Kubernetes (k3s or managed), CI/CD, PostgreSQL + pgvector with backups, S3-compatible storage, TLS, metrics and alerts, secrets |
| **S1 — Exam Pack + syllabus** | Feb 2027 | Exam Pack loader with the full extension-point schema; JEE Main pack; syllabus browsable |
| **S2 — Physics generation + review** | Feb – Apr 2027 | **Legal opinion received before T2/T3/T5 ingestion.** Source registry and tier gate, ingestion, retriever, pipeline with verifier plugins and blind cross-check, sandbox, review console, first published Physics items |
| **S3 — Practice + feedback** | Apr – May 2027 | PRD done; sign-up with consent; data rights and legal pages; practice; solutions; misconception feedback; question reporting; Elo; dashboard v1 |
| **S4 — Content scale-up** | May – Jun 2027 | Chemistry and Maths generation; item templates; pool filler; misconception remediation |
| **S5 — Mock tests** | Jun – Jul 2027 | Physics sectional mock, then full PCM mock in the NTA CBT interface; decimal scoring; attempt-strategy analytics. **Free closed beta from mid-July** |
| **S6 — Payments** | Jul – Aug 2027 | Per-exam purchase with config price; entitlements; built during the free beta |
| **S7 — Metrics + prediction** | Aug – Sep 2027 | Metrics and experimentation; score prediction plugin; calibration |
| **Buffer + hardening** | Sep – Oct 2027 | Load tests at 2× peak; security/DR; re-check the pattern against the new NTA bulletin |
| **Public launch** | **Oct 2027** (latest mid-Nov) | For the **January 2028 JEE Main session**. IRT/BKT in shadow mode as data allows |
| **Expand** | 2028 onward | NEET (UG) for the 2029 session, JEE Advanced, Hindi, Android app, first government exam pack, fine-tuning |

**Content track (continuous from S2):**
- Physics from March: ≥ 2.8k items by beta open.
- Chemistry and Maths from mid-May: ≈ 8.4k PCM at launch.
- ≈ 13.8k by December 2027.

**Owner track (starts December 2026):**

| Task | Start |
|---|---|
| Legal opinion | Dec 2026 |
| Brand and domain | Dec 2026 |
| PRD | Jan 2027 |
| Business entity and gateway KYC | Apr 2027 |
| Beta recruiting | May 2027 |
| Pre-launch marketing | Aug 2027 |

*Timing note:* JEE Main runs two sessions a year (typically January and April). The April 2027 session is not reachable; the plan targets January 2028, with April 2028 as a second sales window.

---

## 13. Open Questions for Stakeholders

**Resolved:** first market (JEE Main); B2C only; budget (low, open-source first); content (publicly available, §10.1); team (2 engineers); delivery approach (vertical slices); cloud-agnostic definition; SME sourcing (owner's contacts); learner-model staging; pricing model (per exam, config price).

**Still open** (design proceeds with the default):

| # | Question | Default used |
|---|---|---|
| Q-1 | Final price, and what exactly one exam purchase includes (all mocks for a cycle, N mocks, or a time period)? ₹50 is a placeholder | All mocks of that exam for one exam cycle; price as config |
| Q-2 | Is there a free tier? | One free mock |
| Q-3 | Which cloud provider for production? | Any; design stays portable (D-5) |
| Q-4 | Target public launch session for JEE Main | January 2028 session |
| Q-5 | Which exam comes second: NEET or Railways? | NEET, with Railways as the design reference |
| Q-6 | Are the HC Verma and MathonGo PDFs currently in `data/` to be replaced with lawful sources? | Yes: T3 from bought copies; official NTA papers instead of third-party compilations |
| Q-7 | Budget for the legal consultation covering T2/T3/T5 use, PYQ display and DPDP consent | Required before S2 |
| Q-8 | Brand / domain and go-to-market channels | Open |

---

## 14. Glossary

| Term | Meaning |
|---|---|
| PYQ | Previous Year Question |
| NTA | National Testing Agency (conducts NEET-UG, JEE Main) |
| CBT | Computer-Based Test; the official exam interface |
| Distractor | A wrong option in an MCQ |
| Misconception tag | A named student error that a distractor simulates |
| Probe item | A follow-up question that specifically tests one misconception, used to check whether a diagnosis was right |
| Wrong-answer map | Per numerical question: which wrong values correspond to which misconception |
| Item template | A parameterised question whose verifier code generates many verified variants; approved once by an SME |
| Blind solver | An independent agent that solves a generated question without seeing its solution or answer key |
| Extension point | A config key or plugin interface that varies per exam (TDD §4) |
| Subject family | A shared content pool used by several exams (e.g. STEM_PCM, GOVT_QUANT) |
| Exam Pack | Configuration bundle that defines an exam (syllabus selection, stages, patterns, types, scoring, rubric, pricing) |
| Elo rating | The chess rating system applied to learning: students and questions each have a rating, and both shift a little after every answer. Works from the first response, so it is used at launch |
| IRT | Item Response Theory: a statistical model that gives each question a difficulty and discrimination and each student an ability on the same scale. Needs many responses per question, so it is adopted as data grows |
| BKT | Bayesian Knowledge Tracing: estimates, for each student and concept, the probability the student has mastered it, updated after every answer |
| SME | Subject Matter Expert (question reviewer) |
| GraphRAG | Retrieval-augmented generation that uses a knowledge graph plus vector search |
| Vertical slice | A feature built end to end and released to production before the next one starts |
| DPDP Act | India's Digital Personal Data Protection Act, 2023 (with the DPDP Rules) |

---

## Appendix A. Metrics Framework (G-18)

### A.1 North Star metric
**Weekly misconceptions diagnosed and then fixed:** the number of (student, misconception) pairs per week where the student was diagnosed with a misconception and later answered a probe item for it correctly. It captures the core promise (diagnose *why*, then fix it) and grows only when quality, diagnosis and remediation all work.

### A.2 Activation
A new user is **activated** when they complete their first full mock test **and** open the solutions for at least one wrong answer.

### A.3 Purchase funnel (per exam)

| Step | Event | Notes |
|---|---|---|
| 1 | Visit | Landing page view |
| 2 | Sign-up | Account created |
| 2a | Consent complete (minors) | Measured separately: the main friction point for JEE |
| 3 | Free mock started | |
| 4 | Free mock completed + solutions viewed | = activation |
| 5 | Purchase | Per-exam purchase |

### A.4 Retention and engagement
- Weekly cohorts by sign-up week and by purchase week: D1, D7, D30 retention.
- Sessions per week for paying users during their exam cycle (BO-6).
- Mocks completed per purchase; practice questions per active day.

### A.5 Quality and outcome metrics
- BO-1 quality: SME approval rate, post-publish valid report rate, blind cross-check agreement rate.
- BO-2 outcome: within-student comparison of remediated vs. not-yet-remediated misconceptions (probe success rate).
- BR-AN-09 misconception validity: probe failure rate for flagged vs. unflagged students, per misconception code.
- Prediction accuracy: predicted band vs. self-reported actual results (BR-AN-05).

### A.6 Cost metrics
- Total cost per published item (LLM + review + rework).
- Serving-path LLM cost per paying user (target near zero).
- Monthly revenue vs. LLM + infra + payment cost (BO-4).

### A.7 Event taxonomy
Learning events reuse the assessment telemetry (`attempt_events`: `view`, `answer`, `change`, `clear`, `mark_review`, `focus_lost`, plus `submit`). Product events add: `landing_view`, `signup`, `consent_requested`, `consent_granted`, `mock_started`, `mock_completed`, `solution_viewed`, `misconception_feedback_viewed`, `probe_answered`, `purchase_started`, `purchase_completed`, `question_reported`, `result_reported`.

### A.8 Experimentation
Product analytics and A/B tests run on a self-hostable tool (e.g. PostHog), **only for users whose consent covers it**. No behavioural experiments on minors beyond the educational adaptivity disclosed in consent.
