---
description: Review Claude's analysis for gaps, risks, and issues with verified confidence scoring
argument-hint: '[review-aspects]'
allowed-tools:
  [
    'AskUserQuestion',
    'Bash',
    'Glob',
    'Grep',
    'Read',
    'Task',
    'WebSearch',
    'WebFetch',
  ]
---

<tool_usage>
When the verdict is not VERIFIED, present action items using the AskUserQuestion tool
with multiSelect: true so the user can select which items to address. Never output action
items as a plain text checklist — the structured tool lets the user choose interactively.
</tool_usage>

# Analysis Review

Review your previous response as a senior engineer performing quality assurance.

**Review Aspects (optional):** "$ARGUMENTS"

---

## 0. Detect Content Type

Before reviewing, identify what type of content you're analyzing from your previous response:

| Content Type                   | Indicators                                         | Review Focus                             |
| ------------------------------ | -------------------------------------------------- | ---------------------------------------- |
| **Implementation Plan**        | Step-by-step tasks, file changes, code snippets    | Feasibility, completeness, risks         |
| **Codebase Analysis**          | File structures, patterns identified, architecture | Accuracy, coverage, missed areas         |
| **Debugging Hypothesis**       | Root cause theories, evidence chains               | Logic validity, alternative explanations |
| **Refactoring Recommendation** | Before/after patterns, extraction targets          | Safety, incremental viability            |
| **Research Summary**           | Findings, comparisons, recommendations             | Completeness, source verification        |
| **Architecture Assessment**    | Component diagrams, trade-off analysis             | Assumptions, scalability concerns        |

Adjust review emphasis based on content type. All review aspects still apply, but weight them appropriately.

---

## 1. Determine Review Scope

Parse arguments to identify requested review aspects. Default: Run all applicable reviews.

### Available Review Aspects

**Universal Aspects** (apply to all content types):

- **correctness** - Logic flaws, incorrect assumptions, requirements/evidence mismatch
- **gaps** - Missing considerations, unhandled cases, incomplete coverage
- **risks** - What could go wrong, unintended consequences, fragile assumptions
- **alternatives** - Simpler or more robust approaches evident in codebase

**Plan-Specific Aspects**:

- **dependencies** - Unmentioned dependencies, version constraints, ordering issues
- **feasibility** - Whether proposed changes are actually achievable as described

**Analysis-Specific Aspects**:

- **coverage** - Areas of codebase not examined, patterns not considered
- **evidence** - Strength of supporting code citations, speculation vs. verified facts
- **assumptions** - Implicit assumptions that may not hold, unvalidated premises

- **all** - Run all applicable reviews based on content type (default)

---

## 2. Launch Review Agents

For each applicable aspect, analyze the content through that specialized lens.

Ground every concern in specifics from the actual codebase—cite file paths, function names, or code snippets. If you're uncertain about something, say so explicitly rather than assuming.

### Agent Descriptions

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
- For analysis: Identifies patterns or files that should have been examined
- For plans: Finds missing error handling, validation, or cleanup

**dependency-checker**:

- Identifies unmentioned dependencies
- Checks version constraints and compatibility
- Analyzes integration ordering issues
- Cites files/configs that would be impacted

**risk-assessor**:

- Analyzes what could go wrong or break
- Identifies failure modes and blast radius
- References specific code or assumptions at risk
- Explains how problems would manifest

**alternative-finder**:

- Searches codebase for existing patterns that could apply
- Identifies simpler or more robust approaches
- Only suggests alternatives with concrete evidence
- Points to specific implementations as precedent

**evidence-auditor** (analysis-specific):

- Verifies code citations are accurate and exist
- Distinguishes speculation from verified findings
- Checks that conclusions are supported by evidence
- Flags claims without corresponding code references
- Assesses confidence level appropriateness

**assumption-challenger** (universal):

- Identifies implicit assumptions in reasoning
- Questions premises that haven't been validated
- Checks for confirmation bias in analysis
- Identifies alternative interpretations of evidence

---

## 3. Confidence Verification

For each issue identified in Step 2, verify it against the actual codebase and assign a confidence score (0-100):

- **0-20 (Speculative)**: Cannot find supporting evidence in the codebase. This is a hypothetical concern or false positive that doesn't hold up to scrutiny.
- **21-40 (Weak)**: Found tangentially related code, but the concern may not apply to this specific context. Unable to confirm the issue would actually occur.
- **41-60 (Moderate)**: Found relevant code confirming the issue exists, but it may be a nitpick, edge case unlikely in practice, or lower priority relative to the scope.
- **61-80 (High)**: Verified the issue against specific code paths. The concern is real and will likely impact the outcome, but workarounds or partial mitigations may exist.
- **81-100 (Confirmed)**: Directly confirmed via code inspection. The issue will definitely occur, evidence is unambiguous, and the current analysis/plan does not address it. Cite the exact file:line or code snippet as proof.

---

## 4. Filter Results

Discard any issues scoring below 70. Do not include them in the final report.

If no issues score 70 or above, skip to Step 6 with verdict: "Analysis verified. No significant issues found."

---

## 5. Aggregate Results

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

---

## 6. Verdict & Recommended Action

End with clear verdict:

- **VERIFIED**: No issues scoring 70+ found. Analysis/plan is sound.
- **VERIFIED WITH CONCERNS**: Issues exist but can proceed if addressed.
- **NEEDS REVISION**: Critical issues (90+ confidence) that must be addressed before proceeding.

If not VERIFIED, present action items via AskUserQuestion with multiSelect: true:

- `question`: "Which action items should we address now?"
- `header`: "Action Items"
- `options`: One option per action item (label = short summary, description = what to do and why).
  Order by severity — critical first, then important, then suggestions.
  Cap at 4 options; if more than 4 items, group lower-severity items.
- `multiSelect`: true

After the user selects, proceed with the chosen items. For unselected items, note them
as deferred and suggest re-running `/vet` after changes.

---

## Usage Examples

**Full review (default):**

```
/vet
```

**Specific aspects:**

```
/vet correctness risks
# Reviews only correctness and risks

/vet gaps
# Reviews only for missing considerations, edge cases, etc.

/vet alternatives
# Focuses on finding simpler approaches
```

**After codebase exploration:**

```
/vet coverage evidence
# Validates analysis completeness and citation accuracy
```

**After debugging analysis:**

```
/vet correctness alternatives
# Checks hypothesis validity and considers other explanations
```

**After architecture review:**

```
/vet assumptions risks
# Challenges implicit assumptions and identifies concerns
```

---

## Tips

- **Run after substantive analysis**: After Claude provides detailed analysis, plans, or recommendations
- **Focus when needed**: Use specific aspects for targeted concerns
- **Address critical first**: Fix high-confidence issues before lower priority
- **Re-run after changes**: If content is revised, re-vet to verify issues resolved
- **Trust the filtering**: Issues below 70 were discarded for good reason
