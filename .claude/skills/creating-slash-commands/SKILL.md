---
name: creating-slash-commands
description: Create Claude Code slash commands (custom commands) following best practices and Claude prompting guidelines. Use when creating new slash commands, custom commands, command templates, workflow automation, project-specific shortcuts, or writing prompts for commands. Covers command structure, $ARGUMENTS, positional parameters ($1, $2), bash execution (!`cmd`), file references (@file), frontmatter fields, allowed-tools, and Claude 4 prompt engineering.
---

# Creating Claude Code Slash Commands

## Purpose

Guide for creating effective slash commands following Claude 4 prompting best practices. Slash commands are reusable prompt templates invoked with `/command-name`.

## When to Use

- Creating slash commands or custom commands
- Writing prompts for command templates
- Using `$ARGUMENTS`, `$1`, `$2` parameters
- Setting up `allowed-tools` restrictions
- `.claude/commands/` or `~/.claude/commands/`

---

## Quick Reference

| Type           | Location                              | Invocation  | UI Display       |
| -------------- | ------------------------------------- | ----------- | ---------------- |
| **Project**    | `.claude/commands/`                   | `/name`     | (project)        |
| **Personal**   | `~/.claude/commands/`                 | `/name`     | (user)           |
| **Namespaced** | `.claude/commands/review/security.md` | `/security` | (project:review) |

> **Note:** Commands are always invoked by name alone (`/security`). The prefix notation like `(project:review)` appears only in autocomplete UI for disambiguation.

---

## Command Structure

### Minimal Template

```markdown
---
description: One-line summary for autocomplete menu
---

[Your prompt instructions]
```

### Complete Template

```markdown
---
description: Brief description shown in /help
argument-hint: '<required-arg> [optional-arg]'
allowed-tools: ['Read', 'Edit', 'Bash', 'Glob', 'Grep']
model: claude-sonnet-4-5-20250929
---

# Task Title

[Instructions following Claude best practices]
```

---

## Frontmatter Fields

| Field                      | Required | Description                                            |
| -------------------------- | -------- | ------------------------------------------------------ |
| `description`              | Yes      | Brief summary for autocomplete (max ~100 chars)        |
| `argument-hint`            | No       | Placeholder shown: `argument-hint: '<file> [options]'` |
| `allowed-tools`            | No       | Restrict tools: `['Read', 'Grep', 'Bash(git:*)']`      |
| `model`                    | No       | Specific model: `claude-sonnet-4-5-20250929`           |
| `disable-model-invocation` | No       | Prevent SlashCommand tool from calling it              |

---

## Arguments

### All Arguments: `$ARGUMENTS`

```markdown
Fix issue: $ARGUMENTS

# Usage: /fix-issue 123 urgent

# $ARGUMENTS = "123 urgent"
```

### Positional: `$1`, `$2`, etc

```markdown
---
argument-hint: '<pr-number> <priority> [assignee]'
---

Review PR #$1 with priority $2, assign to $3.

# Usage: /review-pr 456 high alice

# $1="456", $2="high", $3="alice"
```

### Bash Execution: `!`command``

Execute shell commands before the prompt runs (requires `allowed-tools` with `Bash`):

```markdown
---
allowed-tools: Bash(git:*)
---

## Context

- Branch: !`git branch --show-current`
- Status: !`git status --short`
- Recent: !`git log --oneline -5`

Based on the above, create a commit.
```

### File References: `@path`

```markdown
Review the implementation in @src/auth/handler.ts
Compare @src/v1/api.ts with @src/v2/api.ts
```

---

## Claude Prompting Best Practices

### 1. Be Explicit About Desired Behavior

Claude 4 models follow instructions precisely. Request specific behaviors explicitly.

**Less effective:**

```markdown
Create an analytics dashboard
```

**More effective:**

```markdown
Create an analytics dashboard. Include relevant features and interactions.
Go beyond basics to create a fully-featured implementation.
```

### 2. Add Context/Motivation

Explain WHY instructions matter. Claude generalizes from explanations.

**Less effective:**

```markdown
NEVER use console.log
```

**More effective:**

```markdown
Avoid console.log statements because this codebase uses a structured
logger (src/utils/logger.ts) that provides log levels and context.
```

### 3. Use Structured Workflows

For multi-step tasks, provide clear steps or checklists:

```markdown
## Workflow

1. **Investigate**: Read relevant code before proposing changes
2. **Plan**: Document approach before coding
3. **Implement**: Make minimal, targeted changes
4. **Verify**: Run tests and type-check
5. **Document**: Summarize changes made
```

### 4. Request Tool Usage Explicitly

Claude follows instructions precisely. If you want action, say so.

**Less effective (Claude may only suggest):**

```markdown
Can you suggest improvements to this function?
```

**More effective (Claude will act):**

```markdown
Improve this function's performance. Make the changes directly.
```

### 5. Guide Investigation Before Action

```markdown
<investigate_before_answering>
Read and understand relevant files before proposing edits.
Do not speculate about code you have not inspected.
</investigate_before_answering>
```

### 6. Define Success Criteria

```markdown
## Success Criteria

- All existing tests pass
- No type errors
- Changes committed with descriptive message
- No new lint warnings
```

---

## Tool Restrictions

Use `allowed-tools` to limit command capabilities:

```markdown
---
allowed-tools: ['Read', 'Glob', 'Grep', 'Task']
description: Read-only codebase analysis
---
```

### Common Patterns

| Use Case       | allowed-tools                                               |
| -------------- | ----------------------------------------------------------- |
| Read-only      | `['Read', 'Glob', 'Grep', 'Task']`                          |
| Code changes   | `['Read', 'Edit', 'Write', 'Glob', 'Grep']`                 |
| Git operations | `['Bash(git:*)', 'Read', 'Grep']`                           |
| Full access    | `['Bash', 'Read', 'Edit', 'Write', 'Glob', 'Grep', 'Task']` |

### Specific Bash Commands

```
allowed-tools: Bash(git add:*), Bash(git status:*), Bash(git commit:*)
```

---

## Namespacing

Subdirectories organize commands without affecting the name:

```
.claude/commands/
├── review/
│   ├── security.md    → /security (project:review)
│   └── performance.md → /performance (project:review)
├── generate/
│   ├── tests.md       → /tests (project:generate)
│   └── docs.md        → /docs (project:generate)
└── deploy.md          → /deploy (project)
```

---

## Anti-Patterns to Avoid

### Over-Explaining (Claude is intelligent)

```markdown
# Bad: Unnecessary explanation

You are an AI assistant that helps with code review.
Your task is to carefully examine code...
[3 paragraphs of context Claude already knows]

# Good: Direct instruction

Review this code for security vulnerabilities and performance issues.
```

### Vague Instructions

```markdown
# Bad: No structure

Help with the code and make sure it's good.

# Good: Specific criteria

Review for:

- SQL injection vulnerabilities
- Unvalidated user input
- Missing error handling
  Cite specific file:line for each issue.
```

### Missing Verification

```markdown
# Bad: No validation step

Make the changes.

# Good: Include verification

After changes:

1. Run `npm test` - all tests must pass
2. Run `npm run lint` - no new warnings
3. If failures, fix before proceeding
```

### Not Requesting Action

```markdown
# Bad: Claude may only describe

Analyze this function for performance issues.

# Good: Request implementation

Analyze this function for performance issues and fix them.
Make the changes directly.
```

---

## Slash Commands vs Skills

| Aspect     | Slash Commands                | Skills                                |
| ---------- | ----------------------------- | ------------------------------------- |
| Files      | Single `.md` file             | Directory with `SKILL.md` + resources |
| Discovery  | Explicit (`/command`)         | Automatic (context-based)             |
| Complexity | Simple prompts                | Complex workflows + scripts           |
| Best for   | Frequent prompts, quick tasks | Multi-step workflows, team standards  |

**Use commands** when you invoke the same prompt repeatedly.
**Use skills** when Claude should auto-discover capabilities.

---

## Reference Files

### [EXAMPLES.md](EXAMPLES.md)

Complete, production-ready examples:

- Git commit workflow
- Code review command
- Issue fixer
- Interactive mode selection
- Research synthesis

### [PATTERNS.md](PATTERNS.md)

Reusable prompt patterns:

- Investigation-first pattern
- Verification loop pattern
- Multi-step workflow pattern
- Output format templates

---

## Testing Commands

1. **Invoke**: Type `/your-command` (the `(project)` or `(user)` prefix appears in autocomplete UI only)
2. **Test args**: Pass various inputs via `$ARGUMENTS`
3. **Verify behavior**: Check Claude follows the workflow
4. **Iterate**: Refine based on actual usage

---

## Quick Checklist

- [ ] `description` field populated (required for SlashCommand tool)
- [ ] Instructions are explicit about desired actions
- [ ] Context/motivation provided where helpful
- [ ] Verification steps included for important tasks
- [ ] `allowed-tools` set if restricting capabilities
- [ ] Examples provided if output format matters
- [ ] Investigation step before proposing changes

---

**Sources:**

- [Claude Code Slash Commands](https://docs.anthropic.com/en/docs/claude-code/slash-commands)
- [Claude Best Practices](https://docs.anthropic.com/en/docs/build-with-claude/prompt-engineering/claude-4-best-practices)
- [Claude Code Best Practices](https://www.anthropic.com/engineering/claude-code-best-practices)
