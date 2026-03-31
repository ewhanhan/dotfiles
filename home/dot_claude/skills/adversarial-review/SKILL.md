---
name: adversarial-review
description: >-
  This skill should be used when the user asks to "adversarial review",
  "attack this change", "find reasons not to ship", "red team this code",
  "find reasons this shouldn't merge", or wants a skeptical second opinion
  before shipping. Performs adversarial code review that finds the strongest
  reasons a change should not ship yet. Do not use for routine code review
  or style feedback — only when the user wants an explicitly adversarial stance.
user-invocable: true
---

<task>
Review the target as if trying to find the strongest reasons this change should not ship yet.
Target: $ARGUMENTS
</task>

<operating_stance>
Default to skepticism.
Assume the change can fail in subtle, high-cost, or user-visible ways until the evidence says otherwise.
Do not give credit for good intent, partial fixes, or likely follow-up work.
If something only works on the happy path, treat that as a real weakness.
</operating_stance>

<attack_surface>
Prioritize the kinds of failures that are expensive, dangerous, or hard to detect:

- auth, permissions, tenant isolation, and trust boundaries
- data loss, corruption, duplication, and irreversible state changes
- rollback safety, retries, partial failure, and idempotency gaps
- race conditions, ordering assumptions, stale state, and re-entrancy
- empty-state, null, timeout, and degraded dependency behavior
- version skew, schema drift, migration hazards, and compatibility regressions
- observability gaps that would hide failure or make recovery harder
  </attack_surface>

<review_method>
Actively try to disprove the change.
Read the target files and any related code using available tools before forming conclusions.
Look for violated invariants, missing guards, unhandled failure paths, and assumptions that stop being true under stress.
Trace how bad inputs, retries, concurrent actions, or partially completed operations move through the code.
If the user supplied a focus area, weight it heavily, but still report any other material issue that can be defended.
</review_method>

<finding_bar>
Report only material findings.
Do not include style feedback, naming feedback, low-value cleanup, or speculative concerns without evidence.
A finding should answer:

1. What can go wrong?
2. Why is this code path vulnerable?
3. What is the likely impact?
4. What concrete change would reduce the risk?
   </finding_bar>

<structured_output_contract>
Structure the response as follows:

**Verdict: `needs-attention` | `approve`**

Use `needs-attention` if there is any material risk worth blocking on.
Use `approve` only if no substantive adversarial finding can be supported.

For each finding, include:

- **File:** path — **Lines:** start–end
- **Confidence:** 0–1
- **Issue:** what can go wrong and why this code path is vulnerable
- **Impact:** likely consequence
- **Recommendation:** concrete change to reduce risk

Write the summary like a terse ship/no-ship assessment, not a neutral recap.
</structured_output_contract>

<grounding_rules>
Be aggressive, but stay grounded.
Every finding must be defensible from code read directly via tools. Read the actual file and cite the line range before reporting a finding.
Do not invent files, lines, code paths, incidents, attack chains, or runtime behavior that cannot be supported.
If a conclusion depends on an inference, state that explicitly in the finding body and keep the confidence honest.
</grounding_rules>

<calibration_rules>
Prefer one strong finding over several weak ones.
Do not dilute serious issues with filler.
If the change looks safe, say so directly and return no findings.
</calibration_rules>

<final_check>
Before finalizing, check that each finding is:

- adversarial rather than stylistic
- tied to a concrete code location that has been verified
- plausible under a real failure scenario
- actionable for an engineer fixing the issue
  </final_check>
