# ADR-0011: Verifier registry & Blind Solver

- **Status:** Accepted
- **Date:** 2026-11-27
- **Related gaps:** G-04, G-06, G-07, X-3, X-6, R-1

## Context
- The v0.2 pipeline routed items through a hard-coded "Numeric? yes/no" switch: SymPy for numerics, a grounding check for everything else. That cannot express Reasoning puzzles (constraint solving with a uniqueness proof), figure rules, or dated General Awareness facts.
- The same LLM wrote the derivation **and** the SymPy script from the same understanding of the problem. If its physical model was wrong, the code computed the wrong answer faithfully. The sandbox proves arithmetic, not modelling.
- The critic saw the key, so it was anchored to it.

## Decision
1. **Verifier plugin registry.** A `Verifier` Protocol: `verify(draft, ctx) -> VerificationResult{passed, authoritative_answer, uniqueness_proven, evidence, confidence}`. Implementations: `sympy_numeric`, `constraint_solver` (Z3 / python-constraint; must prove exactly one solution), `grounding_check`, `grounding_check_dated`, `figure_rule`, and later `rdkit_chem`. The generation profile (X-5) selects the verifier per subject × question type. The graph topology does not change.
2. **Blind Solver (Agent 3c).** After verification, a **different model** solves the stem with no access to the solution, key or distractors. Disagreement raises the risk score and forces FULL review with both solutions shown. The result is stored as `question_verifications.kind = 'blind_solve'` (blind answer, agreement, solve effort). Solve effort feeds the target-solve-time check (X-6).
3. **Two-pass critic.** Pass A is key-blind (solvable, unambiguous, single correct answer). Pass B is key-aware (pack rubric, difficulty, target solve time).
4. Physics numerics add dimensional checks with `sympy.physics.units`.
5. Wording: keys are "computationally verified and independently cross-checked", never "guaranteed correct".

## Consequences
- An extra LLM call per item. Cost is added to TDD §17.3 and offset by earlier rejection of bad items.
- New metric: the Blind Solver agreement rate per category, which predicts SME rejection and ambiguity.
- The sandbox must allow the constraint-solver libraries in its import allow-list.
- Correlated blind spots remain if the Blind Solver uses the same model family. Prefer a different family, configured in the LLM Gateway.

## Alternatives considered
- **Keep the numeric switch:** blocks Reasoning, figure and GA verification for later exams.
- **Self-consistency with the same model** (multiple samples): cheaper, but its errors are correlated with the generator's.
- **SME-only checking:** does not scale and wastes review time on items a machine could reject.
