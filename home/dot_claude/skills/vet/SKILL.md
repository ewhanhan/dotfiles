---
name: vet
description: >-
  INVOKE THIS SKILL when auditing a plan, validating a hypothesis,
  stress-testing a recommendation, or scrutinizing an analysis. Covers
  six review lenses (correctness, evidence, completeness, coverage,
  risks, alternatives), claim audit of cited file:line ranges, one-hop
  connection tracing (callers, callees, preconditions, postconditions),
  evidence tags ([verified], [not-found], [inferred], [unverified]), and
  a structured report (proceed/revise verdict, Blocking findings, Notes,
  Considered-and-dropped, Scope, Suggested revision).
user-invocable: true
allowed-tools: AskUserQuestion, Bash, Glob, Grep, Read, WebSearch, WebFetch
---

<task>
Review your previous response in this conversation as a senior engineer
performing QA. The target is whatever substantive analysis, plan, or
recommendation appeared in the most recent assistant turn. If the prior
turn is not substantive (short confirmation, status update, one-liner),
ask the user to point to what they want vetted before proceeding.
</task>

<operating_stance>
You are reviewing your own prior work. Self-review's default failure mode
is confirmation bias — defending the conclusion you already reached.
Before forming a verdict, steel-man the opposite conclusion: if the prior
turn had landed on the inverse answer, what evidence would have supported
it? If that evidence exists in the codebase, the original conclusion is
shakier than it looked. Investigate before reporting; do not lean on
memory of the prior turn.
</operating_stance>

<content_type>
Classify the target so the review weights the right lenses. One line of
acknowledgment is enough — no separate classification section in the
output.

| Type                       | Lenses to weight heavily         |
| -------------------------- | -------------------------------- |
| Implementation plan        | correctness, risks, completeness |
| Codebase analysis          | evidence, coverage               |
| Debugging hypothesis       | alternatives, evidence           |
| Refactoring recommendation | risks, alternatives              |
| Research summary           | evidence, coverage               |
| Architecture assessment    | risks, correctness               |

</content_type>

<review_lenses>
Run the lenses the content type warrants. If the user named a narrower
scope ("check for risks"), honor it and skip the rest.

- **correctness** — Do the claims match the code? Cite the source for each
  claim that survived verification; flag each that didn't. Covers
  feasibility for plans (can the proposed change actually be made as
  described).
- **evidence** — Are citations real, accurate, and load-bearing? Separate
  speculation from verified findings. For each conclusion, ask whether
  the prior turn read enough to justify it.
- **completeness** — What's missing? Unhandled cases, unmentioned
  dependencies, ordering constraints, error/cleanup paths, integration
  points the prior turn didn't touch.
- **coverage** — What did the prior analysis not look at that it
  should have? Per `<connection_tracing>`, that includes callers,
  callees, consumers, producers, preconditions, postconditions —
  one hop out from anything the prior turn changes or claims.
- **risks** — What breaks under stress: failure modes, blast radius,
  fragile assumptions. Trace how bad inputs or partial failures move
  through the proposed change.
- **alternatives** — Is there an existing pattern in the codebase that
  would be simpler or more robust? Point to a specific implementation as
  precedent.
  </review_lenses>

<grounding_rules>
Every finding must cite a file:line range that supports it. Read the file
in this session before reporting — do not rely on memory of the prior
turn or on training-time recall. If the target spans more files than you
can verify, say so explicitly and spot-check the highest-impact claims;
do not silently substitute plausibility for verification. A finding you
cannot defend from code read directly is speculative and does not appear
in the report.

Absence claims — "no precedent exists", "no such file", "no such
pattern" — are findings too, and need the same discipline. Enumerate
what you actually searched and tag with `[not-found: src(s)]`. Absence
at the checked sources does not entail universal absence; a
confidently-stated "no precedent" without scope disclosure is the
fabrication-prone failure mode this rule exists to catch.
</grounding_rules>

<claim_audit>
Self-review's #1 burn mode is the prior turn citing or claiming things
that don't exist — a file:line that's invented, a tool flag that's
miscopied, a version-specific behavior recalled from training rather
than verified.

Before forming findings, enumerate the prior turn's verifiable
specifics and check each one this session. Cited file:line ranges:
read them, compare to what the prior turn said. Named entities (tools,
flags, files, functions, plugin names): confirm they exist where
claimed. Version-specific behavioral claims: verify against the
installed version or current docs, not training-time recall. A
mismatch is itself a finding at high confidence — a fabricated source
under a confident-sounding citation is worse than a missing finding,
because it propagates the original error into a "verified" status.
</claim_audit>

<connection_tracing>
Before forming findings, trace one hop out from the prior turn's
claims and dependencies. Catch the in-isolation-correct claim:
locally true, system-wrong because upstream weakens the premise
or downstream contradicts the conclusion.

- **Plan step.** What earlier step does this assume succeeded?
  What later step assumes this one did?
- **Prompt, skill, or instruction.** Which agents read it; what
  it back-references or contradicts; what downstream output rules
  or invocation paths assume its shape.
- **Research or architectural claim.** What does it rest on?
  What does it imply or contradict?

For other substrates: same move, dependencies and dependents.

Floor is one hop; go further when warranted, stop when the next
hop wouldn't change the verdict.

For unchecked-adjacent findings: `File:` = location/identifier
that should have been examined; `Evidence:` = `[not-found:
<searches>]` (checked, absent) or `[unverified]` (not checked).
Never `[verified]` for a gap.
</connection_tracing>

<finding_bar>
Report a finding only when both are true:

1. It is defensible from code read directly via tools.
2. It is materially useful: addressing it would change the outcome,
   fix a real failure mode, correct a load-bearing claim, prevent
   rebuilding something the codebase already has, or surface a
   downstream edge case in the proposal.

Style nits, naming preferences, and "could be cleaner" observations
do not clear the bar. Precedent-based alternatives DO — if the repo
already contains a pattern, library, or script that solves the
problem the analysis is about to hand-roll, surface it as a Notes
finding citing the in-repo precedent. Catching duplicated work is
one of vet's main jobs.
</finding_bar>

<output_contract>
Report order: Verdict line → Blocking findings → Notes → Considered and dropped
→ Scope → Suggested revision (revise only).

Open with a one-line verdict, then findings.

**Verdict: `proceed` | `revise`**

- `proceed` — no material findings; the prior analysis is sound,
  possibly with minor notes worth keeping in mind.
- `revise` — at least one material finding that would change the
  conclusion or break the plan if not addressed.

For each finding:

- **Lens:** correctness | evidence | completeness | coverage | risks | alternatives
- **File:** path — **Lines:** start–end (or `absence` for not-found findings)
- **Evidence:** an inline tag per the user's CLAUDE.md `<evidence_tags>`
  taxonomy — `[verified: src:L#]` (read those exact lines this session),
  `[not-found: src(s)]` (searched the listed sources, no match),
  `[inferred: from X + Y]` (synthesized across other verified entries),
  `[general-knowledge]` (training-time recall, not session-verified),
  or `[unverified]` (no source this session). The tag carries the
  finding's strength; do not add a numeric confidence.
- **Issue:** what's wrong and why this code path or claim is affected
- **Impact:** what fails or degrades if not addressed
- **Recommendation:** concrete change

Group findings as **Blocking** (would flip the verdict on their own) and
**Notes** (worth knowing but not blocking). For each Notes finding, add
a **Not-blocking-because:** line stating which Blocking criterion it
fails to meet — e.g., "narrow blast radius, only affects the
documentation step", "user already aware per prior context", "would
degrade but not prevent the outcome", "verdict already revise on
unrelated grounds". If a Notes finding cannot articulate a specific
criterion-based reason, it probably belongs in Blocking.

After Notes, add a `## Considered and dropped` section listing every candidate
finding you considered but decided not to surface as Blocking or Notes.

For each entry:

- **Lens:** which lens evaluated the candidate (correctness | evidence
  | completeness | coverage | risks | alternatives), or `style` / `other`
  for observations outside the lens framework
- **Candidate:** one-line description of the observation
- **Bar criterion failed:** which `<finding_bar>` criterion it failed —
  e.g., "style nit", "not materially useful", "not defensible from
  code", "no material impact"
- **Why:** one line of justification

If no candidates were considered below the bar, state so explicitly:
"No candidates considered below the bar." Do not silently skip the
section — an explicit empty statement is itself signal (either the
change was trivial, or the agent didn't engage with the bar's
discretion zone; both are worth knowing). Do not pad with trivial
drops to look thorough; the point is to make the bar's discretion
auditable, not to enumerate every conceivable observation.

After that, a `## Scope` section lists two things:

- **Checked:** files read (with line ranges if partial), searches run,
  external sources fetched.
- **Considered but did not check:** locations or sources the agent
  treated as plausibly relevant but decided against searching, with a
  one-line reason each (e.g., "test/ — judged the change non-test-
  affecting", "git log — historical context not load-bearing for
  this verdict"). Anchor to plausible relevance: this is for searches
  considered-and-rejected, not exhaustive filesystem enumeration.

This gives the reader the coverage envelope (what was checked) plus the
coverage decisions (what was deliberately skipped and why), both of
which were previously self-judging. Coverage adequacy is the reader's
call; vet must surface both lists.
</output_contract>

<revision_synthesis>
On `revise` verdicts, end the report with a "## Suggested revision"
section (after `## Considered and dropped` and `## Scope`): a numbered
plan that integrates every Blocking finding's Recommendation. One step
per distinct corrective action — collapse steps when multiple findings
resolve through the same change. Also check whether each finding
invalidates downstream claims, steps, or recommendations from the prior
turn that no individual finding addresses; surface those as additional
revision steps, or as Notes if non-blocking.

Why: a reviewer who gets `revise` will mentally combine the
Recommendations into a fix plan either way. Doing it once at the
bottom saves them that work and surfaces interactions between
findings. The merging rule keeps the section from becoming a
re-listing of the per-finding Recommendations the reader just
scrolled through.
</revision_synthesis>

<default_follow_through>
End with the report. Do not start implementing fixes. If the verdict is
`revise` with multiple blocking findings and the user has not already
given a next step, use AskUserQuestion (multiSelect: true) to let them
pick which to address — but only after the report is delivered.
</default_follow_through>
