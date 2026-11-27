# ADR-0014: Per-exam config pricing

- **Status:** Accepted
- **Date:** 2026-11-27
- **Related gaps:** G-02, D-2

## Context
- The owner runs RankForge as a small **cost-recovery** project. A student pays a low price per exam to **attempt that exam's tests**.
- **₹50 is a hypothetical placeholder** and may change before launch. BRD v0.2 §6.7 described a freemium + Pro subscription model that no longer applies.
- The price must cover LLM, infrastructure and payment costs, so per-user serving cost must stay near zero.

## Decision
1. **Per-exam purchase.** An `exam_purchases(id, user_id, exam_id, price_inr NUMERIC, includes_jsonb, gateway_ref, valid_until)` row unlocks attempting that exam's tests. It replaces Pro subscriptions.
2. **Price is config**, never code. Each Exam Pack has a `pricing` block (`price_inr`, `includes`, `free_allowance`) that can be changed without a deploy. The purchase stores the price paid at that time.
3. Entitlement checks happen at session creation (Billing → Assessment interface).
4. The unit-economics model (TDD §17) takes price as an **input** and reports break-even paying users per month and the minimum viable price at several price points (e.g. ₹30 / ₹50 / ₹99).
5. Design rule: the serving path has near-zero per-user LLM cost (pool-first, pre-generated explanations). Any per-user LLM feature has a per-user cap.

## Consequences
- Pricing experiments need no code change.
- What one purchase includes (all mocks for a cycle, N mocks, or a time period) is still open (gap Q-1). The default is all mocks of that exam for one exam cycle; the `includes` block expresses the options.
- The free allowance (default: one free mock) is config too.
- Payment gateway fees (~2% + GST) take a large share of a small ticket, so the cost model must include them.

## Alternatives considered
- **Freemium + Pro subscription** (BRD v0.2): doesn't match the cost-recovery goal.
- **Hard-coded price:** every change would need a deploy.
- **Pay per mock:** possible later via the `includes` block; not the default.
