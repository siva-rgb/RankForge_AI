# RankForge AI — Data Sources & Usage Policy

| Field | Value |
|---|---|
| Document version | 0.2 |
| Date | 2026-11-27 |
| Related | `BRD.md` §10.1, `TDD.md` §5.1 (ingestion & licence gate), `FINETUNING_RESEARCH.md` §3, `gap_analysis.md` |
| Owner | Content Ops (with legal review **before content ingestion starts**, slice S2) |

> **JEE Main is the first exam built. RankForge is multi-exam by design: new exams are onboarded through Exam Packs and plugins (see TDD §4), with no core changes.** The tiers and purposes below apply to every exam; §4.1 adds sourcing for future government exams.

**Change log**
- 0.2 (2026-11-27):
  - Acquisition record required for every source; ingestion refuses a source without one. Downloaded book PDFs are T6. Official NTA 2019+ papers preferred; AIEEE (pre-2013) papers limited to P5/P6 (G-20).
  - GA / current-affairs sourcing with temporal validity for future government exams (§4.1; X-10, R-2).
  - Legal opinion moved before ingestion (G-11).
  - Multi-exam header (G-25).
- 0.1 (2026-11-16): Initial policy.

This document lists every type of material RankForge AI will use, which **tier** it belongs to, and the **purposes** each tier may serve. The ingestion pipeline stores the tier on every document and chunk, and enforces the allowed purposes automatically (TDD §5.1).

---

## 1. Purposes (what data can be used for)

| Code | Purpose | Description |
|---|---|---|
| **P1** | Syllabus definition | Building the syllabus tree and the in/out-of-syllabus boundary |
| **P2** | Generation grounding (RAG) | Text retrieved into the generator's prompt as reference context |
| **P3** | Fact-checking & verification | Used by the critic and grounding check to confirm facts, formulas and answer keys |
| **P4** | Style calibration | Few-shot examples of exam tone and format given to the generator |
| **P5** | Misconception & problem-type mining | Extracting common mistakes, trap patterns and problem archetypes for the misconception library |
| **P6** | Analytics & difficulty priors | Topic weightage, difficulty ladders, initial IRT parameters |
| **P7** | Originality / dedup reference | Generated questions are compared against it to block near-copies |
| **P8** | Evaluation | Held-out sets for testing models and pipeline quality |
| **P9** | AI training | Fine-tuning data (SFT / DPO / RL) and classifier training |
| **P10** | Shown to students | Text or questions displayed in the product |

---

## 2. Source Tiers at a Glance

| Tier | Name | Examples | Shown to students? |
|---|---|---|---|
| **T1** | Openly licensed | OpenStax, CC BY / CC BY-SA content, public-domain books | Yes, with attribution |
| **T2** | NCERT textbooks | NCERT Class 11–12 Physics, Chemistry, Maths, Biology | No (chapter references only) |
| **T3** | Reference books (private publishers) | HC Verma, RD Sharma, DC Pandey, Irodov, Cengage, JD Lee, etc. | No |
| **T4** | Official exam material | NTA syllabus, JEE/NEET past papers, official answer keys | No (until legal clearance) |
| **T5** | Publicly available coaching material | Free DPPs, sample papers, test papers and notes published by coaching institutes | No |
| **T6** | Excluded | Pirated content (including book PDFs downloaded from the internet), paywalled/login-gated content, NC-licensed content, personal data | Not ingested |
| **T7** | Our own data | SME-authored items, approved AI-generated items, student telemetry | Yes (items); telemetry never shown individually |

---

## 3. Purpose Matrix

✅ allowed · ⚠️ allowed with the extra controls in §5 · ❌ not allowed

| Tier | P1 Syllabus | P2 Grounding | P3 Fact-check | P4 Style | P5 Misconceptions | P6 Analytics | P7 Dedup | P8 Eval | P9 AI training | P10 Shown |
|---|---|---|---|---|---|---|---|---|---|---|
| **T1** Open licence | ⚠️ supporting | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ attribution |
| **T2** NCERT | ✅ (NEET boundary) | ⚠️ | ✅ | ❌ | ✅ | ✅ | ✅ | ❌ | ⚠️ | ❌ |
| **T3** Reference books | ❌ | ⚠️ | ✅ | ❌ | ✅ | ✅ | ✅ | ❌ | ⚠️ | ❌ |
| **T4** Official exam | ✅ (authoritative) | ❌ | ✅ (keys) | ✅ | ✅ | ✅ | ✅ | ✅ | ⚠️ | ❌ until cleared |
| **T5** Coaching material | ❌ | ❌ | ⚠️ cross-check only | ❌ | ✅ | ✅ | ✅ | ❌ | ⚠️ | ❌ |
| **T6** Excluded | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| **T7** Own data | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

**Why T5 is kept out of generation prompts (P2/P4):** whatever is in the prompt is what the model is most likely to copy. Coaching material is useful for learning patterns (P5, P6, P9), but never for drafting a specific question.

---

## 4. Source Catalogue

### T1 — Openly Licensed

| Source | Licence (verify per item) | Subjects | Main purposes |
|---|---|---|---|
| OpenStax: *University Physics* Vols 1–3, *College Physics*, *Chemistry 2e*, *Calculus* Vols 1–3, *Precalculus*, *Biology 2e* | CC BY 4.0 | P, C, M, B | P2, P3, P5, P9; P10 adapted with attribution |
| Wikipedia (science and maths articles) | CC BY-SA 4.0 | All | P3 fact-checking, P2 supporting context |
| Physics / Chemistry / Mathematics Stack Exchange | CC BY-SA (version depends on post date) | P, C, M | P5 (common confusions), P9 |
| NPTEL course material | CC BY-SA (verify per course) | P, C, M | P2, P3 |
| LibreTexts | **Mixed. Use only pages marked CC BY / CC BY-SA**; skip NC pages | P, C, M, B | P2, P3 |
| Public-domain classics: S.L. Loney (*Plane Trigonometry*, *Coordinate Geometry*); Hall & Knight (*Higher Algebra*), pending verification | Public domain in India (author's death + 60 years). Use **original-edition text only**: modern reprints add copyrighted material | M | P2, P5, P9; P10 |

> CC **ShareAlike** (BY-SA) content: if we display adapted text, that adaptation must carry the same licence. Prefer using BY-SA sources for grounding and fact-checking rather than display.

### T2 — NCERT Textbooks

| Source | Status | Purposes |
|---|---|---|
| NCERT Class 11 & 12: Physics, Chemistry, Mathematics, Biology (ncert.nic.in) | Free to read; © NCERT | P1 (the syllabus boundary for NEET Biology), P2 internal grounding, P3 fact-checking, P5, P6, P7, P9 ⚠️ |
| NCERT Exemplar problems | Same | P5, P6, P7, P9 ⚠️ |

Students may see **references** such as "See NCERT Class 11 Physics, Ch. 5", never NCERT text, figures or exercises.

### T3 — Reference Books (Private Publishers)

| Subject | Books (indicative list) |
|---|---|
| Physics | H.C. Verma *Concepts of Physics*; D.C. Pandey (Arihant) series; I.E. Irodov *Problems in General Physics*; B.M. Sharma (Cengage); Resnick–Halliday–Krane |
| Chemistry | J.D. Lee *Concise Inorganic Chemistry* (Indian adaptation); O.P. Tandon; N. Awasthi / P. Bahadur (Physical); M.S. Chouhan / Himanshu Pandey (Organic); Morrison & Boyd |
| Mathematics | R.D. Sharma; Cengage (G. Tewani); Arihant (Amit M. Agarwal); M.L. Khanna; S.K. Goyal |
| Biology (NEET, later) | Trueman's Biology; MTG *Objective NCERT at your Fingertips* |

**Purposes:**
- **P3:** cross-check derivations and answers.
- **P5:** mine the classic traps and problem archetypes for the misconception library. This is the most valuable use.
- **P6:** build difficulty ladders per topic (e.g. HC Verma exercises ≈ JEE Main level; Irodov ≈ JEE Advanced+).
- **P7:** dedup reference, so our questions are never copies of famous book problems.
- **P2 ⚠️:** internal grounding for concept explanations.
- **P9 ⚠️:** training data (see §5.3).

### T4 — Official Exam Material

| Source | Where | Purposes |
|---|---|---|
| NTA JEE Main syllabus (current year) | NTA official sites | **P1: the authoritative syllabus** |
| JEE Main past papers (all shifts) + final answer keys | NTA official releases | P3, P4 style few-shots, P5, P6 weightage + IRT priors, P7, P8 evaluation, P9 ⚠️ |
| JEE Advanced past papers + answer keys | Organising IIT's official site | P4/P6/P8 for JEE Advanced (later) |
| NEET (UG) syllabus, past papers, answer keys | NTA / NMC official releases | Same purposes, for the NEET release |
| Official information bulletins | NTA | Exam pattern, marking scheme (Exam Pack config) |

PYQs are **not shown verbatim** to students (`display_allowed = false`) until legal clearance. After clearance, a "PYQ practice" mode can be switched on per source with a feature flag and no code changes (BRD BR-TP-07).

**Which papers to use:**
- **Prefer official NTA papers from 2019 onward** (current pattern), taken from NTA's own releases, over third-party compilations. A third-party compilation (e.g. a coaching site's PDF of past papers) is T5, not T4, because its formatting, solutions and branding belong to the compiler; check that site's terms before ingesting it.
- **AIEEE papers (before 2013)** are not JEE Main papers and follow an obsolete pattern, even when a compilation labels them "JEE Main". Use them only for **P5** (misconception and archetype mining) and **P6** (difficulty analytics), never for P4 style few-shots or P8 evaluation of the current pattern.

### T5 — Publicly Available Coaching Material

| Material type | Examples | Purposes |
|---|---|---|
| Free DPPs (daily practice problems) and chapter sheets | PDFs published openly by coaching institutes | P5 trap patterns, P6 difficulty and topic coverage, P7, P9 ⚠️ |
| Free sample papers and open mock tests | Public test papers with solutions | P6 difficulty calibration, P7, P9 ⚠️ |
| Free revision notes / formula sheets | Public notes | P5, P9 ⚠️ (concept/solution style) |
| Public solution explanations (text or transcripts of public videos) | Freely accessible explanations | P5 (how students go wrong), P9 ⚠️ (solution style) |

Allowed only if publicly accessible **without login, payment or circumventing any restriction**. See T6.

### T6 — Excluded (never ingested)

| What | Why |
|---|---|
| Pirated copies (book PDFs on piracy sites, torrents, Telegram dumps, or any reference-book PDF downloaded from the internet) | Unlawful acquisition. For T3, digitise copies we have bought |
| Paid or login-gated content (paid test series, enrolled-student portals, leaked papers) | Breaches terms or access controls |
| Content whose site terms or `robots.txt` forbid automated collection | Breaches terms |
| **NonCommercial-licensed content (CC BY-NC / BY-NC-SA)**, e.g. MIT OpenCourseWare, Khan Academy | Licence forbids commercial use, and we are a paid product |
| Anything containing personal data (student answer sheets, names, ranks lists) | DPDP Act 2023 |

### T7 — Our Own Data

| Source | Purposes |
|---|---|
| SME-authored questions and solutions | All (P1–P10) |
| AI-generated items that passed verification and SME review | All |
| SME edits (draft vs. corrected) | P9 preference pairs (the best DPO signal) |
| Misconception library (curated by SMEs) | P5, P9, P10 (misconception explanations) |
| Student telemetry: answers, chosen options, time | P6 (Elo/IRT/BKT), P9 (anonymised, aggregated, with consent) |
| Item templates and their SME approvals | P9 (template families are a strong, licence-clean training source), P10 (variants) |
| Students' self-reported exam results | P6 (score-prediction calibration), with consent |

### 4.1 Future government exams: General Awareness & current affairs

Railways, Banking and SSC papers include General Awareness (GA) and current affairs. These need sourcing rules that JEE does not.

| Source | Tier (licence to verify per source) | Purposes | Notes |
|---|---|---|---|
| Press Information Bureau (PIB) releases, government ministry and scheme pages, official gazettes, budget documents | T1 **only if** the licence or government reuse policy allows commercial reuse; otherwise T4-like (facts usable, text not shown) | P2, P3 (dated facts), P5, P6 | Verify the reuse terms for each portal before ingestion |
| Official exam notices and results (RRB, IBPS, SSC) | T4 | P1, P3, P6 | Pattern and syllabus source of truth |
| News websites and newspapers | **T3/T5** (copyrighted) | P3 cross-check only, P6 | Never in generation prompts; never shown |
| Coaching current-affairs PDFs and monthly digests | T5 | P5, P6, P7 | Never in prompts; never shown |
| Encyclopaedic sources (e.g. Wikipedia) | T1 (CC BY-SA) | P3 | ShareAlike rules apply for display |

**Temporal validity (X-10, R-2):**
- Every fact-based item records `valid_from` and, where the fact can change, `valid_until` (e.g. "the current RBI governor"). Expired items are retired automatically.
- Every GA source chunk records its **publication date**. The dated grounding verifier (`grounding_check_dated`) accepts only sources published within the pack's freshness window.
- Current-affairs items use the pack's fast review lane (`freshness.review_sla_hours`).

---

## 5. Controls for ⚠️ Uses

### 5.1 Acquisition & storage
- Every source gets a `source_documents` row with: tier, origin URL or purchase record, date acquired, and a licence note.
- **`acquisition_record` is mandatory** (`NOT NULL`): a purchase proof (invoice or receipt reference) for bought books, or the public URL and retrieval date for downloaded material. **Ingestion refuses any file without a `source_documents` record and acquisition proof.** A reference-book PDF without a purchase record is treated as T6 and rejected.
- Raw source files never live in the code repository. Local working folders (`data/`, `corpus/`) are git-ignored, so copyrighted material is never pushed or distributed by accident.
- T2, T3 and T5 files are kept in a **restricted storage bucket** (`corpus-restricted`), separate from anything served to users. Access is logged.
- T3 books are digitised from **copies we own**.

### 5.2 Originality guard (applies to every generated item)
- Before an item reaches SME review, it is compared against all T2–T5 text and questions:
  - **Embedding similarity** against the T2–T5 question corpus: flag above a threshold to be tuned in slice S2 (start at cosine ≥ 0.90).
  - **Long-overlap check:** reject if the item shares a long verbatim run with any source (start at ≥ 12 consecutive tokens, excluding formulas and standard phrases).
  - **Same-numbers check:** reject if the same setup appears with identical numerical values.
- Flagged items are regenerated, not edited by hand to hide the similarity.
- Prompts never ask a model to "reproduce", "recall" or "use the question from" a named book.

### 5.3 AI training (P9) rules for T2 / T3 / T4 / T5
- **Prefer pattern-learning tasks** over verbatim generation:
  - ✅ Training on: topic tagging, difficulty estimation, misconception classification, solution-step style, verifier-code writing.
  - ⚠️ Generator SFT whose *target output* is a T3/T5 question: allowed only with output-side filtering (the §5.2 guard runs on model outputs during evaluation, and the model fails the gate if it regurgitates).
- **Memorisation test:** before deploying any fine-tuned model, prompt it with the opening of 500 sampled T3/T5 problems and measure how often it completes them verbatim. Deploy only if the rate is near zero.
- **Model weights** trained on T2/T3/T4/T5 are **internal only**. Never publish or share them openly.
- Training datasets record the tier mix per run, so a source can be excluded and the model retrained if needed.

### 5.4 Display rules
- P10 is allowed only for T1 (with attribution) and T7.
- Answers to student questions such as "is this from HC Verma?" never include book text.

### 5.5 Takedown process
- Public contact for copyright complaints (on the website).
- On a valid complaint:
  1. Disable the source in the index within 48 h.
  2. Pull any published item derived from it, using `question_provenance`.
  3. Exclude it from the next training run.
- Log every action.

---

## 6. Legal Status & Risk (as of November 2026)

Using copyrighted books and coaching material for **commercial AI training** is **legally unsettled in India**:

- **ANI v. OpenAI (Delhi High Court):** in July 2026 the court refused an interim injunction. Its prima facie view was that using news content to train LLMs falls within fair dealing under Section 52(1)(a) of the Copyright Act. This is **an interim view, not a final ruling**. An appeal is pending before a Division Bench, with a hearing reported for December 2026.
- **DPIIT working paper (Dec 2025):** proposes a mandatory blanket-licence model, under which AI developers could use lawfully accessed works by paying statutory royalties. This is not law yet. It would need an amendment to the Copyright Act.

**What this means for us:**
- Using T2/T3/T5 internally for analysis and training is a **calculated legal risk**. It depends on how fair dealing is finally interpreted, and on any future royalty regime.
- **Displaying** or **reproducing** that material is clearly riskier, which is why P10 is blocked for those tiers.
- Lawful acquisition (§5.1) matters under both the current law and the proposed licence model.

**Actions:**
1. Get a legal opinion **before content ingestion starts (slice S2, February 2027)**, not just before public launch, because the answers shape the product scope and the ingestion pipeline. Scope: T2, T3 and T5 grounding and training use; T4 display (PYQ mode); reuse terms of government portals for future GA content; and the DPDP verifiable-parental-consent mechanism.
2. Re-review this policy when the ANI appeal is decided or DPIIT/the government publishes draft amendments.
3. Budget for possible statutory royalties if the licence model is enacted.

> This section summarises public commentary for planning purposes. It is not legal advice.

---

## 7. Implementation Notes

- `source_documents.licence_tier` enum: `T1_OPEN`, `T2_NCERT`, `T3_REFERENCE`, `T4_OFFICIAL_EXAM`, `T5_COACHING_PUBLIC`, `T7_OWN` (T6 is rejected at upload and never stored).
- A **purpose policy table** (`tier_purpose_policy(tier, purpose, allowed, requires_controls)`) mirrors §3. The retriever (P2/P4), training-export jobs (P9) and the display layer (P10) all check it, so the policy is enforced in code rather than by convention.
- Training exports refuse to run if a row's tier/purpose combination is ❌.
- `source_documents.acquisition_record` is `NOT NULL`; the upload endpoint and the ingestion worker both reject a document without it (G-20).
- `chunks` from dated sources carry a publication date; items generated from them carry `valid_from` / `valid_until` on `question_versions`.
- The PYQ practice flag is per source (`pyq_items.display_allowed`), so cleared sources can be switched on individually.

---

## Sources (for §6)

- Legal500, *India's First AI Copyright Ruling: ANI v. OpenAI*: https://www.legal500.com/intelligence/india/intellectual-property/indias-first-ai-copyright-ruling-the-delhi-high-court-in-ani-v-openai
- Mondaq, *ANI v. OpenAI: Where Will The Court Draw The Line?*: https://www.mondaq.com/india/copyright/1783162/ani-v-openai-where-will-the-court-draw-the-line
- Legal500, *Can A Publisher Say No To AI?*: https://www.legal500.com/intelligence/india/intellectual-property/can-a-publisher-say-no-to-ai-indias-copyright-debate-after-ani-v-openai
- Dig.watch, *AI copyright committee in India yet to publish Part 2*: https://dig.watch/updates/india-ai-copyright-committee-second-working-paper
- Intepat, *DPIIT Hybrid Model Explained*: https://www.intepat.com/blog/ai-training-copyright-india-dpiit-hybrid-model
- India AI Rulebook, *AI and copyright: DPIIT working paper 2025*: https://indiaairulebook.com/learn/ai-policy/ai-and-copyright
- Storyboard18, *Delhi HC on ChatGPT injunction*: https://www.storyboard18.com/digital/openal-vs-ani-delhi-hc-says-injunction-against-chatgpt-could-hurt-indian-al-development-105513.htm
