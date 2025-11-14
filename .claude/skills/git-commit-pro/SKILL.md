---
name: git-commit-pro
description: Professional git commit workflow with intelligent analysis, conventional format validation, and quality assurance. Activates for git commits, staging, conventional commits, commit messages, commit quality, git workflow, commit splitting, cohesion analysis, security scanning, and code quality checks. Supports interactive mode, quick commits, split commits, and team pattern analysis.
---

# Professional Git Commit Assistant

Intelligent git commit workflow that analyzes changes, detects patterns, validates quality, and creates professional conventional commits.

## Quick Start

**Interactive Mode (no arguments):**
```
git commit
```
Guided workflow with analysis and recommendations.

**Quick Mode (complete arguments):**
```
feat(auth): add JWT authentication
fix(api): resolve timeout issue
docs: update README
```
Express commit with validation.

**Split Mode (detected automatically):**
Multiple unrelated changes → suggests atomic commit sequence.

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

**Team patterns (100 recent commits):**
```bash
git log --format='%s' -100 2>/dev/null || true
```

Analyze for:
- Conventional commit adoption rate
- Common scopes and patterns
- Issue reference styles (#123, JIRA-456)
- Message style (imperative vs past tense)
- Average subject length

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
3. Team patterns from 100 recent commits
4. Monorepo package names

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

---

## Edge Cases

- **Detached HEAD:** Offer to create branch
- **Empty repo:** Suggest initial commit format
- **Amended commit:** Warn about rewriting history
- **Large diff:** Recommend splitting (>5000 lines)

---

## Quality Metrics

```
Format: 10/10 ✓
Content: 9/10 (clear, imperative, specific)
Team Consistency: 95%
Overall: Excellent commit!
```

---

## Reference Files

**Detailed Guides:**
- [COHESION_PATTERNS.md](COHESION_PATTERNS.md) - Change analysis and splitting strategies
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Complete type detection patterns
- [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) - Message examples and templates
- [SECURITY_PATTERNS.md](SECURITY_PATTERNS.md) - Secret detection patterns
- [TEAM_ANALYSIS.md](TEAM_ANALYSIS.md) - Pattern analysis and consistency

**Command Reference:**
- [GIT_COMMANDS.md](GIT_COMMANDS.md) - Optimized git command patterns
- [TROUBLESHOOTING.md](TROUBLESHOOTING.md) - Common issues and solutions

---

## Configuration

**Supported flags:**
- `--no-verify`, `-n` - Skip pre-commit hooks
- `--amend` - Amend last commit
- `--allow-empty` - Create empty commit

**Environment variables:**
- `GIT_COMMIT_INTERACTIVE=0` - Force quick mode
- `GIT_COMMIT_NO_SPLIT=1` - Disable split suggestions

---

**Status:** Production Ready ✅  
**Line Count:** <500 (following 500-line rule) ✅  
**Progressive Disclosure:** Reference files for details ✅  
**Version:** 2.0.0
