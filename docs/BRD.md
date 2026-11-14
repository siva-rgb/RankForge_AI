# RankForge AI — Business Requirements Document (BRD)

| Field | Value |
|---|---|
| Document version | 0.1 (Draft) |
| Date | 2026-11-14 |
| Status | For review |
| Source | `project_spec.md` |
| Companion doc | `docs/TDD.md` (Technical Design Document) |

---

## 1. Executive Summary

RankForge AI is an AI-powered exam preparation platform for Indian competitive exams. It generates **exam-grade, verified practice questions** and delivers **adaptive mock tests** that diagnose *why* a student got a question wrong, not just *that* they got it wrong.

Most question-bank apps reuse a fixed set of questions. Simple "LLM wrapper" generators fabricate facts outside the syllabus, get multi-step calculations wrong, and produce weak wrong options. RankForge avoids these problems with a pipeline of three parts:

1. **Grounded generation.** Every question is tied to official syllabus nodes and previous-year question (PYQ) patterns.
2. **Symbolic verification.** For numerical questions, the correct answer is computed by code, not guessed by the LLM.
3. **Misconception-engineered distractors.** Each wrong option is the result of a specific, named student mistake.

That last part powers the main student benefit. When a student picks a wrong option, the platform knows which mistake they made, explains it, and assigns targeted practice.

**Launch scope:** NEET (UG) and JEE (Main, then Advanced).
**Future scope:** Railways (RRB NTPC/Group D), Banking (IBPS/SBI PO & Clerk), SSC, and others. The platform is designed so a new exam can be added as configuration plus content, without rebuilding the core.

---

## 2. Business Objectives

| # | Objective | Measure of success (first 12 months after launch) |
|---|---|---|
| BO-1 | Deliver question quality that students trust as "exam-like" | ≥ 95% of published questions pass expert review; < 0.5% of attempts lead to a valid "wrong answer key" report |
| BO-2 | Improve student outcomes measurably | Students active ≥ 8 weeks show a statistically significant gain in mock-test percentile vs. their own baseline |
| BO-3 | Build a large, unique, continuously growing question pool | ≥ 100k verified questions across NEET + JEE; near-duplicate rate < 2% |
| BO-4 | Keep AI cost per active user commercially viable | Generation cost amortised across the pool; real-time AI cost per MAU within the budget set by pricing (target to be fixed in pricing workshop) |
| BO-5 | Make adding a new exam cheap | A new exam family goes live in ≤ 8 weeks, mostly content and configuration work |
| BO-6 | Grow retention | D30 retention ≥ 25%; weekly active ≥ 3 sessions/week for paying users |

---

## 3. Problem Statement

**For students:**
- Free and paid test series reuse the same questions, so serious aspirants run out of fresh practice.
- Test results show *score* and *rank*, not the *specific misconception* behind each error.
- Practice is not personalised: everyone gets the same test regardless of their weak areas.
- Working professionals have limited, fragmented time and need short, high-yield sessions.

**For the market:**
- AI question generators exist, but they produce questions that are outside the syllabus, have ambiguous or wrong answers, or have obviously wrong distractors. Teachers and toppers do not trust them.

---

## 4. Target Users & Personas

| Persona | Description | Key needs |
|---|---|---|
| **P1 – School-going aspirant** (16–18 yrs, Class 11/12) | Preparing for NEET/JEE alongside board exams; often attends coaching | Chapter-wise practice synced with school/coaching progress, full mock tests, rank prediction. *Often a minor, so parental consent applies.* |
| **P2 – Dropper / repeater** (18–20 yrs) | Full-time preparation after a failed or unsatisfactory attempt | Large volume of fresh hard questions, weakness elimination, full-length mocks under exam conditions |
| **P3 – Working professional** (22–35 yrs) | Preparing for Banking/Railways/SSC (future exams) or re-attempting while employed | Short 5–15 minute micro-quizzes on mobile, flexible schedule, progress continuity |
| **P4 – Content reviewer / Subject Matter Expert (SME)** (internal) | Faculty who validate AI-generated questions | Efficient review queue, edit tools, clear rubric |
| **P5 – Admin / Content Ops** (internal) | Manages exams, syllabus, pools, users, pricing | Exam configuration, pool health dashboards, moderation |
| **P6 – Parent** (secondary, future) | Funds the subscription, wants visibility | Progress summaries |

**Device context:** most users are on mid-range Android phones, often on patchy 4G. The product must be mobile-first, light on data, and tolerant of interrupted sessions.

---

## 5. Scope

### 5.1 In Scope — MVP (Release 1)

- Exams: **NEET (UG)** and **JEE Main**.
- Subjects: Physics, Chemistry, Biology (NEET), Mathematics (JEE).
- Question types: single-correct MCQ, Assertion–Reason (NEET), statement-based / match-the-following (NEET), numerical-value questions (JEE Main).
- Chapter/topic practice, micro-quizzes on weak topics, full-length mock tests in the official pattern.
- Detailed step-by-step solutions plus misconception-specific feedback on each wrong option.
- Student analytics: topic mastery map, accuracy, time per question, weak-area list, predicted score band.
- Internal SME review workflow and admin console.
- English language.
- Web app (mobile-responsive PWA).

### 5.2 Release 2+

- JEE Advanced (multi-correct, paragraph-based, matrix-match, integer types; variable yearly pattern).
- Hindi and other regional languages (NEET and JEE are offered in 13 languages).
- Native Android app with offline mock tests.
- Railways, Banking, SSC exam packs (Quant, Reasoning, English, GA, Data Interpretation).
- Parent dashboard, institute/coaching B2B accounts.
- Peer leaderboards and all-India mock events.
- Fine-tuned in-house models to reduce cost.

### 5.3 Out of Scope (for now)

- Live classes or video lectures.
- Descriptive / subjective answer evaluation.
- AI generation of questions that require **new diagrams or figures** (circuit diagrams, ray diagrams, organic structures drawn as images). For the MVP, diagram questions come only from licensed or SME-authored content. AI-generated diagrams are a research track.
- Doubt-solving chat tutor (candidate for Release 2).

---

## 6. Business Requirements

Priority: **M** = Must (MVP), **S** = Should (MVP if time permits), **C** = Could (later).

### 6.1 Multi-Exam Platform

| ID | Requirement | Priority |
|---|---|---|
| BR-EX-01 | The platform must support multiple exams through an **Exam Pack** definition: subjects, syllabus tree, question types, marking scheme, test patterns, duration, language list. | M |
| BR-EX-02 | Adding a new exam must not require changes to core engine code, only a new Exam Pack, content ingestion, and question-type plugins where a new type is needed. | M |
| BR-EX-03 | Exam patterns are versioned by year (e.g., NEET 2025 removed the optional Section B). Mock tests must use the pattern version the student is targeting. | M |
| BR-EX-04 | A user can prepare for more than one exam under one account. | S |

### 6.2 Question Generation & Quality

| ID | Requirement | Priority |
|---|---|---|
| BR-QG-01 | Questions must be generated strictly within the official syllabus of the target exam (e.g., NCERT boundaries for NEET Biology). | M |
| BR-QG-02 | Every numerical/quantitative question must have its correct answer independently computed by code before publishing. | M |
| BR-QG-03 | Every MCQ must have exactly one correct answer (unless the type is multi-correct), and each distractor must be linked to a named misconception. | M |
| BR-QG-04 | Every question must carry metadata: exam, subject, chapter, topic node(s), Bloom's level, difficulty, question type, source lineage. | M |
| BR-QG-05 | Generated questions must not duplicate or near-duplicate existing questions or copyrighted PYQs verbatim. | M |
| BR-QG-06 | Multi-concept questions combining two or more linked topics must be supported for higher difficulty levels. | S |
| BR-QG-07 | Bulk generation runs asynchronously in the background. Students never wait for a full mock test to be generated. | M |
| BR-QG-08 | Personalised micro-quizzes (5–10 questions) may be generated on demand, but must be served within an acceptable wait (see NFRs) or come from the pre-verified pool. | S |
| BR-QG-09 | A question can be published to students only after automated checks pass **and** it passes SME review. The review sampling rate may be lowered for a question category once quality is proven (see BR-QA-03). | M |

### 6.3 Content Quality Assurance

| ID | Requirement | Priority |
|---|---|---|
| BR-QA-01 | SMEs must have a review queue to approve, edit, or reject questions with a reason code. | M |
| BR-QA-02 | Students can report a question (wrong key, ambiguous, out of syllabus, typo). Reported questions are pulled from circulation after a threshold and re-reviewed. | M |
| BR-QA-03 | The system must track quality metrics per generation category (exam × subject × type) to decide where SME review can move from 100% to sampled review. | S |
| BR-QA-04 | When a question's answer key changes, affected attempts must be re-scored. | S |

### 6.4 Testing & Practice Experience

| ID | Requirement | Priority |
|---|---|---|
| BR-TP-01 | Full-length mock tests in the official pattern, with a timer, section navigation, mark-for-review, and the official marking scheme (including negative marking). | M |
| BR-TP-02 | Chapter-wise and topic-wise practice with difficulty selection. | M |
| BR-TP-03 | Adaptive practice: the next question's difficulty adapts to the student's estimated ability. | M |
| BR-TP-04 | Micro-quizzes targeting detected weak topics and misconceptions. | M |
| BR-TP-05 | Test sessions must survive network drops and resume without data loss. | M |
| BR-TP-06 | Mathematical, chemical, and scientific notation must render correctly on mobile. | M |
| BR-TP-07 | PYQ practice mode (where licensing permits). | S |

### 6.5 Diagnostics, Feedback & Analytics

| ID | Requirement | Priority |
|---|---|---|
| BR-AN-01 | The system records, for every attempt: option chosen, correctness, time spent, answer changes, and mark-for-review status. | M |
| BR-AN-02 | When a student selects a distractor, show a misconception-specific explanation ("You likely forgot to convert km/h to m/s") in addition to the full solution. | M |
| BR-AN-03 | Recurring misconceptions trigger automatically queued follow-up practice. | M |
| BR-AN-04 | Student dashboard: mastery per topic, strengths and weaknesses, accuracy and speed trends, recurring misconceptions. | M |
| BR-AN-05 | Predicted score / percentile band for the target exam, shown with a clear "estimate" disclaimer. | S |
| BR-AN-06 | Study plan / daily goal recommendations based on the target exam date and mastery gaps. | C |

### 6.6 Accounts, Monetisation & Admin

| ID | Requirement | Priority |
|---|---|---|
| BR-AC-01 | Sign-up/login via mobile OTP and Google. | M |
| BR-AC-02 | **Verifiable parental consent** for users under 18, as required by India's Digital Personal Data Protection Act, 2023. No behavioural tracking or targeted advertising for minors. | M |
| BR-AC-03 | Freemium model: a limited free tier, with paid plans (monthly / exam-cycle) via an Indian payment gateway (UPI, cards, net-banking). | M |
| BR-AC-04 | Admin console: manage exam packs, syllabus, content sources, users, plans, generation jobs, pool health. | M |
| BR-AC-05 | Institute / B2B accounts with batch management. | C |

---

## 7. Non-Functional Requirements (Business Level)

| ID | Area | Requirement |
|---|---|---|
| NFR-01 | Performance | Question navigation in a test < 300 ms perceived; test start < 2 s; on-demand micro-quiz ready ≤ 15 s (or served from the pool instantly) |
| NFR-02 | Scale | MVP: 50k registered / 5k concurrent test-takers; architecture must scale to 1M registered and 100k concurrent at peak (pre-exam months and all-India mock events) |
| NFR-03 | Availability | 99.5% MVP, 99.9% target; zero data loss of submitted answers |
| NFR-04 | Mobile | Usable on 3 GB RAM Android devices on 3G/4G; initial load < 1.5 MB |
| NFR-05 | Privacy & compliance | DPDP Act 2023 compliance (consent, data-principal rights, breach notification, minors); data stored in India |
| NFR-06 | Security | OWASP Top 10 controls; untrusted AI-generated code always runs in an isolated sandbox |
| NFR-07 | Accessibility | WCAG 2.1 AA for core flows |
| NFR-08 | Auditability | Every published question traceable to its sources, model versions, verification result, and reviewer |

---

## 8. Key Business Rules

1. **Exam pattern source of truth:** marking schemes and patterns come from official notifications (NTA, etc.) and are reviewed every exam cycle. Examples (to be re-verified for each cycle):
   - NEET (UG) 2025: 180 compulsory questions (Physics 45, Chemistry 45, Biology 90), +4/−1, 180 minutes.
   - JEE Main 2025: 75 questions (25 each in Physics, Chemistry, Mathematics: 20 MCQ + 5 numerical, all compulsory), +4/−1 on both types, 3 hours.
2. A question cannot be shown to students unless its status is `PUBLISHED`.
3. A student should not see the same question twice within a configurable window, except in deliberate revision mode.
4. Predicted rank or score is always labelled an estimate and is never guaranteed.
5. Minors' data is never used for advertising, and is used for model training only in anonymised and aggregated form, with consent.

---

## 9. Assumptions

- Students will accept AI-generated questions **if** quality is visibly high and errors are fixed quickly.
- The team can recruit a pool of part-time SMEs (Physics, Chemistry, Biology, Mathematics) for review.
- Commercial LLM APIs will be used for the MVP. Fine-tuned open-weight models are a cost optimisation for later, not a launch dependency.
- Licensed or permissible source content can be secured (see Risks).

---

## 10. Dependencies & Constraints

- **Content licensing:** NCERT textbooks, private reference books (e.g., HC Verma, RS Aggarwal), and coaching material are copyrighted. Ingesting and reproducing them requires a licence or legal opinion. NTA PYQs are publicly released, but reuse rights must be confirmed.
- **LLM provider terms:** using one provider's outputs to train other models (spec Phase 4) must be checked against that provider's commercial terms before the golden-dataset plan is approved.
- **OCR provider costs** (Mathpix etc.) for the ingestion phase.
- **Payment gateway and SMS OTP** provider onboarding (KYC timelines).

---

## 11. Risks & Mitigations

| Risk | Impact | Likelihood | Mitigation |
|---|---|---|---|
| Wrong answer keys reach students | Loss of trust, churn | Medium | Symbolic verification, critic agent, mandatory SME review in MVP, fast report-and-pull loop |
| Copyright claims over ingested textbooks / PYQs | Legal, takedown | Medium–High | Legal review before ingestion; prefer licensed sources; use books for grounding only and never reproduce text verbatim; dedupe against sources |
| Minors' data handling non-compliance | Regulatory penalty | Medium | Parental consent flow, data minimisation, privacy-by-design reviews |
| LLM cost overruns | Margin erosion | Medium | Async batch generation, pool reuse, prompt caching, model tiering, later fine-tuning |
| Over-engineered architecture delays launch | Time to market | High (per original spec) | Phased architecture (see TDD §3): start with Postgres + pgvector + managed sandbox; add Neo4j, Firecracker, EKS, fine-tuning when metrics justify them |
| Exam pattern changes mid-cycle | Outdated mocks | Medium | Versioned exam patterns; content ops monitors NTA notices |
| Peak traffic before exams | Outages | Medium | Load testing, autoscaling, pre-generated pools, CDN for static content |
| Diagram-heavy topics under-served | Coverage gaps (e.g., Optics, Organic) | High | SME-authored and licensed diagram questions in the MVP; research track for AI diagrams |

---

## 12. Release Roadmap (Indicative)

| Phase | Duration | Outcome |
|---|---|---|
| **0 — Foundations** | 3–4 weeks | Exam Pack model, syllabus trees for NEET + JEE Main, legal clearance on sources, infra skeleton |
| **1 — Content & Generation Engine** | 6–8 weeks | Ingestion pipeline, knowledge graph, multi-agent generation with verification, SME review tool; first 10k reviewed questions |
| **2 — Student MVP (closed beta)** | 6 weeks | Practice, mocks, misconception feedback, dashboard; 500–2,000 beta users |
| **3 — Adaptive & Launch** | 4–6 weeks | IRT calibration from beta data, BKT mastery, payments, public launch |
| **4 — Scale & Expand** | Ongoing | JEE Advanced, Hindi, Android app, first non-STEM exam pack (Banking or Railways), cost optimisation via fine-tuning |

---

## 13. Open Questions for Stakeholders

1. Pricing: target price points and free-tier limits?
2. Content: which sources will we license or use (NCERT, publishers, coaching partners)? Budget?
3. SME capacity: how many reviewers, paid per question or retained?
4. Launch market priority: NEET first or JEE first? (Recommendation: NEET. It is a single paper and its syllabus is strictly NCERT-bounded, which makes grounding simpler.)
5. Do we target coaching institutes (B2B) in year one, or only individual students (B2C)?
6. Which future exam comes first after JEE: Banking or Railways?
7. Brand / domain and go-to-market channels.

---

## 14. Glossary

| Term | Meaning |
|---|---|
| PYQ | Previous Year Question |
| NTA | National Testing Agency (conducts NEET-UG, JEE Main) |
| Distractor | A wrong option in an MCQ |
| Misconception tag | A named student error that a distractor simulates |
| IRT | Item Response Theory: a statistical model of question difficulty, discrimination, and guessing |
| BKT | Bayesian Knowledge Tracing: estimates the probability a student has mastered a skill |
| Exam Pack | Configuration bundle that defines an exam (syllabus, pattern, types, scoring) |
| SME | Subject Matter Expert (question reviewer) |
| GraphRAG | Retrieval-augmented generation that uses a knowledge graph plus vector search |
| DPDP Act | India's Digital Personal Data Protection Act, 2023 |
