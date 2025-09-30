---
allowed-tools: Bash(git status:*), Bash(git diff:*), Bash(git branch:*), Bash(git rev-parse:*), Bash(git log:*), Bash(git ls-files:*), Bash(git config:*), Bash(git rev-list:*), Bash(git add:*), Bash(git commit:*), Bash(git reset:*), Bash(git push:*), Bash(git rebase:*), Bash(git tag:*), Bash(wc -l:*), Bash(grep -E:*), Bash(grep -iE:*), Bash(grep -oE:*), Bash(grep -q:*), Bash(du -h:*), Bash(xargs -I:*), Bash(sort -rn:*), Bash(sort -rh:*), Bash(sort -u:*), Bash(head -1:*), Bash(head -5:*), Bash(head -10:*), Bash(ls -1:*), Bash(cat:*), Bash(echo:*), Bash([:*), Bash(tail -5:*), Bash(uniq -c:*), Read
description: Create professional git commits with intelligent analysis, conventional format, and quality validation
argument-hint: [--no-verify] [type[(scope)]] [description]
model: claude-sonnet-4-5-20250929
---

# Professional Git Commit Assistant

## Argument Parsing & Mode Detection

Parse $ARGUMENTS:

- Extract flags: `--no-verify`, `-n`, `--amend`, etc.
- Extract type: feat, fix, docs, style, refactor, perf, test, chore, ci, security, revert
- Extract scope (optional): (scope-name)
- Extract description: remaining text

**Mode Selection:**

- IF no arguments → 🤖 **Interactive Mode** (guided workflow)
- ELSE IF complete args → ⚡ **Quick Mode** (express commit with validation)
- ELSE IF partial args → 🔧 **Hybrid Mode** (fill in missing info)

## Phase 1: Context Gathering

### Git Repository State

- Repository status: !`git status --short`
- Staging status: !`git diff --staged --stat`
- Unstaged changes: !`git diff --stat`
- Current branch: !`git branch --show-current`
- Branch upstream: !`git rev-parse --abbrev-ref @{u} 2>/dev/null || echo "No upstream"`
- Recent commits: !`git log --pretty=format:"%h %s" -20`
- Untracked files count: !`git ls-files --others --exclude-standard | wc -l`

### Project Context

- Project type: !`ls -1 package.json requirements.txt Cargo.toml go.mod pom.xml build.gradle 2>/dev/null | head -1`
- Working directory: !`pwd`
- Pre-commit hooks: !`[ -f .git/hooks/pre-commit ] && echo "Present" || echo "None"`
- Commit template: !`git config --get commit.template || echo "None"`

### Team Pattern Analysis

- Commit format analysis: !`git log --pretty=format:"%s" -20`
- Analyze for:
  - Conventional commits usage (type: description)
  - Scope patterns (type(scope): description)
  - Issue reference patterns (#123, JIRA-456, etc.)
  - Message style (imperative vs past tense)
  - Average subject line length

## Phase 2: Change Analysis

### File Categorization

Analyze staged files (or all changes if none staged):

- !`git diff --staged --name-only || git diff --name-only`

**Categorize by type:**

1. **Source code**: `*.{ts,tsx,js,jsx,py,go,rs,java,cpp,c,rb,php,swift,kt}`
2. **Tests**: `*.{test,spec}.*, __tests__/*, test/*, tests/*`
3. **Documentation**: `*.md, docs/*, *.rst, *.adoc`
4. **Configuration**: `*.{json,yaml,yml,toml,ini,env}`, dotfiles
5. **Styles**: `*.{css,scss,sass,less,styl}`
6. **Build/CI**: `Dockerfile, .github/*, .gitlab-ci.yml, Makefile`
7. **Types**: `*.d.ts, types/*`
8. **Dependencies**: `package.json, requirements.txt, Cargo.toml, go.mod`

### Change Metrics

- Total files modified: !`git diff --staged --name-only | wc -l`
- Total lines changed: !`git diff --staged --shortstat`
- Largest file changes: !`git diff --staged --numstat | sort -rn -k1 | head -5`

### Cohesion Assessment

**Single Purpose Test:**

- Do all changes serve ONE logical purpose?
- Are multiple concerns mixed? (feature + fix + docs + chore)
- Blast radius: How many modules/directories touched?

**Complexity Analysis:** Changes detected:

Source files: X files, Y+ Z- lines Test files: X files, Y+ Z- lines Docs: X files, Y+ Z- lines Config: X files, Y+ Z- lines Dependencies: X packages modified

Cohesion: [High|Medium|Low] Reason: [Detailed explanation]

### Commit Strategy Decision

**IF cohesion is HIGH:** → Single atomic commit recommended

**IF cohesion is MEDIUM-LOW:** → Split commits recommended

Present recommendation:

Recommendation: [Split|Single] Commit(s)

Reasoning:

Multiple change types detected: [list] Blast radius: [X] modules affected Review complexity: [Easy|Moderate|High] Best practice: [explanation]

[IF SPLIT] Proposed commit sequence:

type(scope): description [files list] type(scope): description [files list] ...

Proceed with this strategy? [Y/n]

## Phase 3: Staging Verification & Assistance

### Current Staging Status

- Staged: !`git diff --staged --name-only | wc -l` files
- Unstaged: !`git diff --name-only | wc -l` files
- Untracked: !`git ls-files --others --exclude-standard | wc -l` files

### Staging Issues Detection

**Check for common issues:**

1. **Nothing staged:**
   - IF nothing staged AND unstaged changes exist
   - Offer to stage all: "Stage all changes? [Y/n]"
   - Or show files for selective staging

2. **Suspicious files staged:**
   - Check for: `.env, *.log, *.tmp, node_modules/, .DS_Store, *.key, *.pem`
   - !`git diff --staged --name-only | grep -E "\.env|\.log|\.tmp|node_modules|\.DS_Store|\.key|\.pem"`
   - **Warning:** "Sensitive files detected in staging area"
   - Suggest unstaging: `git reset <files>`

3. **Large files:**
   - Check staged file sizes: !`git diff --staged --name-only | xargs -I {} du -h {} 2>/dev/null | sort -rh | head -5`
   - Warn if files >1MB: "Large files detected. Consider Git LFS?"

4. **Debug code:**
   - Scan for debug patterns: !`git diff --staged | grep -E "(console\.(log|debug|error|warn)|debugger|print\(|println\!|fmt\.Println|System\.out\.println)" | head -10`
   - If found: "Debug statements detected. Remove before committing?"

5. **Merge conflict markers:**
   - Check for unresolved conflicts: !`git diff --staged | grep -E "^(<{7}|>{7}|={7})" || echo "No conflicts"`
   - If found: "Merge conflict markers detected! Resolve before committing."

### Staging Assistance (if needed)

**For split commits:** Staging for commit 1/3: chore(deps): add jsonwebtoken Files to stage:

package.json package-lock.json

Execute: git reset && git add package.json package-lock.json

## Phase 4: Commit Type & Scope Detection

### Type Detection (if not provided)

Analyze changes to suggest type:

**feat** - New functionality added:

- New files in src/
- New functions/classes exported
- New routes/endpoints
- New UI components

**fix** - Bug corrections:

- Changes in existing functions
- Matches "fix", "bug", "issue" in branch name
- Small, focused changes to fix behavior

**docs** - Documentation only:

- Only .md, .rst, .adoc files changed
- Comments/docstrings updated
- README updates

**style** - Formatting only:

- No logical changes (check via ast-grep or similar patterns)
- Only whitespace/formatting diffs

**refactor** - Code restructuring:

- Renamed functions/variables
- Moved code between files
- No behavior changes

**perf** - Performance improvements:

- Optimizations
- Algorithm changes
- Caching additions

**test** - Test additions/changes:

- Only test files modified
- New test cases added

**chore** - Build/tooling:

- package.json (deps only)
- Build configs
- CI/CD files

**ci** - CI/CD specific:

- .github/workflows/
- .gitlab-ci.yml
- Jenkinsfile

**security** - Security fixes:

- Dependency security updates
- Auth/permissions changes
- Security vulnerability patches

**Present suggestion:**

Suggested type: feat

Reasoning:

New files added in src/auth/ New exported functions detected Branch name contains "feature" Pattern matches 85% of team's feature commits

Accept this type? [Y/n] or specify different type:

### Scope Detection (if not provided)

**Auto-detect scope from:**

1. **File paths:**
   - `src/auth/**` → scope: auth
   - `src/api/users/**` → scope: api/users or users
   - `packages/ui/**` → scope: ui
   - `apps/web/**` → scope: web

2. **Branch name patterns:**
   - `feature/auth-system` → scope: auth
   - `fix/api-timeout` → scope: api
   - Extract from: `[type]/[scope]-[description]`

3. **Team patterns:**
   - Analyze recent commits for common scopes
   - !`git log --pretty=format:"%s" -20 | grep -oE '\([a-z-]+\)' | sort | uniq -c | sort -rn`

4. **Project structure:**
   - Check for monorepo: !`cat package.json | grep -q "workspaces" && echo "monorepo" || echo "standard"`
   - If monorepo, suggest package name as scope

**Scope recommendation:**

Detected scope: auth

Based on:

80% of changes in src/auth/ Branch name: feature/auth-system Team uses scopes in 95% of commits Common scopes: auth, api, ui, db, docs

Use this scope? [Y/n] or specify different:

## Phase 5: Commit Message Construction

### Subject Line Generation

**Format:** `type(scope): description`

**Description generation:**

Analyze changes to suggest descriptions:

- New features: "add [functionality]", "implement [system]"
- Bug fixes: "resolve [issue]", "fix [problem]"
- Refactoring: "simplify [component]", "extract [functionality]"

**Quality rules:**

1. **Imperative mood**: "add" not "added" or "adds"
2. **Lowercase** (unless proper noun)
3. **No period** at end
4. **50 chars or less** for subject
5. **Clear and specific**: not "fix stuff" or "updates"

**Generate 3 options:** Suggested commit messages:

feat(auth): implement JWT authentication system feat(auth): add user authentication with JWT tokens feat(auth): create JWT-based authentication flow

Select [1-3] or provide custom message:

### Body Construction (optional)

**When to suggest body:**

- Complex changes requiring explanation
- Breaking changes (always)
- WHY is not obvious from WHAT
- Migration/upgrade instructions needed

**Body structure:**

Explain motivation for change Describe approach/implementation Note any gotchas or important details Keep lines wrapped at 72 chars

### Footer Construction

**Issue References:**

- Extract from branch: `feature/PROJ-123-description` → `Refs: PROJ-123`
- Pattern matching: !`git branch --show-current | grep -oE '[A-Z]+-[0-9]+|#[0-9]+'`
- Check recent commits for pattern consistency

**Breaking Changes:**

- IF breaking changes detected (from Phase 2)
- Format: BREAKING CHANGE: Brief description of what broke Migration:

Step 1 Step 2

**Co-authors:**

- IF pair/mob programming
- !`git log --pretty=format:"%an <%ae>" -20 | sort -u | tail -5`
- Suggest adding: `Co-authored-by: Name <email>`

**Complete message preview:** ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ Commit Message Preview: ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ feat(auth): implement JWT authentication system

Add JWT-based authentication with refresh token support. Includes middleware for protecting routes and automatic token refresh logic.

Refs: PROJ-123 Co-authored-by: Jane Doe <jane@example.com> ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ Proceed with this commit? [Y/n/e] (Y=yes, n=cancel, e=edit)

## Phase 6: Commit Message Validation

### Format Validation

**Check structure:**

- Type is valid (feat, fix, docs, etc.)
- Scope format correct (if present)
- Colon and space after type/scope
- Subject line ≤ 72 chars (warn if > 50)
- Subject starts with lowercase
- No period at end of subject
- Body wrapped at 72 chars (if present)
- Blank line between subject and body

### Content Validation

**Check quality:**

- Avoid: "WIP", "temp", "test", "asdf", "fix stuff"
- Avoid: "lol", "oops", "trying", "maybe"
- Uses imperative mood ("add" not "added")
- Specific and descriptive
- Explains WHAT and WHY

**Validation report:**

Message Validation:

Format: All format rules passed Content: 1 suggestion

Suggestions:

Consider: "implement JWT authentication" → more specific than "add auth" Subject line: 48 chars (optimal: <50)

Quality Score: 9/10

### Team Consistency Check

Compare against team patterns:

Team Consistency:

- Conventional commits: Matches team style (95% compliance)
- Scope: Included (team uses scopes in 98% of commits)
- Issue ref: Included (74% of team commits reference issues)
- Message length: Longer than team avg (35 chars vs 42 chars)

Consistency Score: 92% - Excellent

## Phase 7: Pre-Commit Validation

### Security Checks

**Scan staged content:**

- Secrets: !`git diff --staged | grep -iE "(password|secret|api[_-]?key|token|private[_-]?key)" | head -5`
- Credentials: !`git diff --staged | grep -iE "(username.*password|user.*pass|credentials)" | head -5`
- API endpoints: !`git diff --staged | grep -E "https?://.*api.*" | head -5`

**If found:**

Security Alert! Potential secrets detected:

Line 42: const API_KEY = "sk_live_abc123..." Line 67: password = "admin123"

DO NOT COMMIT SECRETS!

Actions:

Remove secrets from code Use environment variables Add to .gitignore: .env, secrets/ Rotate exposed credentials

Cannot proceed with commit.

### Code Quality Checks

**Debug code detection:**

- !`git diff --staged | grep -E "(console\.(log|debug|warn|error)|debugger|print\(|TODO|FIXME|XXX)" | wc -l`

**If found:**

Debug Code Detected: Found 3 instances:

src/auth.ts:42: console.log("User data:", user) src/api.ts:15: // TODO: Add error handling src/utils.ts:88: debugger;

Recommendation: Clean up before committing Proceed anyway? [y/N]

### Hook Handling

**Pre-commit hooks:**

- IF hooks exist: "Pre-commit hooks will run: [linting, tests, formatting]"
- IF `--no-verify` flag: "Skipping hooks (--no-verify specified)"
- Explain implications

## Phase 8: Commit Execution

### Single Commit Mode

Creating commit... Executing: git commit -m "feat(auth): implement JWT authentication system"

Commit created successfully! Commit: a1b2c3d4 Author: John Doe <john@example.com> Date: 2025-09-29 10:30:00 -0700 Files: 3 changed, 250 insertions(+), 10 deletions(-)

View commit: git show a1b2c3d4

### Split Commit Mode

Creating 3 commits...

[1/3] chore(deps): add jsonwebtoken and bcrypt Staged 2 files Committed: e1f2g3h4

[2/3] feat(auth): implement JWT authentication system Staged 4 files Committed: i5j6k7l8

[3/3] test(auth): add authentication test suite Staged 3 files Committed: m9n0o1p2

All commits created successfully! Review: git log --oneline -3

### Error Handling

**IF commit fails:**

1. **Hook failure:**

Commit failed: Pre-commit hook rejected

Hook output: ESLint: 3 errors, 2 warnings

src/auth.ts:42:3: 'user' is not defined src/api.ts:15:5: Missing semicolon

Fix errors and try again, or use --no-verify to skip hooks. Run linter? [Y/n]

2. **Merge conflict:**

Cannot commit: Unresolved merge conflicts

Conflicts in:

src/auth.ts src/api.ts

Resolve conflicts first:

git status (see conflicts) Edit files and remove markers git add <resolved-files> Try commit again

3. **Empty commit:**

Cannot commit: No changes staged

Options:

Stage changes: git add <files> Stage all: git add . Allow empty: git commit --allow-empty

## Phase 9: Post-Commit Actions

### Commit Verification

- Verify commit exists: !`git log -1 --oneline`
- Check branch status: !`git status --short`
- Compare with remote: !`git rev-list --left-right --count @{u}...HEAD 2>/dev/null || echo "No remote tracking"`

### Context-Aware Next Steps

**IF on feature branch:**

Next Steps:

Commit created on branch: feature/auth-system

Recommended actions:

Continue development (make more changes) Push to remote: git push origin feature/auth-system Create pull request: gh pr create --title "Add JWT authentication"

Branch is 3 commits ahead of origin/main

**IF breaking change:**

Breaking Change Committed

Required follow-up:

Update CHANGELOG.md Bump version (semver): 1.2.3 → 2.0.0 Update migration guide: docs/migration.md Tag release: git tag -a v2.0.0 -m "Release v2.0.0" Coordinate with team on deployment

**IF issue closed:**

Issue Resolution

This commit closes: PROJ-123

Don't forget:

Update issue status on [Jira/GitHub] Add comment linking commit Notify stakeholders Update documentation if needed

**IF multiple commits:**

Commit Series Created

Summary:

3 commits created 12 files changed 450 insertions(+), 45 deletions(-)

Review: git log --oneline --graph -3 Options:

Push all: git push Squash later: git rebase -i HEAD~3 Amend last: git commit --amend

### Repository Status

Repository Status:

Local:

Branch: feature/auth-system Commits ahead: 3 Commits behind: 0 Uncommitted: 0 files

Remote:

Tracking: origin/feature/auth-system Status: Not pushed (3 commits to push)

Action: Ready to push when ready

## Quality Metrics

**Track and display:**

Commit Quality Report:

Format Score: 10/10

- Conventional format
- Proper structure
- Appropriate length

Content Score: 9/10

- Clear description
- Imperative mood
- Specific details
- Could include: more context in body

Team Consistency: 95%

- Matches team patterns
- Uses team conventions

Overall: Excellent commit!

## Edge Cases & Error Prevention

### Detached HEAD

Warning: You're in detached HEAD state

Current: a1b2c3d4 Commits made here will be lost unless you create a branch.

Create branch now? [Y/n] Branch name: [suggest from context]

### Empty Repository

First commit detected

This will be the initial commit. Conventional format is optional for first commits, but recommended for consistency.

Suggested: "chore: initial commit"

### Amended Commit

Amending last commit

Previous: feat(auth): add login New: feat(auth): add login and logout

Warning: If already pushed, this will rewrite history. Only amend commits that haven't been shared.

Proceed? [y/N]

### Large Diff

Very large changeset detected

Stats: 50 files, 5000+ lines changed

Recommendations:

Split into logical commits (strongly recommended) Review if all changes are intentional Consider if some changes should be separate PRs

Proceed with single commit anyway? [y/N]

## Command Completion Message

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ Commit(s) Successfully Created! ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Summary:

Mode: [Interactive/Quick/Split] Commits: [1/3] Quality: [Excellent/Good/Acceptable] Team consistency: [95%]

Pro tip: Maintain this quality standard for a clean, professional git history that your team will appreciate! ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
