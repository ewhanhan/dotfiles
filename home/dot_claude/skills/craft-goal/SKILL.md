---
name: craft-goal
description: >-
  Transform a vague request into a strong Goal — a persistent objective with
  an explicit completion contract that names outcome, verification surface,
  constraints, boundaries, iteration policy, and a blocked stop condition,
  so Claude can keep working until evidence proves the work is done or stop
  honestly when no defensible path remains. Use this skill when the user
  wants to "write a /goal", "set a goal", "make this a goal", "help me turn
  this into a /goal", "help me draft a goal", draft a persistent objective
  for multi-turn agentic work, or asks Claude to "keep working until X is
  true." Also trigger when the user describes work that
  needs persistent direction: performance tuning against a measurable
  threshold, fixing a flaky test until fixed-or-explained, reproducing a
  paper, benchmark-driven optimization, migration completion against a
  checklist, or any task where the next action depends on what Claude just
  learned. Trigger even when the user does not say "goal" — if the task
  has a durable objective, an evidence-based finish line, and a path that
  may require several turns of investigation, this skill applies. Skip for
  one-shot edits, single explanations, fixed-diff code reviews, or any
  task with a clean prompt-and-done shape.
user-invocable: true
allowed-tools: AskUserQuestion, Read, Glob, Grep
---

# Craft a Strong Goal

A Goal is not a longer prompt. It is a **scoped, user-controlled completion contract** — not background autonomy without boundaries. A prompt says: do this next thing. A Goal says: keep working until this outcome is true, check against evidence after each turn, and stop only when the evidence confirms completion or no defensible path remains. The user defines the outcome and may pause, resume, or clear the Goal at any point; Claude works against the evidence inside the contract the user wrote.

That distinction shapes everything below. The skill's job is to produce a Goal text that holds up across many turns — narrow enough to audit, broad enough to leave Claude room to choose the next action, and explicit about what "blocked" looks like so the work can stop honestly when it must.

Goals work because at the boundary between turns, Claude can ask: is the outcome true given current evidence? If not, what is the next best action under the iteration policy? If no defensible path remains, stop and report under the blocked stop condition. This is why iteration policy and blocked stop condition are load-bearing — they encode what happens between turns, which is exactly the part a single prompt cannot address.

## When a Goal is the right tool

Goals are strongest when the task has all three of these properties:

- **A durable objective** that does not collapse after a single result.
- **An evidence-based finish line** that something concrete can prove.
- **A path that may require several turns of investigation**, because the next step depends on what the previous turn learned.

Performance tuning against a benchmark, reproducing a flaky test, debugging a failure mode that is not yet understood, migrating code against a completion checklist, reproducing a paper claim-by-claim — these are Goal-shaped. They share the property that the route cannot be planned in full at turn one; learning happens inside the loop.

## When a Goal is the wrong tool — and you should push back

Before crafting a Goal, check that the user actually needs one. If they do not, say so plainly and offer the prompt alternative. Goals deployed against unsuitable tasks waste turns the user could have spent on a one-shot answer.

- **One-shot edits, single explanations, fixed-diff code reviews.** A normal prompt finishes faster, and there is nothing to iterate against.
- **Vague finish lines.** "Make this better." "Refactor this code." Without a measurable outcome, a Goal has no completion condition; it just drifts. Either tighten the finish line first, or use a prompt.
- **Hidden uncertainty.** If the data may be unavailable, the benchmark may be flaky, or proxy evidence is acceptable, the Goal must say so. A Goal that omits this produces overclaimed completions when the path turns out otherwise.

When a task fails any of these checks, surface it. The skill is as much about declining to write a Goal as it is about writing one well.

## The six components

The strongest Goals usually name six things. The source describes lighter versions as "workable but still fairly thin" and the six-component version as "a fuller operating contract" — a gradient, not a strict cutoff. Default to all six. When a component is absent, ask whether the absence is intentional before producing the final Goal.

### 1. Outcome

What must be true when the work is done. State it as a property of the world, not as an action. "p95 checkout latency below 120 ms on the checkout benchmark" — not "make checkout faster." The outcome is the predicate the rest of the Goal is built around: the verification surface checks it, the constraints bound it, the blocked stop condition says when to give up reaching it. If the outcome is not a checkable predicate, no other component can rescue the Goal.

### 2. Verification surface

The specific artifact that proves the outcome — a benchmark, test suite, build, report, generated file, command output, or named source material. Without this, "done" reduces to model belief, which is not done. Name the surface precisely: "the checkout benchmark at benchmarks/checkout/", not "performance tests"; "the integration suite at tests/integration/", not "the existing tests." Precision here is what makes completion auditable later.

### 3. Constraints

What must not regress while Claude works. Correctness must stay green. Public API must not change. Memory must stay below N. P99 must not degrade while improving p95. A Goal without constraints invites improvements that trade away something the user did not intend to trade — the constraint is what stops Claude from solving the problem in the wrong direction.

### 4. Boundaries

Which files, tools, data, repositories, or resources Claude may use. Limits the blast radius. Prevents Claude from "fixing" code outside the relevant area when it gets stuck inside it.

### 5. Iteration policy

How Claude should decide what to try next after each attempt. What to record between iterations. What signal would change the strategy. Without this, a Goal can collapse into thrashing — many attempts with no learning carried forward, the same change tried twice in different disguises. The iteration policy is the memory layer between turns.

### 6. Blocked stop condition

When Claude should stop and report that no defensible path remains. What "blocked" looks like in this Goal — benchmark cannot run, required data unavailable, no remaining hypotheses, three iterations with no measurable improvement. What the blocker report must contain: paths attempted, evidence gathered, the specific blocker, the next input needed to unblock.

Without #6, a Goal can run indefinitely in low-yield iteration. With #6, "blocked" becomes a first-class outcome rather than a failure — the difference between a contract and a wish.

## The pattern

A useful template:

```
/goal <desired end state> verified by <specific evidence> while preserving <constraints>. Use <allowed inputs, tools, or boundaries>. Between iterations, <how Claude should choose the next best action>. If blocked or no valid paths remain, <what Claude should report and what would unlock progress>.
```

The `/goal` prefix is conventional notation that marks the text as a Goal rather than a normal prompt. The user may replace it with any marker their setup uses or none at all — the components matter, the prefix is signal.

This template is a starting structure, not a straitjacket. Components can be reordered, merged, or split across sentences when natural. What matters is that all six appear in some recognizable form.

## Weak → strong

One common use of this skill is transforming a weak Goal the user already drafted into a strong one.

**Weak:**

```
/goal Improve performance
```

**Strong:**

```
/goal Reduce p95 checkout latency below 120 ms, verified by the checkout benchmark, while keeping the correctness suite green. Use only the checkout service, benchmark fixtures, and related tests. Between iterations, record what changed, what the benchmark showed, and the next best experiment to try. If the benchmark cannot run or no valid paths remain, stop with the attempted paths, the evidence gathered, the blocker, and the next input needed.
```

The strong version added all six components: outcome (threshold), verification (named benchmark), constraint (correctness suite), boundaries (named files/areas), iteration policy (record per attempt), blocked stop condition (specific failure modes plus report shape).

When transforming, ask what the user actually means by the vague terms. "Better" — faster, smaller, more readable, fewer dependencies? "Reproduce" — exact replay, approximate reconstruction, claim-by-claim audit? "Fix" — make the symptom go away, or find and address the root cause? The user knows; the Goal must encode it. When a component cannot be filled without more information, ask one specific question rather than guessing. A wrong specific in a Goal compounds across turns; an honest question costs one exchange.

See `references/examples.md` for worked transformations across performance, debugging, documentation, migration, and research domains.

## Code versus research: two evidence regimes

Goals split roughly into two evidence regimes. Treat them differently.

**Code and engineering Goals** usually have a clean verification surface: a test passes or fails, a benchmark hits a number or does not, a build succeeds. The Goal should name the surface and the threshold. Completion is binary against that surface. If p95 improves from 180 ms to 135 ms, the Goal is not done. If latency drops below 120 ms but correctness tests fail, the Goal is not done. If the benchmark cannot be run, Claude must surface that blocker rather than declare success.

**Research and investigation Goals** often cannot reach exact proof. Define the evidence standard _before_ the work begins. Name what counts as:

- **Exact reproduction** — original mechanics replayed bit-for-bit (only when source material allows).
- **Partial reconstruction** — rebuilt mechanics with close but not identical outputs.
- **Proxy support** — adjacent evidence (e.g., a trained replacement producing similar histograms) that raises confidence without proving the original.
- **Blocked** — claims that cannot be reproduced from available material.

A research Goal should ask Claude to build a claim inventory, map claims to evidence, implement feasible pieces, label blockers, and produce an audit that preserves these distinctions rather than flattening them into a single success claim. The final artifact is a ledger, not a verdict — one entry per headline claim, in this shape:

```
Claim: <the specific headline being audited>
Route: <what Claude did to test it>
Evidence surface: <what was inspected to determine status>
Status: <one of the four — exact reproduction, partial reconstruction, proxy support, blocked>
Remaining uncertainty: <what would change the status, if anything could>
```

For complex research, this is the difference between generating an answer and producing an audit. A weak Goal returns a plausible-looking conclusion that flattens the four statuses into a single success claim. A strong Goal returns a ledger that names what was reproduced exactly, what was partially reconstructed, what was proxy-supported, and what remains blocked — and the audit is the only honest output when exact proof is unreachable.

## Narrow enough to audit, broad enough to discover

A common failure mode is overspecifying the path. "Fix the failing checkout test" is too narrow if the real issue is upstream. "Improve the whole system" is too broad — there is no audit surface. The sweet spot prescribes the **completion standard**, not the **route**:

> Make the checkout test suite pass on the current branch without changing public API behavior.

Claude can choose how to get there; the user can verify when it arrives. The same principle applies to every domain. Prescribe the destination and the constraints; leave the route to the iteration loop.

## Output format

Two modes:

- **Probe and refine** — the default for any Goal-shaped task. The loop terminates naturally — in zero rounds when the user already specified everything genuinely necessary, in several rounds when many components need user input.
- **Decline** — when the task is not Goal-shaped.

### Probe and refine (two-step workflow)

Whether the user describes the work as a vague request, a weak Goal, or a partial draft, the flow is the same: produce a draft Goal, then iteratively tighten it. The source endorses this as a "two-step workflow" (goals.md:73) and explicitly allows Claude to "ask for any genuinely necessary missing detail" during tightening — multi-question probing is in-bounds when the gaps are real.

The loop:

1. **Draft.** Produce a Goal from the user's description. Fill components that are inferable from context; mark those that are not.
2. **Identify genuinely-necessary gaps.** Look at missing or vague components. Filter to gaps where a wrong guess would compound across turns. Skip questions whose answers are reasonably inferable from context — the source's "genuinely necessary" qualifier means restraint matters more than completeness.
3. **Probe in batches.** If genuinely-necessary gaps exist, bundle up to 4 open questions into a single AskUserQuestion call (the tool's per-call maximum). Each question gets 2-4 concrete options drawn from the user's context plus the implicit "Other" escape. Use multi-select only when a component genuinely allows multiple answers (e.g., several constraints to preserve, several boundaries to allow). If no genuinely-necessary gaps exist, skip directly to step 5.
4. **Integrate.** Fold the answers into the draft. Re-check what is still genuinely missing — not what is still missing.
5. **Finalize or loop.** If genuinely-necessary gaps remain, repeat steps 2–4. Otherwise, return the polished Goal in a fenced code block, followed by one to three lines naming what was added or sharpened and why — and, if relevant, one line naming any soft edges or inferences the user might want to revisit. No introductory framing, no restating the request. The "genuinely necessary" gate is the stop condition; if you find yourself asking questions whose answers do not change the structure of the Goal, the loop has become padding and should terminate.

The loop's early-termination case matters: when the user's first message already names everything genuinely necessary, the right answer is to draft and return without probing. The failure mode at the other extreme is pedantic probing — asking about every component when several can be inferred from the first message. The skill exists to produce a Goal the user can use, not to demonstrate the six-component checklist.

### Decline

When the task is not Goal-shaped (one-shot edits, vague finish lines, hidden uncertainty), say so plainly and offer the prompt alternative. The skill's value is partly in declining to write a Goal when a prompt would serve better.

## The principle

A Goal does not ask Claude to finish. It tells Claude **what finished means**. The objective persists; the evidence decides.
