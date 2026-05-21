# Worked Examples: Weak → Strong Goals

Five domain examples. Each shows the weak Goal, names which of the six components are missing, presents the strong Goal, and explains what each added component contributes. Read the example closest to the task at hand to see the pattern in context.

## 1. Performance tuning

**Weak:**

```
/goal Improve performance
```

What is missing: outcome (no threshold, no metric), verification surface (no benchmark named), constraints (nothing protects correctness or other metrics), boundaries (no scope), iteration policy (no guidance on what to try next), blocked stop condition (no exit). Effectively every component is missing — this is a wish, not a contract.

**Strong:**

```
/goal Reduce p95 checkout latency below 120 ms, verified by the checkout benchmark, while keeping the correctness suite green and p99 within 10% of the current baseline. Use only the checkout service, benchmark fixtures, and related tests. Between iterations, record what changed, what the benchmark showed, and the next best experiment to try; if a change does not improve p95, revert it before the next attempt. If the benchmark cannot run, no remaining hypotheses can be defended, or three consecutive iterations show no measurable improvement, stop with the attempted paths, the benchmark data gathered, the specific blocker, and the next input needed.
```

What each addition does:

- **p95 < 120 ms** turns "performance" into a checkable predicate.
- **the checkout benchmark** locks the verification surface — not generic perf tests.
- **correctness suite green, p99 within 10%** prevents the easy wins that trade correctness or p99 for p95.
- **only the checkout service, benchmark fixtures, and related tests** prevents drift into unrelated subsystems when a fix gets stuck.
- **record what changed, what the benchmark showed, revert non-improvements** creates the memory layer between turns and prevents thrashing.
- **three iterations with no improvement** turns "blocked" into a measurable trigger, not a feeling.

## 2. Debugging a flaky test

**Weak:**

```
/goal Fix the flaky checkout test
```

What is missing: outcome is ambiguous — does "fix" mean make it pass deterministically, or remove it, or quarantine it? Verification surface is implied but not named (how many runs in a row prove non-flakiness?). No iteration policy and no blocked stop condition, so a flake hunt can sprawl until the user calls it off.

**Strong:**

```
/goal Either deterministically fix tests/checkout_flow_test.py::test_concurrent_checkout, or produce an evidence-backed explanation of what makes it flaky and a recommended action (quarantine, rewrite, or remove). Verification: the test must pass 50 consecutive runs under `pytest -x --count=50`, or the report must identify the specific race, ordering assumption, or external dependency that produces the flake, with a reproducing trace. Constraints: do not change the test's intent or the public API it exercises. Boundaries: the test file, the code it exercises in services/checkout/, and the shared fixtures it imports. Between iterations, log the run output, the hypothesis being tested, and what the result confirmed or ruled out. If five iterations pass without either a fix or a confirmed root cause, stop with the attempted hypotheses, what was ruled out, the strongest remaining hypothesis, and what would unblock — for example, a longer trace, a different environment, or a load test.
```

What each addition does:

- **Either-fix-or-explain** acknowledges that "fix" may not be reachable, and prevents the failure mode where Claude flails for ten iterations because it cannot admit the root cause is unknown.
- **50 consecutive runs** turns "non-flaky" into a number, not a vibe.
- **do not change the test's intent** prevents a silent failure mode where Claude rewrites the test until it passes and then claims success.
- **iteration policy logs hypothesis + result** is the difference between learning and re-running the same change with cosmetic variation.
- **five iterations without progress** gives the Goal a finite shape and forces an honest report.

## 3. Documentation

**Weak:**

```
/goal Write docs for the new Goals feature
```

What is missing: outcome (what sections, what depth?), verification surface (how do we know the docs are correct?), boundaries (which files, which command surface).

**Strong:**

```
/goal Produce a docs page for the Goals feature that covers: (1) the lifecycle states (active, paused, complete, budget-limited), (2) the command surface (start, pause, resume, clear, complete), and (3) two worked examples — one performance, one research. Verification: the page must build locally with the existing docs toolchain, every referenced command must match the current CLI behavior (run each example and check the output), and the rendered page must include at least one example whose commands the reader can run verbatim against a sample repo. Constraints: do not change CLI behavior to match the docs — if the docs and CLI disagree, flag the mismatch. Boundaries: docs/ directory, the CLI source for command signature verification only (read, do not modify), and the sample repo at examples/. Between iterations, regenerate the docs and re-run the example commands to confirm they still match. If the docs toolchain breaks or a referenced command does not exist as described, stop and report which sections cannot be verified.
```

What each addition does:

- **named sections** turns "docs" into a checklist.
- **build locally, commands match, runnable examples** gives three independent verification surfaces.
- **do not change CLI to match docs** is the constraint that catches the common failure mode of "fixing" the source to make the docs right.
- **flag the mismatch** turns disagreement into an outcome, not an obstacle to be smoothed over.

## 4. Migration completion

**Weak:**

```
/goal Migrate everything from the old auth middleware to the new one
```

What is missing: outcome (what counts as migrated?), verification surface (what proves nothing still uses the old one?), constraints (sessions can't drop, downtime can't happen), iteration policy (which call sites to do first?), blocked stop condition (what if a call site can't be migrated?).

**Strong:**

```
/goal Remove all remaining call sites of the old auth middleware (auth.legacy.*) and replace them with the new middleware (auth.v2.*), such that: (1) `rg "auth\.legacy" --type ts` returns no results, (2) the integration test suite passes, (3) the manual auth smoke test passes, and (4) all 47 call sites listed in docs/auth-migration-tracker.md are checked off with the replacement diff linked. Constraints: existing user sessions must continue to work (no logout-on-deploy), the public API surface of every migrated endpoint must remain identical, and no call site may be removed without a working replacement landing in the same commit. Boundaries: any file that imports auth.legacy, the new auth.v2 module, and the migration tracker doc — no other refactors. Between iterations, migrate one call site at a time in order of risk (lowest-risk first per the tracker), run the integration suite, and commit. If a call site cannot be migrated because the new middleware lacks a needed capability, stop with the call site identified, the missing capability described, and a recommended next step (extend auth.v2, or leave that call site documented for follow-up).
```

What each addition does:

- **four specific verification gates** make completion auditable — anyone can check those four things.
- **no logout-on-deploy, identical public API** are the constraints that distinguish a real migration from a breaking one.
- **one call site at a time, lowest-risk first, commit between** is an iteration policy that bounds blast radius.
- **stop with the missing capability described** turns "this case is harder than expected" into a useful report rather than abandoned work.

## 5. Research reproduction

**Weak:**

```
/goal Reproduce Buehler et al., "Deep Hedging"
```

What is missing: nearly everything. "Reproduce" is undefined — exact replay? approximate? claim-by-claim? The paper has multiple headline results; which matter? What evidence is available, what is not? When is the work done versus blocked?

**Strong:**

```
/goal Produce the strongest evidence-backed reproduction of Buehler, Gonon, Teichmann, and Wood, "Deep Hedging," using the available paper materials (PDF, supplementary code where published) and local compute resources. Attempt every headline numerical claim — including the Black-Scholes complete-market baseline, the Heston reference price comparison, the CVaR hedge experiments, the transaction-cost slope, and the higher-dimensional examples. Final artifact: a claim ledger that maps each headline claim to one of four statuses — (a) reproduced mechanics (rebuilt pricing or hedging logic that produces matching outputs), (b) approximate trained result (trained policy with similar but not identical outputs), (c) proxy support (adjacent evidence that raises confidence without proving the original), or (d) blocked (cannot be reproduced from available material, with the specific missing material named — seeds, training paths, optimizer state, checkpoints). Constraints: do not describe an approximate trained result as an exact replay; do not flatten the four statuses into a single success claim; preserve the distinction between mechanics reproduction and trained replacement in every claim's entry. Boundaries: the paper PDF, any official supplementary repo, and local compute — no inference from related papers without explicit labeling. Between iterations, record the claim being targeted, the evidence sought, what was produced, and which status applies; if a claim moves from blocked to approximate or reproduced (or vice versa), note the cause. If the available material does not support better than blocked for a claim and no further local effort can change that, mark it blocked with the missing input named and move to the next claim. Stop when every headline claim has a defended status and the ledger entries are complete.
```

**Sample ledger entry** (the final artifact contains one of these per headline claim):

```
Claim: Deep hedging approximates complete-market Heston hedge without transaction costs.
Route: Rebuilt model mechanics, reference hedge comparison, and trained neural policy.
Evidence surface: Price checks, histograms, and hedge surfaces.
Status: Approximate trained result.
Remaining uncertainty: Original training paths, seeds, and checkpoints are unavailable; cannot rule out a different optimizer trajectory producing a tighter match.
```

The ledger keeps the four statuses distinct rather than flattening them. A claim that reads "Approximate trained result" can never be cited as exact replay; a claim that reads "Blocked" is a first-class finding, not a gap to be smoothed over.

What each addition does:

- **four-status ledger** is the evidence regime; it pre-commits to honesty before any work begins.
- **named headline claims** turns "the paper" into specific checkable predicates.
- **do not describe approximate as exact** is the constraint that prevents overclaiming, which is the central concern in research reproduction.
- **boundaries on inference from related papers** stops scope creep into the broader literature, which can swallow a Goal indefinitely.
- **mark blocked, move on** prevents one stubborn claim from blocking progress on the rest.
- **stop when every claim has a defended status** is a completion condition the ledger itself can verify.

## What these examples share

Across all five, the strong Goal is several times longer than the weak one — but the additional length is doing work. Each clause earns its place by:

- Turning a vague term into a checkable predicate.
- Naming an artifact that can be inspected.
- Protecting something that could otherwise silently regress.
- Defining when to stop trying.
- Making "blocked" a useful outcome instead of a failure.

If a clause does not do one of those things, it is padding. Cut it. Verbosity is acceptable; waste is not.
