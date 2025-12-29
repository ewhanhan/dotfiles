---
name: git-commit-workflow
description: Intelligent git commit workflow with conventional format validation, cohesion analysis, security scanning, and quality assurance. Activates for git commits, staging, conventional commits, commit messages, commit quality, git workflow, commit splitting, cohesion analysis, security scanning, and code quality checks. Supports interactive mode, quick commits, and split commits.
---

# Git Commit Workflow

## Purpose

Provide intelligent assistance for creating high-quality, well-structured git commits with proper conventional commit formatting, change cohesion analysis, security scanning, and quality assurance.

## When to Use

Automatically activates when:

- Committing changes (`git commit`)
- Staging files (`git add`)
- Discussing commit messages or commit quality
- Splitting or organizing commits
- Reviewing staged changes
- Checking commit conventions

---

## Workflow Modes

### Mode Selection

| Condition                              | Mode         | Action                            |
| -------------------------------------- | ------------ | --------------------------------- |
| Single file, single purpose, <50 lines | Quick Commit | Generate message, commit          |
| Multiple files, cohesion uncertain     | Interactive  | Analyze, suggest, confirm         |
| Cohesion analysis returns LOW          | Split Commit | Group changes, sequential commits |
| User requests analysis                 | Interactive  | Full analysis workflow            |
| User provides commit message           | Quick Commit | Validate format, commit           |

### 1. Interactive Mode (Default)

Full analysis and guided commit creation:

1. Analyze staged changes
2. Detect commit type and scope
3. Check for breaking changes
4. Run cohesion analysis
5. Run security scan
6. Generate commit message
7. Execute commit

### 2. Quick Commit Mode

Fast path for simple, cohesive changes:

1. Validate staged changes exist
2. Generate conventional commit message
3. Execute commit

### 3. Split Commit Mode

For changes that should be multiple commits:

1. Identify logical groupings by type/scope
2. Determine staging order (style → fix → feat)
3. For each group:
   - Stage relevant files
   - Generate message
   - Execute commit

See [GIT_COMMANDS.md](GIT_COMMANDS.md) for splitting techniques.

---

## Pre-Commit Verification

Before any commit workflow, verify the staging area state:

```bash
git diff --cached --name-only    # What's already staged?
git status                        # Full working tree state
```

If files are already staged that aren't part of your intended commit:

1. Unstage them: `git restore --staged <file>`
2. Or include them in cohesion analysis

**Never assume the staging area is empty.**

---

## Conventional Commit Format

### Structure

```
<type>(<scope>): <description>

[optional body]

[optional footer(s)]
```

### Types

| Type       | Use When                             |
| ---------- | ------------------------------------ |
| `feat`     | New feature or capability            |
| `fix`      | Bug fix                              |
| `docs`     | Documentation only                   |
| `style`    | Formatting, no logic change          |
| `refactor` | Code restructure, no behavior change |
| `perf`     | Performance improvement              |
| `test`     | Adding/correcting tests              |
| `build`    | Build system/dependencies            |
| `ci`       | CI configuration                     |
| `chore`    | Maintenance tasks                    |
| `revert`   | Reverts a previous commit            |

### Scope

Optional context — use when it adds clarity:

- Module: `auth`, `api`, `db`, `ui`
- Feature: `login`, `checkout`, `search`
- Component: `Button`, `UserService`

### Breaking Changes

Indicate with ! after scope:

```
feat(api)!: change response format

BREAKING CHANGE: Response now returns array instead of object.
Migration: Update all API consumers to expect array response.
```

### Multi-line Messages

```
fix(parser): handle edge case in date parsing

The parser was failing when dates included timezone
offsets with minute components (e.g., +05:30).

Added regex to handle all ISO 8601 timezone formats.
Closes #123
```

See [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) for full specification.
See [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) for ready-to-use templates.

---

## Quality Checks

### Message Quality Rules

| Rule               | Validation                                |
| ------------------ | ----------------------------------------- |
| Imperative mood    | "add" not "added" or "adds"               |
| Capitalization     | First letter after type/scope capitalized |
| No trailing period | Subject line has no period                |
| Length limit       | Subject ≤ 72 characters                   |
| Body wrapping      | Body wrapped at 72 characters             |
| Content            | Body explains "what" and "why", not "how" |

### Change Cohesion

**HIGH cohesion (single commit):**

- All changes serve one purpose
- Changes are in related files
- Single commit type applies
- Can describe in one sentence

**LOW cohesion (split required):**

- Multiple unrelated features
- Mixed formatting with functional changes
- Bug fix bundled with new feature
- Refactoring mixed with behavior changes

### Atomic Commit Requirements

Each commit must:

- Build successfully
- Pass tests
- Be independently revertable
- Represent a complete logical unit

See [COHESION_PATTERNS.md](COHESION_PATTERNS.md) for detailed analysis patterns.

---

## Cohesion Analysis

### Analysis Process

1. List staged files with `git diff --cached --name-only`
2. Group files by directory/module
3. Analyze diff content for change types
4. Score cohesion based on:
   - File proximity (same module = +)
   - Change type consistency (single type = +)
   - Purpose unity (one goal = +)

### Decision Output

| Score | Cohesion | Action                              |
| ----- | -------- | ----------------------------------- |
| ≥70   | HIGH     | Proceed with single commit          |
| 40-69 | MEDIUM   | Suggest review, allow single commit |
| <40   | LOW      | Recommend split, provide groupings  |

### Split Recommendations Format

When cohesion is LOW, output:

```
Detected changes:
1. [type] description (files)
2. [type] description (files)
3. [type] description (files)

Recommended commit order:
1. style: ... (lowest risk first)
2. fix: ...
3. feat: ... (highest risk last)
```

---

## Security Scanning

### Pre-Commit Checks

| Check           | Pattern                                 | Severity |
| --------------- | --------------------------------------- | -------- |
| API keys        | `api[_-]?key.*=.*['\"][a-zA-Z0-9]{20,}` | BLOCK    |
| AWS keys        | `(AKIA\|ABIA\|ACCA\|ASIA)[A-Z0-9]{16}`  | BLOCK    |
| Private keys    | `-----BEGIN.*PRIVATE KEY-----`          | BLOCK    |
| Passwords       | `password.*=.*['\"][^'\"]{8,}`          | BLOCK    |
| Sensitive files | `.env`, `*.pem`, `id_rsa`               | WARN     |
| Debug code      | `console.log`, `debugger`               | WARN     |
| TODO/FIXME      | Unresolved comments                     | INFO     |

### Agent Behavior on Detection

**BLOCK severity:**

- Do not execute commit
- Report finding with file and line number
- Provide remediation steps
- Wait for user to address issue

**WARN severity:**

- Report finding to user
- Proceed with commit (warnings are advisory)
- User can request re-scan after addressing

**INFO severity:**

- Include in analysis output
- Proceed with commit

See [SECURITY_PATTERNS.md](SECURITY_PATTERNS.md) for comprehensive regex patterns.

---

## Workflow Examples

### Example 1: Simple Feature (Quick Commit)

```
Staged: src/auth/validate.ts (25 lines added)

Analysis:
- Files: 1
- Cohesion: HIGH
- Security: PASS
- Type: feat
- Scope: auth

Action: git commit -m "feat(auth): add email format validation"
```

### Example 2: Mixed Changes (Split Required)

```
Staged:
- src/auth/validate.ts (25 lines)
- src/auth/login.ts (3 lines)
- src/utils/format.ts (15 lines)
- package.json (2 lines)

Analysis:
- Cohesion: LOW (score: 35)
- Multiple types detected: feat, fix, style, build

Recommended splits:
1. git restore --staged src/auth/validate.ts src/auth/login.ts src/utils/format.ts
   git commit -m "build: update lodash dependency"

2. git restore --staged src/auth/validate.ts src/auth/login.ts
   git add src/utils/format.ts
   git commit -m "style(utils): fix formatting"

3. git restore --staged src/auth/validate.ts
   git add src/auth/login.ts
   git commit -m "fix(auth): correct login error message"

4. git add src/auth/validate.ts
   git commit -m "feat(auth): add email format validation"
```

### Example 3: Security Block

```
Staged: src/config.ts

Analysis:
- Security: BLOCK
- Finding: Potential API key at line 12
- Match: API_KEY = "sk-proj-abc123..."

Action: COMMIT BLOCKED

Remediation:
1. Remove secret from code
2. Add to .env file (ensure .env is in .gitignore)
3. Reference via process.env.API_KEY
4. Re-stage and retry commit
```

---

## Related Files

- [GIT_COMMANDS.md](GIT_COMMANDS.md) - Git commands for commit workflow
- [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) - Full format specification
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Automatic type inference
- [COHESION_PATTERNS.md](COHESION_PATTERNS.md) - Split decision patterns
- [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) - Ready-to-use templates
- [SECURITY_PATTERNS.md](SECURITY_PATTERNS.md) - Secret detection regex
- [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - One-page cheatsheet
