---
name: git-commit-workflow
description: Analyzes staged changes for cohesion, detects commit type automatically, generates conventional commit messages. Validates message format, enforces atomic commits, and supports split commits for low-cohesion changes. Use when committing changes, staging files, writing commit messages, or splitting commits. Triggers on git commit, git add, conventional commits, commit message, commit quality.
allowed-tools: Read, Grep, Glob, Bash(git:*)
---

# Git Commit Workflow

## Purpose

Provide intelligent assistance for creating high-quality, well-structured git commits with proper conventional commit formatting, change cohesion analysis, and quality assurance.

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

1. Analyze Repository
2. Assess Changes
3. Stage Verification
4. Detect Type/Scope
5. Generate Message
6. Validate Quality
7. Execute Commit
8. Post-Commit Actions

### Progress Tracking

Copy this checklist when committing:

```
Commit Progress:
- [ ] Phase 1: Repository context gathered
- [ ] Phase 2: Changes analyzed, cohesion scored
- [ ] Phase 3: Staging verified (no conflicts)
- [ ] Phase 4: Type and scope detected
- [ ] Phase 5: Message generated (3 options)
- [ ] Phase 6: Quality validated (score ≥7)
- [ ] Phase 7: Commit executed
- [ ] Phase 8: Commit verified (SHA exists, branch ahead)
```

### Line Thresholds

| Threshold | Context          | Action                        |
| --------- | ---------------- | ----------------------------- |
| 50        | Single file diff | Quick commit mode eligible    |
| 200       | Total diff       | Cohesion score -10 deduction  |
| 300       | Total diff       | Strongly consider splitting   |
| 500       | Total diff       | Cohesion score -20 additional |
| 500       | Single file      | Large file warning            |

---

## Phase 1: Repository Context

**Git state snapshot:**

```bash
git status --porcelain=v2 --branch --untracked-files=all -z
git --no-pager diff HEAD --no-color --no-ext-diff -U5 --find-renames --find-copies --diff-algorithm=histogram
git log --format='%h%x00%s' -20 2>/dev/null || true
```

If files are already staged that aren't part of your intended commit:

1. Unstage them: `git restore --staged <file>`
2. Or include them in cohesion analysis

**Never assume the staging area is empty.**

---

## Phase 2: Change Analysis & Cohesion

**Categorize staged files** (source, tests, docs, config, styles, build, deps)

**Cohesion assessment:**

- High (≥70) → Single commit
- Medium (40-69) → Review before deciding
- Low (<40) → Split recommended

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

### Quality Rating (0-10)

| Dimension      | Points | Criteria                                                                        |
| -------------- | ------ | ------------------------------------------------------------------------------- |
| Format (3)     | 0-3    | Type valid (1), scope format (1), subject ≤50 chars + lowercase + no period (1) |
| Clarity (3)    | 0-3    | Specific not vague (1), describes "what" (1), explains "why" if complex (1)     |
| Atomicity (2)  | 0-2    | Single purpose (1), cohesive changes (1)                                        |
| Convention (2) | 0-2    | Imperative mood (1), matches team patterns (1)                                  |

**Total: 10 points** | Rating ≥7 required to proceed

### Terminology Reference

| Term            | Scale | Measures                        | File                 |
| --------------- | ----- | ------------------------------- | -------------------- |
| Type Confidence | 0-100 | Certainty about commit type     | TYPE_DETECTION.md    |
| Cohesion Score  | 0-100 | Whether changes belong together | COHESION_PATTERNS.md |
| Quality Rating  | 0-10  | Message quality dimensions      | This file (Phase 6)  |

**Output:** Quality rating (0-10), team consistency percentage

**Feedback loop:**

1. If score < 7: identify specific issues
2. Regenerate message addressing issues
3. Re-validate until score ≥ 7
4. Only proceed to commit when validation passes

---

## Phase 7: Commit Execution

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

## Phase 8: Post-Commit Actions

**Verification Checklist:**

- [ ] New commit SHA exists: `git rev-parse HEAD` changed
- [ ] File count matches: `git diff-tree --no-commit-id --name-only -r HEAD | wc -l`
- [ ] Branch ahead of remote: `git status` shows "ahead by N"
- [ ] Working tree clean: No unexpected unstaged changes

**Suggestions** (context-aware):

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

Full analysis and guided commit creation

### 2. Quick Commit Mode

Fast path for simple, cohesive changes

### 3. Split Commit Mode

For changes that should be multiple commits. Each commit is atomic and must pass validation independently.

**Per-commit phases:**

| Phase         | First       | Subsequent      |
| ------------- | ----------- | --------------- |
| 1. Context    | Gather      | Cached          |
| 2. Cohesion   | Analyze     | HIGH (by split) |
| 3. Staging    | Verify      | Verify          |
| 4. Type/Scope | Detect      | Detect          |
| 5. Message    | Generate    | Generate        |
| 6. Quality    | Validate ≥7 | Validate ≥7     |
| 7. Execute    | Commit      | Commit          |

**Key rules:**

- Generate fresh message options for each commit—never reuse pre-split suggestions

See [GIT_COMMANDS.md](GIT_COMMANDS.md) for splitting techniques.

---

## Conventional Commit Format

**Structure**: `<type>(<scope>): <description>`

**Types**: `feat` | `fix` | `docs` | `style` | `refactor` | `perf` | `test` | `build` | `ci` | `chore` | `revert`

**Breaking changes**: Use ! after scope → `feat(api)!: change format`

→ Full specification: [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md)
→ Ready-to-use templates: [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md)

---

## Quality Checks

**Message rules**: Imperative mood, lowercase, no period, ≤50 char subject, 72 char body wrap

**High cohesion** → single commit: Same purpose, related files, one type, describable in one sentence

**Low cohesion** → split: Multiple features, mixed types, formatting + functionality

**Atomic commits**: Must build, pass tests, be independently revertable

→ Detailed patterns: [COHESION_PATTERNS.md](COHESION_PATTERNS.md)

---

## Cohesion Analysis

**Process**: List staged files → group by module → analyze change types → score cohesion

**Thresholds**: ≥70 HIGH (single commit) | 40-69 MEDIUM (review) | <40 LOW (split)

**Split output format**:

```
Detected: 1. [type] desc (files)  2. [type] desc (files)
Order: style (low risk) → fix → feat (high risk)
```

→ Scoring details: [COHESION_PATTERNS.md](COHESION_PATTERNS.md)

---

## Related Files

- [GIT_COMMANDS.md](GIT_COMMANDS.md) - Git commands for commit workflow
- [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) - Full format specification
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Automatic type inference
- [COHESION_PATTERNS.md](COHESION_PATTERNS.md) - Split decision patterns
- [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) - Ready-to-use templates
- [QUICK_REFERENCE.md](QUICK_REFERENCE.md) - One-page cheatsheet
