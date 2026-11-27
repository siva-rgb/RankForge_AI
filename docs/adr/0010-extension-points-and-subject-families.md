# ADR-0010: Extension points & subject families

- **Status:** Accepted
- **Date:** 2026-11-27
- **Related gaps:** G-01, G-25, X-1..X-12, R-7 (see `docs/gap_analysis.md` §3)

## Context
JEE Main is the first exam, but the platform must onboard NEET, JEE Advanced, Railways, Banking and SSC without core changes. The v0.2 design was exam-agnostic in configuration only. Its logic still contained JEE assumptions: a numeric/non-numeric verifier switch, NTA percentile prediction, single-paper patterns and integer marks. HLD v0.1 §11 also wrongly claimed that Assessment and Adaptive needed no changes for a new exam. Railways (RRB NTPC / Group D) differs from JEE on almost every axis, which makes it the reference test case.

## Decision
1. Everything exam-specific goes through exactly **12 extension points**: Exam Pack (X-1), question-type plugin (X-2), Verifier (X-3), DistractorStrategy (X-4), generation profile (X-5), quality rubric (X-6), grounding policy (X-7), PredictionPlugin (X-8), remediation policy (X-9), freshness policy (X-10), language pipeline (X-11), player skin (X-12).
2. Everything else is **core and exam-neutral**: Assessment, Adaptive, Review, Identity and Billing modules, the LangGraph graph topology, and the LLM Gateway.
3. Plugin codes named in a pack are resolved against a registry when the pack loads. An unknown code fails validation at load time.
4. Content (syllabus nodes, items, misconceptions, archetypes) is owned by a **subject family** (`STEM_PCM`, `STEM_BIO`, `GOVT_QUANT`, `GOVT_REASONING`, `GOVT_GA`, `GOVT_ENGLISH`). Exam Packs are thin selection layers via `exam_node_map` and `question_exam_eligibility`.
5. Marks are stored as decimals (`NUMERIC(6,3)`) to support schemes such as +1/−⅓.

## Consequences
- Onboarding an exam is a checklist against X-1..X-12 (HLD §11). A paper exercise, "Onboard RRB NTPC", in TDD §4 is the acceptance test. It passes only if no core module changes.
- Items can serve several exams, so the second and later exams in a family are much cheaper (supports BO-5).
- Plugin interfaces must be designed now, even though JEE Main uses only a few implementations.
- Risk: an extension point may prove too narrow. The rule is to widen the extension point, never to special-case the core.

## Alternatives considered
- **Per-exam code paths** (`if exam == ...`): fastest for one exam, but costly and error-prone for each new one.
- **Exam-owned content pools:** simpler ownership, but duplicates shared Quant/Reasoning/PCM content across exams.
- **Generic rules engine for everything:** too abstract for 2 engineers; typed plugins plus config are enough.
