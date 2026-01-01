# Slash Command Patterns

Reusable patterns for writing effective slash commands following Claude best practices.

## Table of Contents

- [Investigation-First Pattern](#investigation-first-pattern)
- [Verification Loop Pattern](#verification-loop-pattern)
- [Workflow Checklist Pattern](#workflow-checklist-pattern)
- [Interactive Selection Pattern](#interactive-selection-pattern)
- [Output Format Pattern](#output-format-pattern)
- [Context Gathering Pattern](#context-gathering-pattern)
- [Tool Restriction Patterns](#tool-restriction-patterns)
- [Error Handling Pattern](#error-handling-pattern)

---

## Investigation-First Pattern

**Use when:** Claude needs to understand code before making changes.

**Problem:** Claude follows instructions precisely. Without explicit investigation steps, it may propose changes without reading the code.

**Pattern:**

```markdown
<investigate_before_answering>
Before proposing any changes:

1. Read the relevant files completely
2. Understand existing patterns and conventions
3. Identify all callers/dependencies
4. Only then propose a solution
   </investigate_before_answering>

## Workflow

### Phase 1: Investigation

1. Search for relevant code
2. Read files thoroughly
3. Document understanding

### Phase 2: Action

4. Plan changes based on investigation
5. Implement changes
6. Verify behavior preserved
```

**Why it works:** The XML tags signal importance. The phased workflow prevents jumping to implementation.

---

## Verification Loop Pattern

**Use when:** Changes must be validated before continuing.

**Problem:** Without explicit verification, Claude may continue after failures.

**Pattern:**

```markdown
## Verification Protocol

After each change:

1. Run tests: `npm test`
2. Check types: `npm run typecheck`
3. Lint: `npm run lint`

Change → Verify → Pass? → Continue
↓
Fail? → Fix before proceeding
```

**Do not proceed to the next step if verification fails.**
Fix the issue first, then re-verify.

**Variations:**

```markdown
## Strict Verification

<verification_required>
After EVERY code change:

1. Run `npm test` - ALL tests must pass
2. Run `npm run typecheck` - ZERO errors allowed
3. If either fails, fix before making more changes
   </verification_required>
```

---

## Workflow Checklist Pattern

**Use when:** Complex multi-step tasks need tracking.

**Problem:** Long tasks may skip steps or lose track of progress.

**Pattern:**

```markdown
## Workflow

Copy this checklist and track progress:
```

Progress:

- [ ] Step 1: Investigate the issue
- [ ] Step 2: Document understanding
- [ ] Step 3: Plan the solution
- [ ] Step 4: Implement changes
- [ ] Step 5: Verify with tests
- [ ] Step 6: Document changes

```

### Step 1: Investigate
[Detailed instructions for step 1]

### Step 2: Document Understanding
[Detailed instructions for step 2]

[... continue for all steps ...]
```

**Why it works:** Claude can copy the checklist and check items as completed, maintaining state across long tasks.

---

## Interactive Selection Pattern

**Use when:** User should choose between approaches before Claude acts.

**Problem:** Without interaction, Claude picks one approach without user input.

**Pattern:**

```markdown
## Mode Selection

Present these options to the user before proceeding:

| Mode            | Description                     | Duration |
| --------------- | ------------------------------- | -------- |
| **1. Quick**    | High-level overview             | ~5 min   |
| **2. Standard** | Full analysis                   | ~15 min  |
| **3. Deep**     | Comprehensive + recommendations | ~30 min  |

**Which mode would you like?** (1/2/3)

[STOP and wait for user response before continuing]

---

## Mode 1: Quick Analysis

[Instructions for mode 1]

## Mode 2: Standard Analysis

[Instructions for mode 2]

## Mode 3: Deep Analysis

[Instructions for mode 3]
```

**With default recommendation:**

```markdown
**Recommendation:** Mode 2 (Standard) covers most use cases well.

Choose a mode (1/2/3), or press Enter for recommended:
```

---

## Output Format Pattern

**Use when:** Output needs consistent structure.

**Problem:** Without templates, output varies between invocations.

**Pattern:**

````markdown
## Output Format

Structure your response as:

```markdown
## Summary

[1-2 sentence overview]

## Findings

| Item | Status | Details |
| ---- | ------ | ------- |
| ...  | ...    | ...     |

## Recommendations

1. [Priority 1]: Action with rationale
2. [Priority 2]: Action with rationale

## Next Steps

- [ ] Actionable item 1
- [ ] Actionable item 2
```
````

Use exactly this structure. Do not add extra sections.

**With examples (for format-sensitive output):**

````markdown
## Commit Message Format

**Structure:**

```text
<type>(<scope>): <subject>

<body>
```

**Example:**

```text
feat(auth): add JWT token refresh

Implement automatic token refresh when access token
expires within 5 minutes of the next request.
```

**Types:** feat, fix, docs, style, refactor, perf, test, chore
````

---

## Context Gathering Pattern

**Use when:** Runtime information is needed before execution.

**Problem:** Static prompts can't access current state.

**Pattern:**

```markdown
---
allowed-tools: Bash(git:*), Bash(npm:*)
---

## Current Context

Gather this information before proceeding:

- **Git Branch**: !`git branch --show-current`
- **Git Status**: !`git status --short`
- **Recent Commits**: !`git log --oneline -5`
- **Package Version**: !`node -p "require('./package.json').version"`

## Task

Based on the context above, [your instructions]...
```

**File-based context:**

```markdown
## Context Files

Review these files first:

@.claude/CLAUDE.md - Project conventions
@package.json - Dependencies
@tsconfig.json - TypeScript config

Based on the project setup, [your instructions]...
```

---

## Tool Restriction Patterns

**Use when:** Limiting what the command can do.

### Read-Only Analysis

```markdown
---
allowed-tools: ['Read', 'Glob', 'Grep', 'Task']
description: Analyze codebase without modifications
---

This is a read-only analysis. Do not make any changes.
```

### Git-Only Operations

```markdown
---
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*), Bash(git diff:*)
description: Git operations only
---

Only perform git operations. Do not modify files directly.
```

### Specific Tool Combinations

```markdown
---
allowed-tools: ['Read', 'Edit', 'Bash(npm test:*)']
description: Code changes with test verification
---

You can read files, edit code, and run tests.
Do not run other bash commands.
```

---

## Error Handling Pattern

**Use when:** Claude should handle failures gracefully.

**Problem:** Without guidance, Claude may retry indefinitely or give up too quickly.

**Pattern:**

```markdown
## Error Handling

If you encounter an error:

1. **Diagnose**: Read the full error message
2. **Investigate**: Check relevant code/config
3. **Attempt fix**: Make ONE targeted change
4. **Verify**: Run the failing command again
5. **Escalate**: If 3 attempts fail, report findings and ask user

<error_policy>

- Do not retry the same fix more than once
- Document what you tried and what happened
- After 3 failed attempts, present options to user
  </error_policy>

## On Success

Report:

- What the issue was
- What fixed it
- Any preventive measures
```

---

## Combining Patterns

Complex commands often combine multiple patterns:

```markdown
---
allowed-tools: ['Read', 'Edit', 'Bash', 'Glob', 'Grep']
description: Refactor code with full verification
---

# Refactoring Task

## Context

- Target file: $ARGUMENTS
- Tests: !`npm test -- --listTests 2>/dev/null | head -5`

Read the target file before proceeding.

<investigate_before_answering>
Read and understand the target code before proposing changes.
</investigate_before_answering>

## Workflow
```

Progress:

- [ ] Investigate target code
- [ ] Identify dependencies
- [ ] Plan refactoring
- [ ] Implement changes
- [ ] Verify tests pass

````

### Step 1: Investigation
[...]

## Verification Protocol

After each change:
1. `npm test` - must pass
2. `npm run typecheck` - no errors

## Output Format

```markdown
## Changes Made
- [File]: [Change description]

## Tests
- Passed: X
- Failed: 0

## Notes
[Any important observations]
```

## Error Handling

If tests fail:

1. Diagnose the failure
2. Fix the issue
3. Re-run verification
4. If stuck after 3 attempts, report status

```

---

## Pattern Selection Guide

| Situation | Pattern(s) to Use |
|-----------|-------------------|
| Code changes | Investigation-First + Verification Loop |
| Long workflows | Workflow Checklist |
| User choices | Interactive Selection |
| Reports/analysis | Output Format |
| Git operations | Context Gathering + Tool Restriction |
| Fragile operations | Error Handling + Verification Loop |
| Read-only tasks | Tool Restriction (read-only) |
```
````
