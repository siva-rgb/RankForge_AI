# Product specification — RankForge_AI

> Status: draft. A coding agent must not implement product code until this specification is approved through Genesis.

Scope of this specification: **Release 1, the JEE Main public launch** (Track A slices S0–S7 plus launch hardening, Oct 2027, latest mid-Nov 2027). It distils `docs/BRD.md` v0.3 (the *what* and *why*), `docs/HLD.md` v0.2, `docs/TDD.md` v0.3 (the *how*) and `docs/ROADMAP.md` v0.2 (the build order). Where this file and those documents disagree, raise it; do not silently pick one. Every requirement below cites its source IDs.

JEE Main is the first exam built. RankForge is multi-exam by design: new exams are onboarded through Exam Packs and plugins (TDD §4), with no core changes.

## Problem

Serious JEE Main aspirants run out of fresh, trustworthy practice. Test series reuse questions, results show a score and rank but not the specific mistake behind each error, and practice is not personalised. Existing AI question generators produce out-of-syllabus questions, wrong answer keys and obviously wrong options, so students and teachers do not trust them.

Desired outcome: a low-cost platform where students practise and take mock tests on **questions that are computationally verified and independently cross-checked**, and where every wrong answer is linked to a named mistake, explained, and followed up with targeted practice. The platform recovers its LLM and infrastructure costs at a low per-exam price, and is built so that further exams (NEET, JEE Advanced, Railways, Banking, SSC) can be added through configuration and plugins.

## Users

- **P1, school-going aspirant** (16–18, Class 11/12; usually a minor, so verifiable parental consent applies). Primary user.
- **P2, dropper / repeater** (18–20). Primary user; wants high volume of fresh, hard questions and full mocks.
- **P4, Subject Matter Expert** (internal): one each for Physics, Chemistry, Maths; reviews and edits questions and item templates.
- **P5, Content Ops / Admin** (internal): manages Exam Packs, sources, generation jobs, pricing config and pool health.
- **Parent / guardian** (affected party): gives verifiable consent for minors and usually pays.
- Not users in Release 1: P3 working professionals (their exams come later), P6 parent dashboard, institutes (B2B).

Device context: mostly mid-range Android phones on patchy 4G.

## Functional requirements

**Multi-exam core**
- FR-1: The platform loads exams from a versioned, declarative Exam Pack (`exam_packs/<exam>/pack.yaml`) that defines subjects, stages, year-versioned patterns, decimal scoring, question types, languages and display mode, generation profiles, quality rubric, grounding policy, remediation, freshness, prediction plugin, player skin and pricing. Invalid packs fail to load with an error naming the file and field. (BR-EX-01, -03, -05, -06, -08, -10, -11, -12, -13; X-1)
- FR-2: Exam-specific behaviour lives only in Exam Pack config and registered plugins (question type, verifier, distractor strategy, prediction, learner model). Content belongs to subject families (Release 1: `STEM_PCM`). Unknown plugin codes fail at pack load. (BR-EX-02, -07, -09, -14; X-2–X-12)
- FR-3: The JEE Main Exam Pack (current NTA pattern: Physics, Chemistry, Maths; `MCQ_SINGLE` and `NUMERICAL_VALUE`; +4/−1) and its `STEM_PCM` syllabus tree are loaded and browsable. Pattern facts are re-verified against the NTA information bulletin before launch. (BR-EX-01, -03)

**Content ingestion**
- FR-4: Content Ops can register a source document only with a licence tier (T1–T5, T7) and an acquisition record; T6 content and documents without an acquisition record are refused. The tier-purpose policy (DATA_SOURCES §3) is enforced by the retriever, training exports and display layer. T2/T3/T5 sources are ingested only after the legal opinion is received. (BR-QG-01; DATA_SOURCES §5, §7)
- FR-5: Ingested documents are parsed (Docling; MinerU fallback), chunked by structure, mapped to syllabus nodes, embedded, and linked by concept edges for hybrid graph + vector retrieval. (BR-QG-01, -06)
- FR-6: A copyright takedown request disables the source, pulls derived published items via provenance, and excludes the source from training. (DATA_SOURCES §5.5)

**Question generation and quality**
- FR-7: Background generation runs a fixed agent pipeline for every exam: Syllabus Architect → Stem Synthesizer → Verifier plugin → Blind Solver → Distractor Engineer → Critic (key-blind pass, then key-aware pass) → originality guard + dedup + archetype tag → translation step (skipped for English-only packs) → initial Elo rating → `PENDING_REVIEW`. Students never wait for generation. (BR-QG-07, -08; TDD §5.2)
- FR-8: Where the question form allows, the answer key comes from executed verifier code in an isolated sandbox, and an independent solver that never sees the solution or key re-solves the stem; any disagreement routes the item to full review. Published items are described as "computationally verified and independently cross-checked", never "guaranteed correct". (BR-QG-02)
- FR-9: Every MCQ has exactly one correct option, and each distractor is tied to a named misconception; for numerical items, wrong values produced by known mistakes are stored in a wrong-answer map. (BR-QG-03)
- FR-10: Every question carries exam eligibility, subject family, subject, chapter, topic nodes, Bloom level, difficulty, question type, problem archetype, source lineage and validity period. (BR-QG-04, NFR-08)
- FR-11: Generated items that are near-duplicates of existing items, or that copy T2–T5 text or same-number setups, are rejected and regenerated. (BR-QG-05)
- FR-12: Questions can be generated from parameterised item templates; an SME approves a template once, and its variants inherit the approval with sampled review. (BR-QG-10, S)
- FR-13: Generation is throttled to review capacity and to daily LLM spend caps; every LLM call is metered. (BR-QG-09; TDD §5.4)

**Review and publishing**
- FR-14: SMEs work a risk-ordered, subject-routed review queue showing the rendered item, sources, verifier code and output, blind-solve result, distractor rationale and critic report; they approve, edit (creating a new version) or reject with a reason code. (BR-QA-01)
- FR-15: Review mode per category (`FULL` → `LIGHT` → `SAMPLED`) follows the BR-QA-03 thresholds, with automatic demotion when report rate or misfit spikes. Low-confidence items always get full review. (BR-QG-09, BR-QA-03)
- FR-16: Only `PUBLISHED` items reach students. Students can report a question; reported items are pulled from circulation after a threshold and re-reviewed. Items past their validity period are retired automatically. (BR-QA-02, BR-EX-10)
- FR-17: When an answer key changes, affected attempts are re-scored. (BR-QA-04, S)

**Student experience**
- FR-18: Students sign up with Google or email OTP and give a date of birth; users under 18 can process only onboarding data until a guardian gives verifiable, purpose-bound consent. Students can request access, correction and erasure of their data. (BR-AC-01, -02; NFR-05)
- FR-19: Chapter-wise and topic-wise practice with difficulty selection, and adaptive practice whose next-item difficulty follows the student's Elo rating at launch. (BR-TP-02, -03)
- FR-20: After each answer or session the student sees the full step-by-step solution and, when their chosen option or numerical value matches a known mistake, a misconception-specific explanation. (BR-AN-02)
- FR-21: Recurring misconceptions automatically queue follow-up practice from the pool, including probe items that test that misconception; micro-quizzes target weak topics. (BR-AN-03, BR-TP-04, BR-QG-08)
- FR-22: Mock tests in the official pattern run in an interface that replicates the NTA CBT (layout and palette states: Not Visited, Not Answered, Answered, Marked for Review, Answered & Marked for Review), with a server-authoritative timer, section navigation and official marking including negative marking. A Physics sectional mock ships first, then the full 75-question PCM mock. (BR-TP-01, BR-EX-12)
- FR-23: Test sessions keep answers on the device and survive network drops; on reconnect or submit no answer is lost. Answer keys are never sent to the client before submission. (BR-TP-05, NFR-03)
- FR-24: Maths and chemistry notation (LaTeX, mhchem) renders correctly on mobile. (BR-TP-06)
- FR-25: Every attempt records option chosen or value entered, correctness, time spent, answer changes and mark-for-review status. (BR-AN-01)
- FR-26: After each mock, students see attempt-strategy analytics: questions to skip under negative marking, time sinks, accuracy vs. attempt rate and the score impact of different attempt choices. (BR-AN-07)
- FR-27: The student dashboard shows mastery per topic with uncertainty, strengths and weaknesses, accuracy and speed trends, and recurring misconceptions. (BR-AN-04)
- FR-28: A predicted score / percentile band for JEE Main is shown as a range labelled "estimate"; students may report their actual result afterwards. (BR-AN-05, S)
- FR-29: For each misconception code, the system tracks whether flagged students fail matching probe items more often than unflagged students, so low-validity codes can be demoted. (BR-AN-09)

**Purchase and administration**
- FR-30: A student buys an exam through an Indian payment gateway (UPI, cards, net-banking); the purchase unlocks attempting that exam's tests. Price, inclusions and free allowance come from Exam Pack config and change without a release (working defaults: ₹50 placeholder, all mocks of the exam for one cycle, one free mock). GST invoices and refunds are supported; webhooks are signature-verified and reconciled daily. (BR-AC-03, BR-EX-13)
- FR-31: The admin console manages Exam Packs, syllabus, content sources, users, pricing config, generation jobs and pool health. (BR-AC-04)

**Learner model and metrics**
- FR-32: The learner model sits behind one interface. Elo serves from the first response; IRT and BKT run in shadow mode and take over per scope only when a configured data threshold is met and they beat the current model on held-out prediction. (BR-TP-03; D-10; ADR-0012)
- FR-33: Product metrics are captured behind consent: the North Star (weekly misconceptions diagnosed and then fixed), activation, the purchase funnel, cohort retention, and an event taxonomy mapped to attempt events. (BRD Appendix A, BO-2)

## Non-functional requirements

- NFR-1: Performance: question navigation in a test < 300 ms perceived; test start p95 < 2 s; API p95 < 300 ms; micro-quizzes served from the pool instantly. (BRD NFR-01; TDD §11)
- NFR-2: Scale: supports 50k registered and 5k concurrent test-takers at launch, proven by a load test at 2× expected peak; the architecture scales out to 1M registered / 100k concurrent without redesign. (BRD NFR-02)
- NFR-3: Availability: 99.5% at launch; zero loss of submitted answers; database RPO ≤ 5 min and RTO ≤ 4 h with a tested restore. (BRD NFR-03; HLD §10.4)
- NFR-4: Mobile: usable on 3 GB RAM Android devices on 3G/4G; initial load < 1.5 MB. (BRD NFR-04)
- NFR-5: Privacy: DPDP Act 2023 and DPDP Rules compliance (verifiable guardian consent, purpose-bound consent records, data-principal rights, breach notification, grievance officer); no behavioural advertising to minors; data stored in India; PII in a separate schema; analytics and training exports pseudonymised. (BRD NFR-05, BR-AC-02)
- NFR-6: Security: OWASP Top 10 controls; AI-generated code runs only in an isolated sandbox (gVisor) with no network egress, 5 s wall-clock, 256 MB memory and allow-listed imports; MFA for internal roles; secrets never in images or git. (BRD NFR-06; TDD §5.3, §10)
- NFR-7: Accessibility: WCAG 2.1 AA for sign-up, practice, mock test and results flows. (BRD NFR-07)
- NFR-8: Auditability: every published question is traceable to its sources, prompt and model versions, verification and cross-check results, and reviewer. (BRD NFR-08)
- NFR-9: Serving cost: per-user LLM cost on the serving path is near zero; explanations and feedback are pre-generated; any live AI feature has a per-user cap in config. (BRD NFR-09)
- NFR-10: Portability: all components run as containers on Kubernetes (k3s or a provider's managed Kubernetes) with PostgreSQL and S3-compatible storage; provider services are used only behind portable interfaces. (D-5; ADR-0007)
- NFR-11: Content compliance: no T2–T5 text, figures or questions are ever displayed; PYQs stay hidden until legal clearance switches on the PYQ feature flag. (DATA_SOURCES §3, §5.4; BR-TP-07)

## Constraints

- Team of **2 engineers**; delivery as vertical slices, production-grade from S0; slices reach production in order (D-3, D-4, ADR-0013).
- **Low budget, cost recovery**: open-source components first; paid dependencies limited to LLM APIs, payment gateway fees, VMs/cloud and domain (BRD §10).
- **Cloud-agnostic** per D-5; PostgreSQL + pgvector is the main datastore.
- **Content** only under the T1–T7 licence-tier policy (`docs/DATA_SOURCES.md`); T3 books only from purchased copies; official NTA papers preferred.
- **Legal**: a legal opinion on T2/T3/T5 use, PYQ display and DPDP consent is required before slice S2 ingestion; consent mechanism follows it.
- **Users are mostly minors**: guardian consent before full processing.
- **Calendar**: public launch Oct 2027 (latest mid-Nov 2027) for the JEE Main January 2028 session; free closed beta mid-Jul to Aug 2027.
- **SME review** is supplied through the owner's contacts (D-8); generation is throttled to review capacity.
- **LLM provider terms**: Claude outputs are not used to train other models without written approval (FINETUNING §1).
- **Build order** follows `docs/ROADMAP.md`; each feature becomes one bounded Genesis task with executable gates.

## Non-goals

- Exams other than JEE Main in Release 1 (NEET targets the 2029 session; JEE Advanced, Railways, Banking, SSC later). Their extension points are designed and tested on paper only (TDD §18).
- Languages other than English (the translation step exists but is skipped).
- Native Android app, parent dashboard, B2B/institute accounts, peer leaderboards, all-India mock events.
- Live classes, video lectures, descriptive answer evaluation, open-ended doubt-solving tutor.
- AI-generated diagrams or figures; diagram questions come only from SME-authored or licensed content.
- On-demand question generation while a student waits; micro-quizzes come from the pool.
- Fine-tuned or self-hosted generation models (research track after launch).
- Neo4j, Qdrant, Firecracker or Langfuse, until their TDD §3 triggers are hit.
- Study plans / daily goals (BR-AN-06) and "ask about this solution" chat (BR-AN-08) unless time permits; both are Could/Should.

## Acceptance criteria

- AC-1: The JEE Main pack and the RRB NTPC fixture pack both load in CI; paper assembly and scoring run for both with no change to core modules (Assessment, Adaptive, Review, Identity, Billing, generation-graph topology, LLM Gateway). (FR-1, FR-2; TDD §18)
- AC-2: A source without a licence tier and acquisition record, or tagged T6, is refused at registration; a T5 chunk never appears in a generation prompt, and no T2–T5 text is returned by any student-facing endpoint (automated tests). (FR-4, NFR-11)
- AC-3: On the first 500 Physics numericals, SME approval is ≥ 70%; the Critic catches ≥ 95% of the known-bad set; the Blind Solver disagrees with ≥ 80% of deliberately wrong keys; cost per published item is measured. (FR-7, FR-8; S2 exit)
- AC-4: Sandbox escape and abuse tests (network access, fork bomb, file-system writes, infinite loop, memory blow-up) all fail safely. (NFR-6)
- AC-5: A minor can sign up, but no data beyond onboarding is processed until guardian consent is recorded; access and erasure requests complete end to end. (FR-18, NFR-5)
- AC-6: A student who selects a misconception-tagged distractor, or enters a value in the item's wrong-answer map, sees that misconception's explanation and gets a follow-up item queued. (FR-20, FR-21)
- AC-7: An end-to-end test runs sign-up → consent → full 75-question JEE Main mock in the NTA CBT interface → network drop mid-test → resume → submit, with zero lost answers and a score that matches the pack's marking rules (property-based scoring tests pass). (FR-22, FR-23, NFR-3)
- AC-8: No answer key is present in any payload sent to the client before submission (automated test). (FR-23)
- AC-9: A test purchase in production unlocks the exam's tests; changing the price in the Exam Pack changes the checkout price without a code release; a replayed or unsigned webhook is rejected. (FR-30)
- AC-10: Load test at 2× expected peak (test start, event ingestion, submit) meets NFR-1 latencies with submit success ≥ 99.95%. (NFR-1, NFR-2)
- AC-11: A database backup is restored in a timed drill within the RTO, with data loss within the RPO. (NFR-3)
- AC-12: At public launch the published pool holds ≈ 8.4k reviewed PCM items, meeting the TDD §5.2 pool-sizing targets for a 45-day no-repeat window. (BO-3, FR-16)
- AC-13: Every published question returns full provenance (sources, prompt and model versions, verification and cross-check results, reviewer) from the admin API. (FR-10, NFR-8)
- AC-14: A reported question crosses the report threshold and is removed from all new sessions within one scoring cycle; an expired item never appears in a new session. (FR-16)
- AC-15: The initial page load of the student PWA is < 1.5 MB on a throttled 3G profile, and core flows pass an automated WCAG 2.1 AA check. (NFR-4, NFR-7)
- AC-16: The serving path makes no unbounded LLM calls: per-user LLM cost in production (from `llm_calls`) stays within the configured cap. (NFR-9)
- AC-17: The JEE Main pack's pattern has been re-checked against the NTA information bulletin for the January 2028 session, and any change is applied before launch. (FR-3)

## Risks

- **Wrong answer keys reach students** → verifier code + Blind Solver + two-pass Critic + risk-based SME review + fast report-and-pull loop (FR-8, FR-14–FR-16).
- **Review is the long pole** (Physics ~3.6k and Chemistry + Maths ~6.4k review ceilings vs. 2.8k / 5.6k targets; `LIGHT` mode needs ≥ 95% approval) → item templates, throttling, a second Physics reviewer if approval is low (ROADMAP §3).
- **Legal**: copyright over T2/T3/T5 use and PYQ display, and DPDP consent; legal opinion is on the S2 critical path → book it in Dec 2026; tier policy enforced in code; takedown process.
- **Cost recovery needs volume**: at the ₹50 placeholder, production breaks even at ≈ 1,100 purchases/month (≈ 340 on the beta-size cluster) → keep the cluster at beta size until volume is proven; price is config (TDD §17.4).
- **Schedule**: 2 engineers, no slack before the bulletin; a slip moves the launch session → 3–4 week buffer, mid-Nov latest launch, re-plan at each slice exit.
- **Full-mock feedback comes late**: full PCM mocks only from the end of S5 (end Jul 2027), so beta feedback on them is compressed into August.
- **Misconception diagnosis may not be valid** → probe-item validity tracking (FR-29).
- **Extension points proven only on paper** → RRB NTPC fixture pack in CI (AC-1).
- **LLM provider dependency** → LLM Gateway abstraction; the serving plane works without AI.
- **Data hygiene**: copyrighted PDFs currently in `data/` (git-ignored) → replace with lawful sources (C-CONTENT).

## Open questions

- Q-1: Final price, and what one exam purchase includes (all mocks for a cycle, N mocks, or a time period)? Default: all mocks of that exam for one cycle; ₹50 placeholder.
- Q-2: Free tier? Default: one free mock.
- Q-3: Which cloud provider for staging and production? Blocks S0.
- Q-4: Target public launch session? Default: JEE Main January 2028.
- Q-5: Second exam: NEET or Railways? Default: NEET (2029 session), with Railways as the design reference.
- Q-6: Replace the HC Verma and MathonGo PDFs in `data/` with lawful sources? Default: yes.
- Q-7: Budget for the legal consultation (T2/T3/T5, PYQ display, DPDP consent)? Required before S2.
- Q-8: Brand, domain and go-to-market channels? The domain blocks S0.
- Q-9: Confirm the D-4 restatement: slices ship to production in order, but the next slice may be built while the previous one is hardened (G-29).
- Q-10: Confirm the launch pool: ≈ 8.4k PCM with a 45-day no-repeat window, growing to ≈ 13.8k by Dec 2027 (G-31).
- Q-11: Confirm the free closed beta (mid-Jul to Aug 2027), with paid conversion at beta end.
- Q-12: Retention period for `attempt_events` under DPDP data minimisation.
