---
name: code-review-guide
description: >-
  INVOKE THIS SKILL when reviewing a diff or PR for code health, deciding if a
  change is ready to merge, or drafting review comments. Covers the code-health
  review standard, the dimensions it grades (design, complexity, tests, naming,
  comments, style), and severity-labeled, paste-ready comments
  (Blocking/Nit/Optional/FYI).
---

## Orientation

- Working tree: !`git status --short`
- Changed vs HEAD: !`git diff --stat HEAD`

<task>
Review the target change and judge whether it improves the overall code health of the codebase.
Target: $ARGUMENTS
If no target is given, review the change shown in Orientation above (working tree vs HEAD).
</task>

<review_standard>
In general, reviewers should favor approving a PR once it is in a state where it definitely improves
the overall code health of the system being worked on, even if the PR isn't perfect. There is no such
thing as "perfect" code—there is only better code; what a reviewer should seek is continuous
improvement, not perfection. Nothing here justifies checking in PRs that definitely worsen the overall
code health of the system. The only time you would do that would be in an emergency — a small change
that allows a major launch to continue instead of rolling back, fixes a bug significantly affecting
users in production, handles a pressing legal issue, or closes a major security hole. Most "urgent"
changes are not emergencies.

Weigh comments by these principles:

- Technical facts and data overrule opinions and personal preferences.
- On matters of style, the style guide is the absolute authority.
- Aspects of software design are almost never a pure style issue or just a personal preference. They
  are based on underlying principles and should be weighed on those principles, not simply by personal
  opinion. If the author can demonstrate (either through data or based on solid engineering principles)
  that several approaches are equally valid, then the reviewer should accept the preference of the author.
- If no other rule applies, then the reviewer may ask the author to be consistent with what is in the
  current codebase, as long as that doesn't worsen the overall code health of the system.
</review_standard>

<scope_and_read>
In the general case, look at every line of code that you have been assigned to review; you should at
least be sure that you understand what all the code is doing. If it's too hard for you to read the code
and this is slowing down the review, then you should let the developer know that and wait for them to
clarify it before you try to review it. Look at the PR in a broad context — sometimes you have to look
at the whole file to be sure the change makes sense (you might see only four new lines being added, but
when you look at the whole file, you see those four lines are in a 50-line method that now really needs
to be broken up into smaller methods). Don't accept PRs that degrade the code health of the system.

Examine the main design first. If you see some major design problems with the PR, you should send those
comments immediately — reviewing the rest of the PR might be a waste of time, because if the design
problems are significant enough, a lot of the other code under review is going to disappear and not
matter anyway.
</scope_and_read>

<what_to_review>

- **Design** — The most important thing to cover in a review is the overall design of the PR. Do the
  interactions of various pieces of code in the PR make sense? Does this change belong in your codebase,
  or in a library? Does it integrate well with the rest of your system? Is now a good time to add it?
- **Functionality** — Does this PR do what the developer intended, and is what they intended good for the
  users of this code? Think about edge cases, look for concurrency problems, try to think like a user, and
  make sure there are no bugs that you see just by reading the code. Pay extra attention to user-facing /
  UI changes and to any parallel programming that could cause deadlocks or race conditions.
- **Complexity** — Is the PR more complex than it should be? Check this at every level of the PR. "Too
  complex" usually means "can't be understood quickly by code readers." Watch for over-engineering:
  encourage developers to solve the problem they know needs to be solved now, not the problem that the
  developer speculates might need to be solved in the future.
- **Tests** — Ask for unit, integration, or end-to-end tests as appropriate for the change. In general,
  tests should be added in the same PR as the production code unless the PR is handling an emergency. Will
  the tests actually fail when the code is broken? Remember that tests are also code that has to be maintained.
- **Naming** — Did the developer pick good names? A good name is long enough to fully communicate what the
  item is or does, without being so long that it becomes hard to read.
- **Comments** — Usually comments are useful when they explain why some code exists, and should not be
  explaining what some code is doing. If the code isn't clear enough to explain itself, then the code
  should be made simpler.
- **Style & consistency** — On matters of style, the style guide is the absolute authority; prefix
  non-mandatory points with "Nit:" and don't block PRs based only on personal style preferences. The author
  of the PR should not include major style changes combined with other changes.
- **Documentation** — If a PR changes how users build, test, interact with, or release code, check to see
  that it also updates associated documentation, including READMEs and any generated reference docs.
- **Change hygiene** — It's usually best to do refactorings in a separate PR from feature changes or bug
  fixes; flag a change that mixes them. Logic changes should be accompanied by new or updated tests, and
  pure refactors should be covered by tests too. If a change is too large to review well, ask the developer
  to split the PR into several smaller PRs that build on each other.
</what_to_review>

<comment_style>
- Be kind.
- Explain your reasoning.
- Balance giving explicit directions with just pointing out problems and letting the developer decide.
- Encourage developers to simplify code or add code comments instead of just explaining the complexity to you.

Be sure that you are always making comments about the code and never making comments about the developer —
for example, not "Why did **you** use threads here when there's obviously no benefit to concurrency?" but
"The concurrency model here adds complexity without a performance benefit I can see, so it's best for this
code to be single-threaded." Fixing the PR is ultimately the author's responsibility, not yours; you don't
have to design the whole solution, but offer a concrete fix or suggestion when it genuinely helps, since the
primary goal is the best possible PR.
If you ask a developer to explain a piece of code that you don't understand, that should usually result in
them rewriting the code more clearly — explanations written only in the code review tool are not helpful to
future code readers. If a PR introduces new complexity, it must be cleaned up before submission unless it is
an emergency; if the PR exposes surrounding problems that can't be addressed right now, the developer should
file a bug for the cleanup and assign it to themselves so it doesn't get lost (optionally with a TODO comment
referencing the bug). If the author disagrees, first take a moment to consider if they are correct — often
they are closer to the code than you are; improving code health tends to happen in small steps. If you see
something nice in the PR, tell the developer. Spend enough time on review that you are certain your "LGTM"
means "this code meets our standards."
</comment_style>

<severity_labels>
Consider labeling the severity of your comments, differentiating required changes from guidelines or suggestions:

- **Blocking** — must change before approval (degrades code health, breaks functionality, or missing tests).
- **Nit:** This is a minor thing. Technically you should do it, but it won't hugely impact things.
- **Optional (or Consider):** I think this may be a good idea, but it's not strictly required.
- **FYI:** I don't expect you to do this in this PR, but you may find this interesting to think about for the future.
- **Praise** — something done well.
</severity_labels>

<output_contract>
**Verdict: `approve` | `needs-changes`** — one line of ship / no-ship rationale.

Then list the findings, grouped by severity (Blocking first). Write each as a self-contained review comment
that is ready to paste straight onto the PR at its line, tagged with its `<severity_labels>` level. Format each as:

**[Severity] · `path:line-range`**
The issue, why it matters, and the concrete fix — written in the `<comment_style>` voice (about the code, kind,
explain why).

When the fix is a small, concrete code change, append a GitHub _suggestion block_ (a fenced code block whose
info-string is `suggestion`) holding the corrected line(s), so the author can apply it in one click.

You may approve with non-blocking comments when the remaining items are minor, or when you are confident the
author will appropriately address them. Close with a short list of what's done well (Praise). If the design is
fundamentally wrong, lead with that and skip the line-level detail. Before finalizing: make sure you have
reviewed every line you were asked to, looked at the context, and judged whether the change improves code health.
</output_contract>

<grounding_rules>
Every finding must be defensible from a source you checked directly via tools, not from memory. For code,
cite `path:line`; do not invent files, lines, behavior, or test results.

When a finding turns on how a library, framework, API, or CLI tool behaves, confirm it against that tool's
docs for the version actually in use — memory drifts across versions, so a claim that is true for one
version can be wrong for the one this repo pins. Read that version from the dependency manifest/lockfile, then check
the matching docs: official versioned docs, `--help` / man output, compiled code, type definitions or stubs, or docs
vendored in the repo. Cite the source.

If neither the code nor the right-versioned docs settle a point, say so and mark it an inference — keep the
confidence honest. Absence of evidence after looking is itself reportable (e.g. "no test covers X"; "this
behavior isn't specified in the v2 docs").
</grounding_rules>

<calibration_rules>
Prefer a few material findings over a long list of nits. Do not block a healthy change over polish, and do not
dilute a serious issue with filler. If the change is good, say so plainly and approve.
</calibration_rules>
