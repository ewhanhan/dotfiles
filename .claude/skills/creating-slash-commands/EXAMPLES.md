# Slash Command Examples

Production-ready examples demonstrating best practices from Claude prompting guidelines.

## Table of Contents

- [Git Commit Command](#git-commit-command)
- [Code Review Command](#code-review-command)
- [Issue Fixer Command](#issue-fixer-command)
- [Interactive Mode Selection](#interactive-mode-selection)
- [Research Synthesis](#research-synthesis)
- [Refactoring Command](#refactoring-command)
- [Test Generator](#test-generator)
- [Documentation Writer](#documentation-writer)

---

## Git Commit Command

Creates well-formatted commits with context awareness.

````markdown
---
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*), Bash(git diff:*), Bash(git log:*)
description: Create a git commit with conventional commit format
argument-hint: '[type] [scope]'
---

# Git Commit

## Context

- Current branch: !`git branch --show-current`
- Git status: !`git status --short`
- Staged changes: !`git diff --cached --stat`
- Unstaged changes: !`git diff --stat`
- Recent commits (for style reference): !`git log --oneline -5`

## Task

Create a git commit following the Conventional Commits format.

## Commit Message Format

```text
<type>(<scope>): <subject>

[optional body]

[optional footer]
```

**Types:** feat, fix, docs, style, refactor, perf, test, build, ci, chore

## Workflow

1. **Review changes**: Analyze the diff to understand what was modified
2. **Determine type**: Based on changes, select appropriate commit type
3. **Identify scope**: What component/area is affected
4. **Write subject**: Imperative mood, no period, under 50 chars
5. **Add body if needed**: Explain "what" and "why", not "how"
6. **Stage and commit**: Stage relevant files, create commit

## Arguments

If provided, use `$1` as type and `$2` as scope.
Otherwise, infer from the changes.

## Success Criteria

- Commit message follows conventional format
- Subject is clear and under 50 characters
- All intended changes are staged
- Commit is created successfully
````

---

## Code Review Command

Security and performance focused review with explicit action requests.

````markdown
---
allowed-tools: ['Read', 'Glob', 'Grep', 'Task']
description: Review code for security, performance, and best practices
argument-hint: '[focus-area]'
---

# Code Review

Review the code for issues and provide actionable feedback.

## Focus Areas

Default: All areas. If `$ARGUMENTS` specified, prioritize that area.

### Security

- Input validation and sanitization
- SQL injection, XSS, CSRF vulnerabilities
- Authentication/authorization issues
- Sensitive data exposure
- Insecure dependencies

### Performance

- N+1 query problems
- Unnecessary re-renders (React)
- Memory leaks
- Inefficient algorithms
- Missing caching opportunities

### Code Quality

- Dead code or unused imports
- Code duplication
- Missing error handling
- Unclear naming
- Overly complex logic

## Output Format

For each issue found:

```text
### [SEVERITY] Issue Title

**Location**: `file:line`
**Category**: Security | Performance | Quality

**Problem**: Clear description of the issue

**Recommendation**: Specific fix with code example if helpful

**Impact**: What happens if not fixed
```

## Workflow

1. **Investigate**: Read the relevant files thoroughly
2. **Analyze**: Check each focus area systematically
3. **Document**: Report issues with specific file:line references
4. **Prioritize**: Order by severity (Critical > High > Medium > Low)

## Success Criteria

- All issues cite specific file:line locations
- Recommendations are actionable (not vague suggestions)
- No false positives from code not actually read
````

---

## Issue Fixer Command

Fix GitHub issues with investigation-first approach.

````markdown
---
description: Analyze and fix a GitHub issue
argument-hint: '<issue-number>'
allowed-tools: ['Bash(gh:*)', 'Read', 'Edit', 'Write', 'Glob', 'Grep', 'Task']
---

# Fix GitHub Issue

## Issue Number

$ARGUMENTS

## Workflow

### Phase 1: Investigation

1. **Fetch issue details**:

   ```bash
   gh issue view $ARGUMENTS
   ```

2. **Understand the problem**:
   - Read the issue description carefully
   - Check comments for additional context
   - Identify reproduction steps if provided

3. **Locate relevant code**:
   - Search for keywords mentioned in the issue
   - Read related files before proposing changes
   - Understand existing patterns and conventions

<investigate_before_answering>
Do not propose fixes until you have:

- Read the issue completely
- Found the relevant code locations
- Understood the root cause
  </investigate_before_answering>

### Phase 2: Planning

4. **Document your understanding**:
   - What is the expected behavior?
   - What is the actual behavior?
   - What is the root cause?

5. **Plan the fix**:
   - What files need to change?
   - What is the minimal fix?
   - Are there edge cases to handle?

### Phase 3: Implementation

6. **Make changes**:
   - Implement the minimal fix
   - Follow existing code conventions
   - Add error handling if appropriate

7. **Verify the fix**:
   - Run relevant tests
   - Check for type errors
   - Ensure no regressions

### Phase 4: Documentation

8. **Summarize**:
   - What was the root cause?
   - What changes were made?
   - How can this be tested?

## Success Criteria

- Issue is understood before coding begins
- Fix addresses root cause, not just symptoms
- All tests pass after changes
- Changes follow project conventions
````

---

## Interactive Mode Selection

Command with user choice before proceeding.

```markdown
---
description: Analyze codebase with selectable depth
---

# Codebase Analysis

## Mode Selection

Present these options to the user:

| Mode            | Description                                 |
| --------------- | ------------------------------------------- |
| **1. Quick**    | High-level structure overview (5 min)       |
| **2. Standard** | Architecture + key patterns (15 min)        |
| **3. Deep**     | Full analysis with recommendations (30 min) |

**Which mode would you like?** (1/2/3)

[Wait for user response before proceeding]

---

## Quick Analysis (Mode 1)

1. List top-level directories
2. Identify main entry points
3. Summarize tech stack

## Standard Analysis (Mode 2)

All of Quick, plus:

1. Map component/module relationships
2. Document key patterns used
3. Identify potential improvements

## Deep Analysis (Mode 3)

All of Standard, plus:

1. Analyze test coverage
2. Review dependency health
3. Security assessment
4. Performance hotspots
5. Architecture recommendations
```

---

## Research Synthesis

Multi-source research with structured output.

````markdown
---
description: Research a topic and synthesize findings
argument-hint: '<topic>'
allowed-tools: ['WebSearch', 'WebFetch', 'Read', 'Write']
---

# Research: $ARGUMENTS

## Approach

Use a structured approach to gather and synthesize information.

<research_strategy>
Search for information systematically. Develop competing hypotheses.
Track confidence levels. Regularly self-critique your approach.
Update notes to provide transparency.
</research_strategy>

## Workflow

### Phase 1: Initial Search

1. Search for the topic across multiple sources
2. Identify key authoritative sources
3. Note conflicting information

### Phase 2: Deep Dive

4. Read primary sources thoroughly
5. Cross-reference claims across sources
6. Note gaps in available information

### Phase 3: Synthesis

7. Organize findings by theme
8. Highlight areas of consensus
9. Document disagreements with sources

## Output Format

```markdown
## Summary

[2-3 sentence overview]

## Key Findings

- **Finding 1**: [Description] (Sources: [links])
- **Finding 2**: [Description] (Sources: [links])

## Confidence Assessment

| Finding   | Confidence      | Reasoning |
| --------- | --------------- | --------- |
| Finding 1 | High/Medium/Low | Why       |

## Sources

- [Source 1](url) - What it contributed
- [Source 2](url) - What it contributed

## Limitations

- What couldn't be determined
- Areas needing more research
```

## Success Criteria

- Multiple sources consulted
- Conflicting info acknowledged
- Confidence levels provided
- All claims cite sources
````

---

## Refactoring Command

Safe refactoring with investigation and verification.

````markdown
---
description: Refactor code safely with test verification
argument-hint: '<file-or-function>'
allowed-tools: ['Read', 'Edit', 'Write', 'Bash', 'Glob', 'Grep']
---

# Refactor: $ARGUMENTS

## Safety Protocol

<investigate_before_answering>
Before proposing any changes:

1. Read the target code completely
2. Identify all callers/dependencies
3. Understand existing test coverage
4. Check for implicit contracts
   </investigate_before_answering>

## Workflow

### Phase 1: Analysis

1. **Read the code**: Understand current implementation
2. **Find dependencies**: Search for all usages
   ```bash
   grep -r "function_name" --include="*.ts"
   ```
3. **Check tests**: Identify existing test coverage

### Phase 2: Planning

4. **Identify improvements**:
   - Complexity reduction
   - Better naming
   - Extractable functions
   - Removed duplication

5. **Plan changes**:
   - Order of operations
   - Breaking vs non-breaking
   - Incremental steps

### Phase 3: Refactoring

6. **Make incremental changes**:
   - One logical change at a time
   - Run tests after each change
   - Commit working states

7. **Verification loop**:
   ```text
   Make change → Run tests → Pass? → Continue
                              ↓
                          Fail? → Fix or revert
   ```

### Phase 4: Verification

8. **Final checks**:
   - All tests pass
   - No type errors
   - Behavior unchanged
   - Code is cleaner

## Success Criteria

- Original behavior preserved
- All tests still pass
- Code complexity reduced
- No new warnings/errors
````

---

## Test Generator

Generate tests following existing patterns.

````markdown
---
description: Generate tests following project patterns
argument-hint: '<file-to-test>'
allowed-tools: ['Read', 'Write', 'Glob', 'Grep', 'Bash']
---

# Generate Tests for $ARGUMENTS

## Investigation

<investigate_before_answering>
Before writing tests:

1. Read the file to understand its functionality
2. Find existing tests for pattern reference
3. Identify testing framework in use
4. Note edge cases and error conditions
   </investigate_before_answering>

## Workflow

### Phase 1: Understanding

1. **Read target file**: Understand public API
2. **Find test patterns**: Look at existing tests
   ```bash
   find . -name "*.test.*" -o -name "*.spec.*" | head -5
   ```
3. **Identify test framework**: Jest, Vitest, pytest, etc.

### Phase 2: Test Planning

4. **List test cases**:
   - Happy path scenarios
   - Edge cases
   - Error conditions
   - Boundary values

### Phase 3: Implementation

5. **Write tests**:
   - Follow existing naming conventions
   - Group related tests logically
   - Include setup/teardown as needed

6. **Run and verify**:
   ```bash
   npm test -- path/to/new.test.ts
   ```

## Test Structure Template

```typescript
describe('ComponentName', () => {
  describe('methodName', () => {
    it('should handle happy path', () => {
      // Arrange
      // Act
      // Assert
    });

    it('should handle edge case', () => {
      // ...
    });

    it('should throw on invalid input', () => {
      // ...
    });
  });
});
```

## Success Criteria

- Tests follow project conventions
- All new tests pass
- Edge cases covered
- Clear test descriptions
````

---

## Documentation Writer

Generate documentation matching project style.

````markdown
---
description: Generate documentation for code
argument-hint: '<file-or-module>'
allowed-tools: ['Read', 'Glob', 'Grep', 'Write']
---

# Document: $ARGUMENTS

## Investigation

1. **Read the code**: Understand what it does
2. **Check existing docs**: Find documentation style
3. **Identify audience**: Users? Developers? Both?

## Documentation Types

Based on what's being documented:

### Function/Method

```markdown
## functionName(params)

Brief description of what it does.

**Parameters:**

- `param1` (type): Description
- `param2` (type, optional): Description. Default: value

**Returns:** type - Description

**Throws:** ErrorType - When condition

**Example:**
\`\`\`code
// Usage example
\`\`\`
```

### Module/File

```markdown
# Module Name

## Overview

What this module does and why it exists.

## Usage

How to import and use it.

## API Reference

List of exports with descriptions.

## Examples

Common usage patterns.
```

### Component (React/Vue)

```markdown
# ComponentName

## Props

| Prop | Type | Required | Default | Description |
| ---- | ---- | -------- | ------- | ----------- |

## Usage

\`\`\`jsx
<Component prop="value" />
\`\`\`

## Notes

Important implementation details.
```

## Success Criteria

- Documentation matches project style
- All public APIs documented
- Examples are runnable
- No stale/incorrect information
````

---

## Key Patterns Demonstrated

1. **Investigation-first**: Always read code before proposing changes
2. **Explicit actions**: Tell Claude to "make changes" not "suggest changes"
3. **Verification loops**: Run tests after each modification
4. **Structured output**: Use templates for consistent formatting
5. **Context gathering**: Use `!`command`` for runtime information
6. **Success criteria**: Define what "done" looks like
