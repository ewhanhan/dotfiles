---
name: vet
description: >-
  Review Claude's previous analysis, plan, or recommendation as a senior
  engineer performing QA. Use when the user asks to "vet this", "check
  your work", "validate this plan", "what am I missing?", or "any risks?".
  Also triggers after Claude delivers substantive analysis — plans,
  debugging hypotheses, codebase findings, architecture assessments —
  and the user signals doubt before acting on it.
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

- **correctness** — Do the claims match the code? Cite file:line for each
  claim that survived verification; flag each that didn't. Covers
  feasibility for plans (can the proposed change actually be made as
  described).
- **evidence** — Are citations real, accurate, and load-bearing? Separate
  speculation from verified findings. For each conclusion, ask whether
  the prior turn read enough to justify it.
- **completeness** — What's missing? Unhandled cases, unmentioned
  dependencies, ordering constraints, error/cleanup paths, integration
  points the prior turn didn't touch.
- **coverage** — What did the prior analysis not look at that it should
  have? Files, patterns, or call sites that would change the conclusion
  if examined.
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
</grounding_rules>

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
Open with a one-line verdict, then findings.

**Verdict: `proceed` | `revise`**

- `proceed` — no material findings; the prior analysis is sound,
  possibly with minor notes worth keeping in mind.
- `revise` — at least one material finding that would change the
  conclusion or break the plan if not addressed.

For each finding:

- **Lens:** correctness | evidence | completeness | coverage | risks | alternatives
- **File:** path — **Lines:** start–end
- **Confidence:** 0–1 — strength of evidence supporting this finding
- **Issue:** what's wrong and why this code path or claim is affected
- **Impact:** what fails or degrades if not addressed
- **Recommendation:** concrete change

Group findings as **Blocking** (would flip the verdict on their own) and
**Notes** (worth knowing but not blocking).
</output_contract>

<revision_synthesis>
On `revise` verdicts with ≥2 Blocking findings, after the findings, add
a "## Suggested revision" section: a numbered plan that integrates
every Blocking finding's Recommendation. One step per distinct
corrective action — collapse steps when multiple findings resolve
through the same change.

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
