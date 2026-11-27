# ADR-0012: Staged learner model: Elo → IRT → BKT

- **Status:** Accepted
- **Date:** 2026-11-27
- **Related gaps:** G-15a, G-16, D-10

## Context
- 3PL IRT needs about 200+ responses per item. A beta with 2,000 users and 5k items would need about 1M responses (about 500 per user), and most beta users answer fewer than 100, so most items would never calibrate. The 3PL guessing parameter needs even more data.
- BKT across thousands of concepts has parameters that can't be estimated reliably early on, and it ignores forgetting.
- The owner decided (D-10) that **all three models are used over the product's life**: Elo first while data is sparse, then IRT and BKT as data grows.

## Decision
1. One `LearnerModel` interface (packages/adaptive): `update(response)`, `ability(user, scope) -> (theta, se)`, `item_difficulty(item) -> (b, se)`, `mastery(user, concept) -> (p, se)`. Assessment, selectors and the dashboard depend only on this interface.
2. Implementations:
   - **EloModel** (stage 1, launch): student and item ratings (`elo_ratings`), with per-concept mastery as an Elo-style estimate with time decay.
   - **IrtModel** (stage 2): Rasch/2PL with item-family (hierarchical) priors from `item_templates`, seeded from Elo ratings; 3PL only where data supports it.
   - **BktModel** (stage 3): per-concept mastery once concepts have enough responses per student.
3. **Per-scope, data-driven switching.** `learner_model_stage(scope_type, scope_id, stage, switched_at, eval_metrics_jsonb)`. A scope (item, subject or concept) moves to the next stage only when (a) a configured data threshold is met **and** (b) the new model beats the current one on held-out log-loss/AUC.
4. **Shadow mode:** later stages run in calibration workers and are scored on held-out data before they serve students. Fallback to the previous stage is a config switch.
5. Every stage returns estimates with uncertainty. Initial item ratings come from the per-pack difficulty rubric (X-6).

## Consequences
- Adaptive features work from the first response at launch.
- Different parts of the pool can be on different stages at once, which needs clear dashboards.
- Three models to maintain. The shared output contract keeps that cost contained.
- Probe items (G-16) and reported exam results (G-17) give extra validation data.

## Alternatives considered
- **3PL + BKT at launch:** cannot be estimated on beta data.
- **Elo only, forever:** simpler, but gives up discrimination parameters and calibrated mastery once data allows.
- **Global switch by milestone date:** ignores uneven data across the pool.
