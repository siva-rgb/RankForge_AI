# LLD: <task id> <feature name>

This file is written and approved **before any implementation code**. Copy it to
`docs/lld/<task id>.md` and fill in every section. A section that doesn't apply says
"n/a: <reason>"; it is never left out. Code starts only when the owner has approved the LLD.

Status: draft | in design review | approved (<date>, owner)

## 1. Place in the HLD
- HLD module and workflow step this belongs to:
- What it receives, and from which module:
- **Who uses its output, and what each user needs from it.** For example: stored as JSON, sent
  to a worker (pickle), shared between requests (must be read-only), read by many users at
  once, shown in the UI.
- What must be easy to plug in later (extension points), and how a new one plugs in without
  editing this module:

## 2. Components (one job each)
One row per class or function. If a row needs "and" to describe its job, split it.

| Component | Its one job | Signature (inputs → output) | Raises | Used by |
|---|---|---|---|---|

## 3. Data model
Every field, with no exceptions.

| Field | Type (strict?) | Required / default | Limits (min, max, length, digits, pattern) | Invariants with other fields | Why |
|---|---|---|---|---|---|

Collections: say whether each one is a list or a map, why, what it is keyed by, and whether it
is read-only once built. Example: one user's calculator history can be a list; history for
many users is a map from user id to a list.

## 4. Failure-mode catalogue
Go through **every category below for every input boundary**: each argument, file, network
reply, database row and environment value. Each row gets a decision (reject with this message
/ accept / convert) and a REQ-ID. A category that can't happen at a boundary gets one row
saying why.

| # | Category | Questions to answer | F1.1 findings it would have caught |
|---|---|---|---|
| A | **Dependency failures** | What can each library we call raise or return? Read its source or documentation for the full list, not a sample. How does each one map into *our* error type? How do we tell "bad input" apart from "our own bug"? | R1#1, R1#2, R1#3, R2#3, R3#2, R4#1, R4#2, R5#1 |
| B | **Environment / OS** | Missing, empty, a folder instead of a file, a device name (`CON`), a null character, permissions, symlinks, Windows vs Linux, a timeout, a disk that is full | R1#11, R2#7, R3#6 |
| C | **Type strictness** | Text where a number is expected, a bool where an int is expected, null, a list where a map is expected. Is quietly converting the value ever correct? | R1#6, R2#6 |
| D | **Values and limits** | Empty / blank, zero, negative, min/max, length, digits and decimals, just inside and just outside every limit, duplicates, invariants between fields, unknown references | R1#4, R1#7, R1#8, R2#5, R3#5, R4#4 |
| E | **Shared state** | Is it built once and shared? Then it is read-only all the way down, including nested lists and maps. What about many readers at once? | R1#5, R3#3, R4#3 |
| F | **Persistence / round-trip** | Every format a user from §1 puts it in (JSON, DB, pickle, cache, copy): does it come back exactly the same? Precision, Decimals, large numbers | R2#1, R2#2, R3#1 |
| G | **Error contract** | The exact list of exceptions that may leave the module. Is every problem reported at once? Does every message name the file, field and value? Are messages stable? | R1#9, R1#10, R2#4, R5#3 |
| H | **Test design** | One test per REQ-ID; each limit tested on both sides; generated (fuzz/property) tests on every boundary that takes outside input; no test that depends on a library's exact wording; every claim in the log is backed by a test | R1#12, R2#8, R3#4, R4#5, R5#2 |

| REQ-ID | Boundary | Category | Input / situation | Decision and exact message | Test |
|---|---|---|---|---|---|

## 5. Error contract
- Exceptions that may leave this module, and nothing else:
- How each dependency's exceptions map onto them:
- What is treated as our own bug and re-raised unchanged:

## 6. Test plan
- Example tests: one per REQ-ID in §4, named `test_req_<area>_<nnn>_…`.
- Generated tests: for each outside-input boundary, the generator and the property it must
  hold (e.g. "any text → ExamPack or PackError"), with a fixed seed.
- Round-trip tests, for each format in §1.

## 7. Design review record
- Reviewer and date. The review checks this LLD against the §4 checklist before any code.
- Findings and how each was resolved:
- **Learning loop:** if any later review finds a problem that no category above covers, the new
  category is added to this template in the same round.
