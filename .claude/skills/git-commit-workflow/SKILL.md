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

## Workflow Overview

```
1. Analyze Repository → 2. Assess Changes → 3. Stage Verification
         ↓                       ↓                    ↓
4. Detect Type/Scope → 5. Generate Message → 6. Validate Quality
         ↓                       ↓                    ↓
7. Security Check → 8. Execute Commit → 9. Post-Commit Actions
```

---

## Phase 1: Repository Context

**Git state snapshot:**

```bash
git status --porcelain=v2 --branch --untracked-files=all -z
git diff --staged --numstat -z
git diff --numstat -z
git rev-parse --abbrev-ref HEAD
git rev-parse --abbrev-ref @{u} 2>/dev/null || true
git log --format='%h%x00%s' -20 2>/dev/null || true
```

**Project detection:**

```bash
ls -1 package.json requirements.txt Cargo.toml go.mod pom.xml 2>/dev/null | head -1
```

---

## Phase 2: Change Analysis & Cohesion

**Categorize staged files** (source, tests, docs, config, styles, build, deps):

```bash
git diff --staged --name-status -z
git diff --staged --numstat -z
```

**Cohesion assessment:**

- High (90+) → Single commit
- Medium (70-89) → Consider context
- Low (<70) → Split recommended

**Example output:**

```
Cohesion: Medium-Low (Score: 62)
Recommendation: Split into 3 atomic commits
1. chore(deps): add jsonwebtoken
2. feat(auth): implement JWT authentication
3. fix(api): resolve timeout in user endpoint
```

See [COHESION_PATTERNS.md](COHESION_PATTERNS.md) for detailed patterns.

---

## Phase 3: Staging Verification

**Check for issues:**

1. Nothing staged → offer to stage
2. Sensitive files → warn (`.env`, `.key`, secrets)
3. Large files → warn if >500 lines
4. Debug code → detect (`console.log`, `debugger`, `TODO`)
5. Merge conflicts → check for markers

**For split commits:**

```
Staging for commit 1/3: chore(deps)
git reset && git add package.json package-lock.json
```

---

## Phase 4: Type & Scope Detection

**Type detection** from changes and branch name:

- `feat` - new files/functions/routes
- `fix` - small focused changes, "fix" in branch
- `docs` - only docs files
- `refactor` - renames/moves, no behavior change
- `test` - only test files
- `chore` - deps, configs, build

**Scope detection** from:

1. File paths: `src/auth/**` → `auth`
2. Branch: `feature/auth-system` → `auth`
3. Monorepo package names

See [TYPE_DETECTION.md](TYPE_DETECTION.md) for complete patterns.

---

## Phase 5: Message Generation

**Subject:** `type(scope): description` (≤50 chars, imperative, lowercase, no period)

Generate 3 options, e.g.:

```
1. feat(auth): implement JWT authentication system
2. feat(auth): add user authentication with JWT
3. feat(auth): create JWT-based auth flow
```

**Body** (optional, 72 char lines) for complex changes or breaking changes.

**Footer:** Issue refs, breaking changes, co-authors.

See [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) for examples.

---

## Phase 6: Quality Validation

**Format:** type valid, scope format, subject ≤50 chars, lowercase, imperative, no period

**Content:** Avoid vague ("WIP", "fix stuff"), use specific descriptions

**Output:** Quality score (0-10), team consistency percentage

---

## Phase 7: Security Validation

Scan for secrets: passwords, API keys, AWS keys (`AKIA...`), GitHub tokens (`ghp_...`), JWT, SSH keys, connection strings, high-entropy strings.

**If found:**

```
⚠️ Security Alert! Secrets detected:
Line 42: const API_KEY = "sk_live_abc123..."

❌ DO NOT COMMIT SECRETS!
Use environment variables instead.
```

See [SECURITY_PATTERNS.md](SECURITY_PATTERNS.md) for complete patterns.

---

## Phase 8: Commit Execution

**Single commit:**

```bash
git commit -m "feat(auth): implement JWT authentication"
✓ Commit: a1b2c3d4, 3 files, 250+, 10-
```

**Split commits (automated):**

```
[1/3] chore(deps): add jsonwebtoken → ✓ e1f2g3h4
[2/3] feat(auth): implement JWT → ✓ i5j6k7l8
[3/3] test(auth): add auth tests → ✓ m9n0o1p2
```

**Error handling:** Hook failures, merge conflicts, empty commits - provide clear guidance.

---

## Phase 9: Post-Commit Actions

**Verify:** Check commit created, repository status, ahead/behind counts

**Context-aware suggestions:**

- Feature branch → suggest push, create PR
- Breaking change → update CHANGELOG, bump version, migrate docs
- Issue closed → update issue, notify stakeholders
- Multiple commits → review, push, or squash options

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

## Related Files

- [GIT_COMMANDS.md](GIT_COMMANDS.md) - Git commands for commit workflow
- [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) - Full format specification
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Automatic type inference
- [COHESION_PATTERNS.md](COHESION_PATTERNS.md) - Split decision patterns
- [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) - Ready-to-use templates
- [SECURITY_PATTERNS.md](SECURITY_PATTERNS.md) - Secret detection regex
- [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - One-page cheatsheet
