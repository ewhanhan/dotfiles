---
allowed-tools: Bash(git:*), Bash(wc:*), Bash(grep:*), Bash(du:*), Bash(gh:*), Bash(xargs:*), Bash(sort:*), Bash(head:*), Bash(ls:*), Bash(pwd:*), Bash(cat:*), Bash(echo:*), Bash([:*), Bash(test:*), Bash(tail:*), Bash(uniq:*), Read
description: Create git commits with intelligent analysis, conventional format, and quality validation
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

- Repository status: !`git status --porcelain=v2 --branch --untracked-files=all -z`
  <!-- Porcelain v2 format: stable, machine-readable. Parse lines: '# branch.*' for metadata, '1/2 XY' for file status, '?' for untracked. Null-delimited for safe parsing. -->
- Staging status: !`git diff --staged --numstat -z`
  <!-- Numstat format: <additions><TAB><deletions><TAB><filename><NUL>. Binary files show '-\t-'. AI counts and analyzes. -->
- Unstaged changes: !`git diff --numstat -z`
  <!-- Same numstat format. Shows unstaged changes only. -->
- Current branch: !`git rev-parse --abbrev-ref HEAD`
  <!-- Returns branch name or 'HEAD' if detached. More reliable than --show-current. -->
- Branch upstream: !`git rev-parse --verify --abbrev-ref @{u} 2>/dev/null || true`
  <!-- Returns upstream branch or exits with error if none. AI handles empty output gracefully. -->
- Recent commits: !`git log --format='%h%x00%s' -20 2>/dev/null || true`
  <!-- Format: <short-hash><NUL><subject><NEWLINE> per commit. Split on newlines for commits, then split each on \0 for fields. -->
- Untracked files: !`git ls-files --others --exclude-standard -z`
  <!-- Null-delimited list of untracked files. AI counts entries by splitting on \0. -->

### Project Context

- Project type: !`ls -1 package.json requirements.txt Cargo.toml go.mod pom.xml build.gradle 2>/dev/null | head -1`
- Working directory: !`pwd`
- Pre-commit hooks: !`git rev-parse --git-path hooks`
  <!-- Returns path to hooks directory (respects core.hooksPath). Check for executable 'pre-commit' file in returned path. -->
- Commit template: !`git config commit.template 2>/dev/null || true`
  <!-- Returns template path or exits with error if not set. AI handles empty output. -->

### Team Pattern Analysis

- Commit format analysis: !`git log --format='%s' -100 2>/dev/null || true`
  <!-- Newline-separated subject lines. AI analyzes patterns: conventional commits (feat:, fix:), scopes (type(scope):), issue refs (#123, ABC-123), message style, length statistics. Increased to 100 commits for better pattern detection. -->
- Analyze for:
  - Conventional commits usage (type: description)
  - Scope patterns (type(scope): description)
  - Issue reference patterns (#123, JIRA-456, etc.)
  - Message style (imperative vs past tense)
  - Average subject line length

## Phase 2: Change Analysis

### File Categorization

Analyze staged files (or all changes if none staged):

- !`git diff --staged --name-status -z`
  <!-- Status format: <status><NUL><filename><NUL>. Status codes: M (modified), A (added), D (deleted), R<score> (renamed), C (copied), T (type changed). For renames: <status><NUL><oldname><NUL><newname><NUL>. AI categorizes by extension and path. -->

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

- Complete change statistics: !`git diff --staged --numstat -z`
  <!-- Tab-delimited format: <additions><TAB><deletions><TAB><filename><NUL>. Binary files: '-\t-\t<file>'. AI calculates: file count (split on \0), total changes (sum additions+deletions), largest files (sort by magnitude), binary detection. -->
- Total files: AI counts entries
- Total lines: AI sums additions + deletions
- Largest changes: AI sorts by (additions + deletions) descending, takes top 5

### Cohesion Assessment

**Single Purpose Test:**

- Do all changes serve ONE logical purpose?
- Are multiple concerns mixed? (feature + fix + docs + chore)
- Blast radius: How many modules/directories touched?

**Complexity Analysis:** Changes detected:

- Source files: X files, Y+ Z- lines
- Test files: X files, Y+ Z- lines
- Docs: X files, Y+ Z- lines
- Config: X files, Y+ Z- lines
- Dependencies: X packages modified

Cohesion: [High|Medium|Low] Reason: [Detailed explanation]

### Commit Strategy Decision

**IF cohesion is HIGH:** → Single atomic commit recommended

**IF cohesion is MEDIUM-LOW:** → Split commits recommended

Present recommendation:

Recommendation: [Split|Single] Commit(s)

Reasoning:

- Multiple change types detected: [list]
- Blast radius: [X] modules affected
- Review complexity: [Easy|Moderate|High]
- Best practice: [explanation]

[IF SPLIT] Proposed commit sequence:

1. type(scope): description
   - [files list]
2. type(scope): description
   - [files list]
3. ...

Proceed with this strategy? [Y/n]

## Phase 3: Staging Verification & Assistance

### Current Staging Status

- Complete repository state: !`git status --porcelain=v2 --untracked-files=all -z`
  <!-- Porcelain v2 provides all status info in one call. AI counts: staged (lines with index status != '.'), unstaged (worktree status != '.'), untracked (lines starting with '?'), conflicts (lines starting with 'u'). -->
- Staged files: AI counts entries where index column is not '.'
- Unstaged files: AI counts entries where worktree column is not '.'
- Untracked files: AI counts entries starting with '?'

### Staging Issues Detection

**Check for common issues:**

1. **Nothing staged:**
   - IF nothing staged AND unstaged changes exist
   - Offer to stage all: "Stage all changes? [Y/n]"
   - Or show files for selective staging

2. **Suspicious files staged:**
   - Get all staged files: !`git diff --staged --name-status -z`
     <!-- AI checks filenames against patterns: \.env, \.log, \.tmp, node_modules/, \.DS_Store, \.key, \.pem, credentials, secret, private, token, password. More sophisticated than grep - can check full paths and context. -->
   - **Warning:** "Sensitive files detected in staging area"
   - Suggest unstaging: `git reset <files>`

3. **Large files:**
   - Get change magnitude: !`git diff --staged --numstat -z`
     <!-- AI calculates change size from additions+deletions. Binary files marked as '-\t-'. Can identify files with >500 line changes or binary files for LFS consideration. More reliable than du which varies by platform. -->
   - Warn if files >500 lines changed or binary: "Large files detected. Consider Git LFS?"

4. **Debug code:**
   - Get diff content for analysis: !`git diff --staged --unified=3 -z`
     <!-- AI scans for multi-language debug patterns: console.log (JS), print() (Python), debugger, println! (Rust), fmt.Println (Go), System.out (Java), TODO, FIXME, XXX. Context-aware: ignores comments and strings. More intelligent than grep. -->
   - If found: "Debug statements detected. Remove before committing?"

5. **Merge conflict markers:**
   - Check for unmerged files: !`git ls-files --unmerged -z`
     <!-- Unmerged files have 3 entries (stages 1,2,3). Empty output = no conflicts. More reliable than grepping diff output. -->
   - Or check markers: !`git diff --check --staged`
     <!-- Explicitly detects conflict markers and reports line numbers. Direct and accurate. -->
   - If found: "Merge conflict markers detected! Resolve before committing."

### Staging Assistance (if needed)

**For split commits:**

Staging for commit 1/3: chore(deps): add jsonwebtoken

Files to stage:

- package.json
- package-lock.json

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

- New files added in src/auth/
- New exported functions detected
- Branch name contains "feature"
- Pattern matches 85% of team's feature commits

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
   - Analyze recent commits for common scopes: !`git log --format='%s' -100 2>/dev/null || true`
     <!-- AI extracts scope patterns from subject lines using regex: '^\w+\(([a-z-]+)\):'. Counts frequency and suggests most common. -->

4. **Project structure:**
   - Check for monorepo: !`git ls-files 'lerna.json' 'nx.json' 'pnpm-workspace.yaml' 'package.json'`
     <!-- Returns list of found files. AI determines monorepo type: Lerna, Nx, pnpm, npm workspaces, or standard based on which files exist. -->
   - If monorepo, suggest package name as scope

**Scope recommendation:**

Detected scope: auth

Based on:

- 80% of changes in src/auth/
- Branch name: feature/auth-system
- Team uses scopes in 95% of commits
- Common scopes: auth, api, ui, db, docs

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

**Generate 3 options:**

Suggested commit messages:

1. feat(auth): implement JWT authentication system
2. feat(auth): add user authentication with JWT tokens
3. feat(auth): create JWT-based authentication flow

Select [1-3] or provide custom message:

### Body Construction (optional)

**When to suggest body:**

- Complex changes requiring explanation
- Breaking changes (always)
- WHY is not obvious from WHAT
- Migration/upgrade instructions needed

**Body structure:**

- Explain motivation for change
- Describe approach/implementation
- Note any gotchas or important details
- Keep lines wrapped at 72 chars

### Footer Construction

**Issue References:**

- Extract from branch: `feature/PROJ-123-description` → `Refs: PROJ-123`
- Get branch name: !`git rev-parse --abbrev-ref HEAD`
  <!-- AI extracts issue patterns: #123 (GitHub/GitLab), ABC-123 (JIRA), GH-123, AB#123 (Azure). Also checks recent commits for 'closes #123', 'fixes ABC-123' patterns. More intelligent than grep. -->
- Check recent commits: !`git log --format='%s' -10 2>/dev/null || true`
  <!-- AI extracts issue references from commit messages and detects closes/fixes keywords. -->

**Breaking Changes:**

- IF breaking changes detected (from Phase 2)
- Format:

  ```
  BREAKING CHANGE: Brief description of what broke

  Migration:
  1. Step 1
  2. Step 2
  ```

**Co-authors:**

- IF pair/mob programming
- Get recent contributors: !`git log --format='%an%x00%ae' -100 2>/dev/null || true`
  <!-- Format: <name><NUL><email><NEWLINE> per commit. Split on newlines for commits, then \0 for fields. AI deduplicates, counts frequency, suggests top contributors (excluding self). Can also extract Co-authored-by trailers from commit bodies. Increased to 100 commits for better coverage. -->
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

- Format: All format rules passed
- Content: 1 suggestion

Suggestions:

- Consider: "implement JWT authentication" → more specific than "add auth"
- Subject line: 48 chars (optimal: <50)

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

- Comprehensive security scan: !`git diff --staged --unified=3 -z`
  <!-- AI performs sophisticated secret detection:
       - Generic patterns: password, secret, api_key, token, private_key, access_key
       - Format-specific: AWS keys (AKIA...), GitHub tokens (ghp_...), JWT (eyJ...), SSH keys (-----BEGIN)
       - High entropy strings (potential random secrets): ['"][a-zA-Z0-9+/]{32,}['"]
       - Credential pairs: username.*password patterns
       - Connection strings: jdbc://, mongodb://, postgresql:// with credentials
       - API endpoints with embedded keys
       Context-aware: distinguishes variable names from actual values, detects base64 encoding.
       Single diff call replaces 3 separate grep commands. More intelligent analysis. -->

**If found:**

Security Alert! Potential secrets detected:

- Line 42: const API_KEY = "sk_live_abc123..."
- Line 67: password = "admin123"

DO NOT COMMIT SECRETS!

Actions:

1. Remove secrets from code
2. Use environment variables
3. Add to .gitignore: .env, secrets/
4. Rotate exposed credentials

Cannot proceed with commit.

### Code Quality Checks

**Debug code detection:**

- Analyze diff for debug code: !`git diff --staged --unified=3 -z`
  <!-- AI detects multi-language debug patterns:
       JavaScript: console.log/debug/warn/error, debugger
       Python: print(), pdb.set_trace(), breakpoint()
       Java: System.out.println, System.err.println
       Go: fmt.Println, log.Print
       Rust: println!(), dbg!()
       Ruby: puts, p, binding.pry
       Plus markers: TODO, FIXME, XXX, HACK, NOTE
       Context-aware: ignores debug in comments/strings, distinguishes production logging from debug.
       AI counts instances and provides specific line references. -->

**If found:**

Debug Code Detected: Found 3 instances:

- src/auth.ts:42: console.log("User data:", user)
- src/api.ts:15: // TODO: Add error handling
- src/utils.ts:88: debugger;

Recommendation: Clean up before committing

Proceed anyway? [y/N]

### Hook Handling

**Pre-commit hooks:**

- IF hooks exist: "Pre-commit hooks will run: [linting, tests, formatting]"
- IF `--no-verify` flag: "Skipping hooks (--no-verify specified)"
- Explain implications

## Phase 8: Commit Execution

### Single Commit Mode

Creating commit...

Executing: git commit -m "feat(auth): implement JWT authentication system"

Commit created successfully!

- Commit: a1b2c3d4
- Author: John Doe <john@example.com>
- Date: 2025-09-29 10:30:00 -0700
- Files: 3 changed, 250 insertions(+), 10 deletions(-)

View commit: git show a1b2c3d4

### Split Commit Mode

Creating 3 commits...

[1/3] chore(deps): add jsonwebtoken and bcrypt

- Staged 2 files
- Committed: e1f2g3h4

[2/3] feat(auth): implement JWT authentication system

- Staged 4 files
- Committed: i5j6k7l8

[3/3] test(auth): add authentication test suite

- Staged 3 files
- Committed: m9n0o1p2

All commits created successfully!

Review: git log --oneline -3

### Error Handling

**IF commit fails:**

1. **Hook failure:**

Commit failed: Pre-commit hook rejected

Hook output:

- ESLint: 3 errors, 2 warnings

Errors:

- src/auth.ts:42:3: 'user' is not defined
- src/api.ts:15:5: Missing semicolon

Fix errors and try again, or use --no-verify to skip hooks.

Run linter? [Y/n]

2. **Merge conflict:**

Cannot commit: Unresolved merge conflicts

Conflicts in:

- src/auth.ts
- src/api.ts

Resolve conflicts first:

1. git status (see conflicts)
2. Edit files and remove markers
3. git add <resolved-files>
4. Try commit again

5. **Empty commit:**

Cannot commit: No changes staged

Options:

1. Stage changes: git add <files>
2. Stage all: git add .
3. Allow empty: git commit --allow-empty

## Phase 9: Post-Commit Actions

### Commit Verification

- Verify commit created: !`git log -1 --format='%H%x00%h%x00%s%x00%an%x00%ae%x00%at' 2>/dev/null || true`
  <!-- Format: <full-hash><NUL><short-hash><NUL><subject><NUL><author><NUL><email><NUL><timestamp><NEWLINE>. Split on \0 for fields. Single commit so no record separator needed. -->
- Check repository status: !`git status --porcelain=v2 --branch -z`
  <!-- Porcelain v2 with branch info. AI checks for uncommitted changes, ahead/behind counts. -->
- Compare with remote: !`git rev-list --left-right --count @{u}...HEAD 2>/dev/null || true`
  <!-- Output: <behind><TAB><ahead>. Empty if no upstream. AI handles gracefully. -->

### Context-Aware Next Steps

**IF on feature branch:**

Next Steps:

Commit created on branch: feature/auth-system

Recommended actions:

1. Continue development (make more changes)
2. Push to remote: git push origin feature/auth-system
3. Create pull request: gh pr create --title "Add JWT authentication"

Branch is 3 commits ahead of origin/main

**IF breaking change:**

Breaking Change Committed

Required follow-up:

1. Update CHANGELOG.md
2. Bump version (semver): 1.2.3 → 2.0.0
3. Update migration guide: docs/migration.md
4. Tag release: git tag -a v2.0.0 -m "Release v2.0.0"
5. Coordinate with team on deployment

**IF issue closed:**

Issue Resolution

This commit closes: PROJ-123

Don't forget:

1. Update issue status on [Jira/GitHub]
2. Add comment linking commit
3. Notify stakeholders
4. Update documentation if needed

**IF multiple commits:**

Commit Series Created

Summary:

- 3 commits created
- 12 files changed
- 450 insertions(+), 45 deletions(-)

Review commits: !`git log --format='%H%x00%h%x00%s%x00%an%x00%at' -3 2>/dev/null || true`

  <!-- Format: <hash><NUL><short><NUL><subject><NUL><author><NUL><timestamp><NEWLINE> per commit. Split on newlines for commits, then \0 for fields. AI formats for display. More reliable than --oneline --graph. -->

Options:

1. Push all: git push
2. Squash later: git rebase -i HEAD~3
3. Amend last: git commit --amend

### Repository Status

Repository Status:

Local:

- Branch: feature/auth-system
- Commits ahead: 3
- Commits behind: 0
- Uncommitted: 0 files

Remote:

- Tracking: origin/feature/auth-system
- Status: Not pushed (3 commits to push)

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

- Current: a1b2c3d4
- Commits made here will be lost unless you create a branch.

Create branch now? [Y/n]

Branch name: [suggest from context]

### Empty Repository

First commit detected

This will be the initial commit. Conventional format is optional for first commits, but recommended for consistency.

Suggested: "chore: initial commit"

### Amended Commit

Amending last commit

- Previous: feat(auth): add login
- New: feat(auth): add login and logout

Warning: If already pushed, this will rewrite history. Only amend commits that haven't been shared.

Proceed? [y/N]

### Large Diff

Very large changeset detected

Stats: 50 files, 5000+ lines changed

Recommendations:

1. Split into logical commits (strongly recommended)
2. Review if all changes are intentional
3. Consider if some changes should be separate PRs

Proceed with single commit anyway? [y/N]

## Command Completion Message

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━ Commit(s) Successfully Created! ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Summary:

- Mode: [Interactive/Quick/Split]
- Commits: [1/3]
- Quality: [Excellent/Good/Acceptable]
- Team consistency: [0-100%]

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
