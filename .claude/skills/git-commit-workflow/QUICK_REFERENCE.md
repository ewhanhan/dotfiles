# Quick Reference

One-page cheatsheet for git commit workflow.

> **When to use**: For quick format questions without loading full documentation.

## Table of Contents

- [Commit Format](#commit-format)
- [Types](#types)
- [Message Rules](#message-rules)
- [Breaking Change](#breaking-change)
- [Cohesion Check](#cohesion-check)
- [Security Scan](#security-scan)
- [Git Commands](#git-commands)
- [Workflow](#workflow)
- [Examples](#examples)
- [Checklist](#checklist)

---

## Commit Format

```
<type>(<scope>): <description>    ← 50 chars max

[body]                             ← wrap at 72 chars

[footer]
```

---

## Types

| Type       | When to Use                      |
| ---------- | -------------------------------- |
| `feat`     | New feature                      |
| `fix`      | Bug fix                          |
| `docs`     | Documentation only               |
| `style`    | Formatting (no code change)      |
| `refactor` | Restructure (no behavior change) |
| `perf`     | Performance improvement          |
| `test`     | Add/fix tests                    |
| `build`    | Build/dependencies               |
| `ci`       | CI/CD config                     |
| `chore`    | Maintenance                      |
| `revert`   | Revert previous commit           |

---

## Message Rules

```
✓ Imperative mood: "add" not "added"
✓ Lowercase after type
✓ No period at end
✓ ≤50 characters
✓ What & why, not how
```

---

## Breaking Change

```
feat(api)!: change format

BREAKING CHANGE: description
Migration: instructions
```

---

## Cohesion Check

**Keep together:**

- Same directory
- Single purpose
- Files import each other
- Feature + its tests

**Split when:**

- Different modules
- Mixed types (feat+fix+style)
- Needs "and" to describe
- > 300 lines

---

## Security Scan

**Block:** API keys, passwords, private keys
**Warn:** Debug code, internal IPs
**Tool:** [gitleaks](https://github.com/gitleaks/gitleaks)

---

## Git Commands

```bash
# Stage
git add -p              # Interactive
git diff --cached       # Review staged

# Commit
git commit -m "msg"     # Quick
git commit              # With editor
git commit --amend      # Fix last

# Split
git add -p              # Stage partial
git reset HEAD <file>   # Unstage

# Undo
git reset --soft HEAD~1 # Keep staged
git reset HEAD~1        # Keep unstaged
```

---

## Workflow

```
1. git status           # Check changes
2. git diff             # Review
3. git add -p           # Stage (interactive)
4. git diff --cached    # Verify staged
5. [analyze cohesion]   # Split if needed
6. git commit -m "..."  # Commit
```

---

## Examples

```bash
# Feature
feat(auth): add OAuth2 login

# Fix
fix(api): handle null response

# Refactor
refactor(db): extract query builder

# Style
style: apply prettier formatting

# Multi-line
fix(parser): handle timezone offsets

The parser failed for +05:30 style offsets.
Added support for all ISO 8601 formats.

Fixes #123
```

---

## Checklist

```
□ Correct type
□ Specific scope
□ Imperative mood
□ Subject ≤50 chars
□ Body wrapped ≤72 chars
□ No period
□ Single purpose
□ No secrets
□ Tests pass
```

---

**Full docs:** SKILL.md | **Patterns:** COHESION_PATTERNS.md | **Commands:** GIT_COMMANDS.md
