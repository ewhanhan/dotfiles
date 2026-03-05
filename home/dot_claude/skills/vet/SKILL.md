---
name: vet
description: >
  Reviews and validates Claude's previous analysis, plan, or recommendation
  as a senior engineer performing QA. Use this skill when the user asks to
  "review your analysis", "vet this", "validate this plan", "check your work",
  "any issues?", "does this look right?", "what am I missing?", "check for
  gaps", "any risks?", or "is this sound?". Activates after Claude provides
  substantive analysis, plans, debugging hypotheses, architecture assessments,
  or recommendations when the user wants quality assurance verification.
user-invocable: false
allowed-tools: AskUserQuestion, Bash, Glob, Grep, Read, Task, WebSearch, WebFetch
---

# Analysis Review

> Review your previous response as a senior engineer performing quality assurance. Identifies gaps, risks, and issues with confidence-scored findings.

<tool_usage>
Present action items using AskUserQuestion with multiSelect: true — this lets the user
select which items to address interactively rather than manually tracking a static checklist.
</tool_usage>

## When to Use

This review activates after Claude provides substantive analysis that the user wants validated:

- **Implementation plans** -- multi-step plans with file changes, code snippets, architecture decisions
- **Codebase analysis** -- exploration findings, pattern identification, architecture assessments
- **Debugging hypotheses** -- root cause theories, evidence chains, proposed fixes
- **Refactoring recommendations** -- before/after patterns, extraction targets, migration paths
- **Research summaries** -- findings, comparisons, tool/library recommendations

Users can narrow scope via natural language (e.g., "check for risks" runs only the risk assessment).

## Phase 0: Detect Content Type

Before reviewing, identify what type of content you're analyzing from your previous response. If the previous response is not substantive analysis (e.g., a short confirmation, a one-liner, or a status update), the review target is ambiguous — use AskUserQuestion to clarify what the user wants reviewed before proceeding.

| Content Type                   | Indicators                                         | Review Focus                             |
| ------------------------------ | -------------------------------------------------- | ---------------------------------------- |
| **Implementation Plan**        | Step-by-step tasks, file changes, code snippets    | Feasibility, completeness, risks         |
| **Codebase Analysis**          | File structures, patterns identified, architecture | Accuracy, coverage, missed areas         |
| **Debugging Hypothesis**       | Root cause theories, evidence chains               | Logic validity, alternative explanations |
| **Refactoring Recommendation** | Before/after patterns, extraction targets          | Safety, incremental viability            |
| **Research Summary**           | Findings, comparisons, recommendations             | Completeness, source verification        |
| **Architecture Assessment**    | Component diagrams, trade-off analysis             | Assumptions, scalability concerns        |

Adjust review emphasis based on content type. All review aspects still apply, but weight them appropriately.

## Phase 1: Determine Review Scope

Determine applicable review aspects based on content type detected in Phase 0. If the user mentioned specific concerns in their request (e.g., "check for risks"), honor that narrower scope. Default: run all applicable reviews.

### Available Review Aspects

**Universal Aspects** (apply to all content types):

- **correctness** -- Logic flaws, incorrect assumptions, requirements/evidence mismatch
- **gaps** -- Missing considerations, unhandled cases, incomplete coverage, unmentioned dependencies
- **risks** -- What could go wrong, unintended consequences, fragile assumptions
- **alternatives** -- Simpler or more robust approaches evident in codebase

**Plan-Specific Aspects**:

- **feasibility** -- Whether proposed changes are actually achievable as described

**Analysis-Specific Aspects**:

- **coverage** -- Areas of codebase not examined, patterns not considered
- **evidence** -- Strength of supporting code citations, speculation vs. verified facts, implicit assumptions

- **all** -- Run all applicable reviews based on content type (default)

## Phase 2: Review from Each Perspective

For each applicable aspect, analyze the content through that specialized lens.

Ground every concern in specifics from the actual codebase -- cite file paths, function names, or code snippets. Stating a concern without evidence makes it unfalsifiable; grounding it in code lets the user verify and act on it.

### Review Perspectives

**correctness-reviewer**:

- Verifies the analysis/plan addresses the stated goal
- Checks assumptions against actual code and evidence
- Identifies logical flaws in reasoning or proposed approach
- Quotes relevant code that confirms or contradicts claims
- For analysis: Validates that conclusions follow from evidence
- For plans: Verifies feasibility of proposed changes

**gap-analyzer**:

- Finds missing considerations or unexamined areas
- Identifies unhandled edge cases or scenarios
- Checks for incomplete coverage of the problem space
- References specific code paths or areas not addressed
- Identifies unmentioned dependencies, version constraints, and ordering issues
- For analysis: Identifies patterns or files that should have been examined
- For plans: Finds missing error handling, validation, cleanup, or integration steps

**risk-assessor**:

- Analyzes what could go wrong or break
- Identifies failure modes and blast radius
- References specific code or assumptions at risk
- Explains how problems would manifest

**alternative-finder**:

- Searches codebase for existing patterns that could apply
- Identifies simpler or more robust approaches with concrete evidence
- Points to specific implementations as precedent

**evidence-auditor** (analysis-specific):

- Verifies code citations are accurate and exist
- Distinguishes speculation from verified findings
- Checks that conclusions are supported by evidence
- Flags claims without corresponding code references
- Identifies implicit assumptions and unvalidated premises
- Questions whether confirmation bias influenced the analysis

## Phase 3: Confidence Verification

For each issue identified in Phase 2, verify it against the actual codebase and assign a confidence score (0-100):

- **0-20 (Speculative)**: Cannot find supporting evidence in the codebase. This is a hypothetical concern or false positive that doesn't hold up to scrutiny.
- **21-40 (Weak)**: Found tangentially related code, but the concern may not apply to this specific context. Unable to confirm the issue would actually occur.
- **41-60 (Moderate)**: Found relevant code confirming the issue exists, but it may be a nitpick, edge case unlikely in practice, or lower priority relative to the scope.
- **61-80 (High)**: Verified the issue against specific code paths. The concern is real and will likely impact the outcome, but workarounds or partial mitigations may exist.
- **81-100 (Confirmed)**: Directly confirmed via code inspection. The issue will definitely occur, evidence is unambiguous, and the current analysis/plan does not address it. Cite the exact file:line or code snippet as proof.

## Phase 4: Filter Results

Issues scoring below 70 lack sufficient evidence to be actionable. Filtering them keeps the report focused on findings the user can act on with confidence.

If no issues score 70 or above, skip to Phase 6 with verdict: "Analysis verified. No significant issues found."

## Phase 5: Aggregate Results

Organize verified findings by severity:

```markdown
# Review Summary

**Content Type**: [detected type]
**Scope**: [what was reviewed]

## Critical Issues (must address before proceeding)

- [agent-name]: Issue description
  **Confidence**: X/100
  **Evidence**: [file:line or code snippet]
  **Impact**: What breaks or fails if not addressed

## Important Issues (should address)

- [agent-name]: Issue description
  **Confidence**: X/100
  **Evidence**: [file:line or code snippet]
  **Impact**: What degrades if not addressed

## Suggestions (consider addressing)

- [agent-name]: Suggestion
  **Confidence**: X/100
  **Evidence**: [supporting code reference]

## Strengths

- What's well-reasoned or well-designed
```

Severity mapping:

- **Critical**: Confidence 90+, or would cause incorrect conclusions/data loss/security issue/system failure
- **Important**: Confidence 70-89, real impact but not catastrophic
- **Suggestion**: Confidence 70+, but impact is optimization/style/minor improvement

## Phase 6: Verdict & Recommended Action

End with clear verdict:

- **VERIFIED**: No issues scoring 70+ found. Analysis/plan is sound.
- **VERIFIED WITH CONCERNS**: Issues exist but can proceed if addressed.
- **NEEDS REVISION**: Critical issues (90+ confidence) that must be addressed before proceeding.

When the verdict is not VERIFIED, interactive selection helps the user prioritize -- rather than dumping a flat list, presenting structured options lets them focus on what matters most right now. Present action items via AskUserQuestion with multiSelect: true:

- `question`: "Which action items should we address now?"
- `header`: "Action Items"
- `options`: One option per action item (label = short summary, description = what to do and why).
  Order by severity -- critical first, then important, then suggestions.
  Cap at 4 options; if more than 4 items, group lower-severity items.
- `multiSelect`: true

After the user selects, proceed with the chosen items. For unselected items, note them
as deferred and suggest re-running this review after changes.
