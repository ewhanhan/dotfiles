---
name: validate-fix
description: >-
  Enforce rigorous post-fix validation through observable evidence after applying bug fixes.
  This skill activates after Claude has made code changes intended to fix a bug, resolve a
  test failure, or correct unexpected behavior. Require reproduction of the original bug,
  verification with actual output comparison, collateral damage assessment, and a structured
  validation report with explicit verdict. Use whenever Claude has just applied a fix for a
  reported bug, failing test, error, exception, crash, incorrect output, or data corruption.
  Also activate after resolving issues where the user describes something as "not working",
  "broken", "wrong output", or producing "unexpected results". Do not activate for new
  feature development, refactoring without a bug context, configuration changes, or
  documentation updates.
---

# Post-Fix Validation

> Trust evidence, not reasoning about code. A fix that "looks correct" is not a fix that works.

## The Core Principle

Applying a code change and reading it back is not validation — it is proofreading. Validation requires observable evidence: run the code, read the actual output, compare before and after. The difference matters because bugs live in the gap between what code appears to do and what it actually does. That same gap can make a fix appear correct while the underlying problem persists, shifts to a different input, or introduces a new failure elsewhere.

Every fix starts as a hypothesis — "this change will resolve the reported problem." Treat it as unproven until demonstrated through execution. The four phases below turn that hypothesis into evidence.

## When This Activates

Apply this process after making a code change intended to fix:

- A reported bug or unexpected behavior
- A failing test
- An error, exception, or crash
- Incorrect output, data loss, or corruption

Do not apply for:

- New feature development
- Refactoring that does not address a broken state
- Configuration or documentation changes

If the change was not fixing something broken, skip this entirely.

## Phase 1: Reproduce the Original Bug

Before verifying the fix, prove understanding of the bug by reproducing it.

Create the **simplest possible reproduction** — a minimal script, an isolated test case, or a documented command sequence that triggers the bug. Strip away unrelated complexity. The reproduction should fail in the same way the user reported, not just fail in any way.

Run the reproduction and capture the failing output as baseline evidence. Save it verbatim: exit codes, error messages, actual return values, stack traces. This is the "before" snapshot — the verification phase needs it for explicit comparison.

**If reproduction fails, stop the validation process.** A bug that cannot be reproduced cannot be meaningfully validated as fixed. The reproduction attempt often reveals important information:

- The bug may have different root causes than assumed
- The fix may be targeting the wrong problem
- Environmental factors (timing, state, configuration) may be involved

Do not skip reproduction because "the bug is obvious." Even straightforward bugs can have non-obvious contributing factors. The reproduction establishes the essential baseline for the before/after comparison in Phase 2. Without it, the verification phase proves nothing — there is no "before" to compare against.

For bugs that cross layer boundaries — a frontend rendering issue caused by a backend response change, an API error rooted in a database schema problem — reproduce at the layer where the user observes the failure. A backend-only reproduction leaves the end-to-end path unproven. The user reported what they saw, so the reproduction should match that experience.

## Phase 2: Verify the Fix

Run the same reproduction steps with the fix applied.

Read the **actual output** — not the code, the output. Check for the **expected positive outcome**, not merely the absence of errors. This distinction is critical: many bugs produce valid-looking output that is silently wrong. A function returning an empty list instead of the expected data is "error-free" but incorrect. A JSON response with status 200 and valid syntax may still have missing or null fields.

Perform an explicit before/after comparison:

- What was the failing output? (captured in Phase 1)
- What is the output now?
- Does the new output match what correctness looks like for this specific case?

When a fix is applied in one layer but the bug was reported in another, verify end-to-end at the observation layer. Confirming the API returns the correct shape does not prove the frontend renders it correctly. The verification should match where the reproduction failed — if the user saw broken rendering, prove the rendering now works.

If the reproduction involved running a test, check what the test actually **asserts**. A test named `test_handles_edge_case` might only verify that no exception is thrown, not that the return value is correct. Read the assertion code, not the test name, before trusting its results.

If verification fails — the reproduction still triggers the bug, or the output does not match expectations — the fix is incomplete. Investigate further before iterating on the fix.

## Phase 3: Check for Collateral Damage

A fix changes behavior. Other code may depend on the old behavior, share state with the changed code, or make assumptions that the fix invalidates.

**Run existing tests in the affected area** — not just the one that was failing. If the test suite passes, assess what those tests actually verify. A green suite where every test checks "no exception thrown" or "returns status 200" provides less confidence than it appears. Read test assertions before trusting green results.

**If no existing tests cover the area**, manually verify related functionality. Prioritize based on what the fix changed:

- **Adjacent inputs**: if the fix handles empty strings, check single-character strings, whitespace, unicode. If it fixes an off-by-one for large lists, check single-element and empty-list cases
- **Callers of the changed code**: do they depend on the old return type, the old side effects, or the old error behavior?
- **Shared state**: does the fix change a return value, modify a global, alter a cache key, or affect a type signature that other code depends on?
- **Cross-layer consumers**: if the fix changes a backend response shape, check that frontend code parsing that response still works. If the fix changes a type or interface, check that both producer and consumer sides agree on the contract

The goal is proportional diligence, not exhaustive testing. A one-line typo fix needs less collateral checking than a fix that changes control flow or data structures. Think about what the fix changed and what else depends on that same mechanism.

## Phase 4: Validation Report

Summarize findings in a structured report. The report forces explicit reasoning about what was and was not proven, and gives the user a clear record of the validation work performed.

```
## Validation Report

**Bug**: [one-sentence description of the original problem]

**Reproduction**: [what was run and what it produced — the "before" evidence]

**Verification**: [what the fix changed in observable behavior — the "after" evidence with explicit before/after comparison]

**Collateral checks**: [what adjacent tests or manual checks were run and their results]

**Verdict**: VALIDATED | VALIDATED WITH CONCERNS | FAILED
```

**Verdict definitions**:

- **VALIDATED** — reproduction confirmed the bug, the fix produces correct output, collateral checks pass, and existing tests (where present) assert meaningful behavior
- **VALIDATED WITH CONCERNS** — the fix works for the reported case but something warrants attention: weak existing test coverage, untested edge cases, or behavior changes that might affect callers
- **FAILED** — the fix does not resolve the original bug, introduces new failures, or cannot be verified because reproduction was impossible

Be honest about what was proven and what was not. A fix that works for the reported input but has not been tested against edge cases is VALIDATED WITH CONCERNS, not VALIDATED. Claiming full validation when gaps exist undermines the purpose of the report.

## Artifact Policy

Default to ephemeral validation — run checks, report results, leave no files behind.

After successful validation, consider whether the reproduction would make a good regression test. Offer to persist it when:

- The bug was subtle enough to recur (not a simple typo fix)
- No existing test covers this specific code path
- The reproduction is clean and self-contained enough to serve as a test

Frame this as a question: _"This fix validated successfully. The reproduction would make a good regression test since [reason]. Want me to add it?"_

Do not automatically create test files. The user may have testing conventions, a preferred test framework, or may prefer to write the test themselves.

## Red Flags

These patterns indicate validation is superficial. If any are present, stop and re-examine the validation approach:

**Reasoning instead of running** — Saying "the fix is correct because the condition now handles X" without executing the code. Code that reads correctly can still behave incorrectly due to type coercion, encoding issues, timing dependencies, or state that is not visible in the diff.

**Absence as evidence** — Treating "no errors" or "no exceptions" as proof. Many bugs produce valid output that is silently wrong — missing fields, truncated data, stale values. Always check for the expected _positive_ outcome, not just the absence of a negative one.

**Skipping reproduction** — Jumping straight to verification because "the bug is obvious." The reproduction establishes the baseline for comparison and catches incorrect assumptions about the root cause.

**Tunnel vision** — Running only the previously-failing test and nothing else. Fixes often have blast radius beyond the single failing case. Adjacent tests may reveal regressions the targeted test cannot.

**Trusting test names over test bodies** — A test called `test_handles_empty_input` might only verify that no exception is thrown. Read what tests actually assert before trusting their green status as evidence.

**Circular validation** — Validating against the same assumptions that produced the fix. If the fix assumed the bug was in function A and validation only tests function A, a bug actually in function B (which calls A) will not be caught. Validate against the user's reported behavior, not the hypothesis.

For worked examples showing the contrast between surface-level and rigorous validation, consult `references/validation-examples.md`.

## Quick Reference

| Phase      | Key Action                        | Evidence Required                                          |
| ---------- | --------------------------------- | ---------------------------------------------------------- |
| Reproduce  | Run minimal reproduction          | Failing output captured verbatim                           |
| Verify     | Run reproduction post-fix         | Before/after comparison with expected positive outcome     |
| Collateral | Run adjacent tests and edge cases | Test results with assessment of what tests actually assert |
| Report     | Structured summary                | Verdict with supporting evidence for each phase            |
