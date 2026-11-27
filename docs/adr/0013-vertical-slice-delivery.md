# ADR-0013: Vertical-slice delivery, production-grade from S0

- **Status:** Accepted
- **Date:** 2026-11-27
- **Related gaps:** G-15, G-26, D-3, D-4, D-5

## Context
- The team is **2 engineers** (D-3). The owner requires production-grade infrastructure from the start, built **one feature at a time**: each feature reaches production before the next begins (D-4).
- TDD v0.2 milestones were horizontal layers (all knowledge, then all generation, then all student features), so nothing reached users until late.
- The roadmap was not tied to the JEE Main calendar (January and April sessions).

## Decision
1. **S0 platform baseline:** Kubernetes (k3s or provider-managed, D-5), CI/CD, Postgres + pgvector with backups, S3-compatible storage, TLS, monitoring and secrets are live in production first.
2. Deliver in **vertical slices**, each released to production with a readiness checklist:

| Slice | Target | Scope |
|---|---|---|
| S0 Platform baseline | Dec 2026 – Jan 2027 | Cluster, CI/CD, Postgres, storage, TLS, monitoring, secrets |
| S1 Exam Pack + syllabus | Feb 2027 | Pack loader (full X-1 schema), JEE Main pack, syllabus in production |
| S2 Physics generation | Feb – Apr 2027 | Ingestion, retriever, pipeline with Verifier registry + Blind Solver, sandbox, review console, publish |
| S3 Practice + feedback | Apr – May 2027 | Auth + consent, practice, solutions, misconception feedback, wrong-answer map, Elo |
| S4 Mock test | May – Jun 2027 | Full mock, NTA CBT skin, decimal scoring, attempt-strategy analytics |
| S5 Payments | Jun – Jul 2027 | Per-exam purchase, entitlements; closed beta Jul – Aug 2027 |
| S6 Chemistry + Maths, metrics | Jul – Sep 2027 | Remaining subjects, pool sizing, metrics/PostHog, prediction plugin |
| Launch | Oct 2027 | Public launch for the JEE Main January 2028 session |

3. Each component is introduced in the **first slice that needs it** (e.g. the gVisor sandbox in S2, the embedder when retrieval arrives).
4. Provider-managed equivalents (managed Kubernetes, managed Postgres with pgvector, provider object storage) are allowed behind portable interfaces where they save engineer time.

## Consequences
- Every slice is usable in production, and feedback arrives early. The closed beta runs during the April–August prep season.
- Ops work is front-loaded into S0, which delays the first feature by about 6 weeks.
- Later subjects (Chemistry, Maths) arrive after Physics. The beta may start with partial subject coverage.
- Dates are targets. Slippage moves the launch session, so it is reviewed at each slice exit.

## Alternatives considered
- **Horizontal milestones** (TDD v0.2 §14): delays production feedback and doesn't fit the owner's delivery rule.
- **Minimal infrastructure first** (single VM with Compose): rejected by the owner (D-4).
