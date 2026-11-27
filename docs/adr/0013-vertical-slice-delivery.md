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
- Every slice is usable in production, and feedback arrives early. The free closed beta runs mid-July to August 2027, during the prep season (see Amendment 1).
- Ops work is front-loaded into S0, which delays the first feature by about 6 weeks.
- Later subjects (Chemistry, Maths) arrive after Physics. The beta may start with partial subject coverage.
- Dates are targets. Slippage moves the launch session, so it is reviewed at each slice exit.

## Amendment 1 (2026-11-27): roadmap review, G-27 to G-33

The slice table above is **superseded** by TDD §14 and [`ROADMAP.md`](../ROADMAP.md). The principles (S0 first, vertical slices, components introduced when first needed) stand. What changed:

1. **Three parallel tracks:** engineering slices, a continuous content and review track from S2, and an owner/business track starting Dec 2026 (G-28, G-32).
2. **New slice order:**
   - S0 platform
   - S1 Exam Pack
   - S2 Physics generation + review
   - S3 practice + feedback (with reporting and data rights)
   - S4 content scale-up (Chemistry + Maths, templates, pool filler, remediation)
   - S5 mock tests (Physics sectional, then full PCM)
   - S6 payments (during a free beta)
   - S7 metrics + prediction
   - 3–4 weeks of buffer with an NTA pattern re-check

   This replaces "full mock in S4" with only Physics content available (G-27).
3. **D-4 restated:** slices reach production in order; the next slice may be built while the previous one is hardened, but nothing from it ships first (G-29). *Owner to confirm.*
4. **Launch:** Oct 2027 target, **mid-Nov 2027 latest** (G-30). Launch pool ≈ 8.4k PCM (45-day no-repeat window), ≈ 13.8k by Dec 2027 (G-31).
5. **S0 trimmed:** Terraform added; Loki/OTel move to S2, GlitchTip to S3; Argo CD is optional. Item templates move from S2 to S4 (G-33).

## Alternatives considered
- **Horizontal milestones** (TDD v0.2 §14): delays production feedback and doesn't fit the owner's delivery rule.
- **Minimal infrastructure first** (single VM with Compose): rejected by the owner (D-4).
