---
name: atomic-commits
description: >
  INVOKE THIS SKILL when splitting changes into atomic commits, decomposing a
  mixed working tree, or restaging staged files that mix concerns.
---

# Atomic Commits

Decompose a working tree into a sequence of focused, independent commits. Each commit captures exactly one logical change -- no more, no less.

The goal is a git history where every commit is self-contained: it can be understood, reviewed, reverted, or cherry-picked in isolation. This matters because `git bisect` can only pinpoint a bug to the granularity of a single commit, `git revert` can only cleanly undo one commit at a time, and reviewers can only give useful feedback when they understand the intent behind each change.

## When to Use

Use this skill when the user explicitly asks to split, decompose, or organize their changes into atomic commits.

Skip decomposition when all changes serve a single purpose -- one commit is the right answer. Do not force artificial splits. If analysis reveals everything belongs together, say so and create one commit.

## Phase 1: Inspect

Live working-tree state, injected at load:

- Status: !`git status --short`
- Staged diffstat: !`git diff --cached --stat`
- Unstaged diffstat: !`git diff --stat`
- Recent commits: !`git log --oneline -10`

Read the summaries above to detect the starting state, then pull full hunks as grouping requires:

```!
git diff --cached <file>  # Full staged hunks for one file
git diff <file>           # Full unstaged hunks for one file
git diff HEAD             # Combined view of all tracked changes
```

For a file that may be split across commits, `python3 ${CLAUDE_SKILL_DIR}/scripts/slice-path.py show <file>` prints its unstaged diff with hunk numbers and working-file line numbers. Name slices by line numbers (`--lines` in Phase 4): they come from the working tree, which staging and committing leave alone, while hunk numbers shift each time a slice is staged or committed.

### Detect the Starting State

The working tree can be in any combination of these states. Detect which applies and adapt accordingly:

**All unstaged** -- `git diff --cached` is empty, `git diff` has content. This is the simplest case: analyze all changes and decompose freely.

**All staged** -- `git diff` is empty, `git diff --cached` has content. The user has already staged everything. Analyze the staged set. If it forms one coherent change, confirm and commit. If it mixes concerns, propose unstaging and restaging into separate commits.

**Mixed staged and unstaged** -- Both `git diff` and `git diff --cached` have content. The user has intentionally staged some changes. Treat the staged set as the user's intended first commit unless analysis reveals it mixes unrelated concerns. Analyze unstaged changes separately for additional commits.

**Partially staged files** -- The same file appears in both `git diff` and `git diff --cached`. This means some hunks in that file are staged and some are not. Inspect each side separately with `git diff --cached <file>` and `git diff <file>`. If the staged hunks form a coherent logical change, respect that split. If not, propose restaging.

**Untracked files** -- Shown in `git status` output. Include them in the analysis -- they often belong with related tracked changes (e.g., a new test file alongside a new implementation file).

**Clean tree** -- Nothing to commit. Inform the user and stop.

## Phase 2: Analyze and Group

Read every changed file to understand what each change does. Grouping decisions depend on understanding intent, not just which files were touched.

### Grouping Heuristics

Changes naturally cluster around these categories:

| Category    | What belongs here                                  |
| ----------- | -------------------------------------------------- |
| Feature     | New behavior, new files implementing functionality |
| Bug fix     | Corrections to incorrect behavior                  |
| Refactor    | Restructuring without behavior change              |
| Test        | Test coverage additions or updates                 |
| Docs        | Documentation-only changes                         |
| Style       | Formatting, whitespace, linting fixes              |
| Config/deps | Build config, tooling, dependency changes          |

### Why Separate These Categories

Mixing categories in a single commit creates problems that compound over time:

- **Refactoring + behavior change** in one commit means `git bisect` cannot distinguish "this commit restructured code" from "this commit introduced a bug." Separating them lets each commit be verified independently -- the refactor should pass the same tests before and after, and the behavior change is the only commit that alters test expectations.

- **Formatting + logic** in one commit buries meaningful changes in noise. A reviewer scanning a 200-line diff of whitespace fixes might miss the one line that actually changes behavior.

- **Implementation + tests** are often fine together for small changes, but separating them for larger work makes the test commit a clear statement of "here is what this feature should do" independent of how it's implemented.

### Keeping Things Together

Not everything should be split. Changes that form one logical unit belong in one commit, even if they span multiple files:

- A function rename that updates the definition and all call sites is one commit
- A new API endpoint with its route, handler, and validation is one commit
- A bug fix that changes a condition and updates the test that caught it is one commit

The test: if you reverted half the changes, would the codebase be in a broken or inconsistent state? If yes, those changes belong together.

### Identifying Intra-File Splits

When a single file contains changes for multiple logical concerns:

1. Run `git diff <file>` and examine each hunk
2. Determine which logical group each hunk belongs to
3. Mark the file for partial staging in the commit plan (Phase 4 handles the mechanics)

## Phase 3: Propose

Present the commit plan before executing anything. Format the plan at file-level by default, and include hunk-level detail only when a file needs to be split across commits:

```
Commit plan (N commits):

1. <type>(<scope>): <brief description>
   Files: file1.py, file2.py

2. <type>(<scope>): <brief description>
   Files: file3.py
   Partial: file1.py (lines 10-25 per `show` -- the remaining changes go in commit 1)

3. ...
```

Include:

- The **order** commits will be created (dependencies first)
- Which files go in each commit
- When intra-file splits are needed, which line ranges (as `show` numbers them) go where -- not hunk numbers, which shift after each commit
- A brief description of each commit's purpose (this is a preview, not the final message)

If the user's current staging mixes concerns, include restaging steps in the plan:

```
Restaging needed:
- Unstage file3.py (belongs in commit 2, not commit 1)
```

Wait for user approval before proceeding. If the user requests changes, revise and re-present.

## Phase 4: Execute

After the user approves the plan, execute all commits sequentially without pausing between them.

For large splits where the approved plan already fixes every commit message and file slice, `python3 ${CLAUDE_SKILL_DIR}/scripts/slice-path.py plan <split.json>` can stage and commit the whole sequence from one JSON file (format in `slice-path.py --help`; `--dry-run` prints every commit's exact diff). It needs a clean index and can't take binary files or submodules (make a commit that includes one with the per-commit loop below), and it resolves every selector against the diff as it stands when the plan starts, so `show` numbers hold for every commit and a line two commits both claim is an error. If a hook fails (exit 5), the index goes back to how it was and the commits so far stay: report the error to the user, and once the cause is fixed, rerun the same command. If nothing in the plan's files changed, it carries on from where it stopped (rerunning a finished plan does nothing). If the fix edited them, it plans afresh from the edited files when no commit had landed yet; once some had, it exits 6 -- then run it with `--abandon` and write a plan for what's left. Write the messages first (Step B) so the JSON carries final text. Otherwise follow the per-commit loop below.

### Sequencing

Order commits so earlier ones do not depend on later ones:

1. Config/dependency changes -- infrastructure that other code relies on
2. Refactoring -- restructuring that new code builds upon
3. Implementation -- features or fixes
4. Tests -- coverage for the implementation
5. Documentation -- docs reflecting the new state
6. Style/formatting -- cosmetic cleanup

Independent changes within the same category can go in any order.

### For Each Commit

#### Step A: Stage

**Whole-file staging** (most common):

```bash
git add file1.py file2.py
```

**Restaging** (when the user's existing staging mixes concerns):

```bash
git reset HEAD file3.py          # Unstage file that belongs elsewhere
git add file1.py file2.py        # Stage what belongs in this commit
```

**Intra-file partial staging** (when a file must be split across commits):

Do not use `git add -p` and do not hand-write selective patches. Use the `stage` subcommand of `scripts/slice-path.py` (bundled with this skill), run from inside the repo. Each call stages on top of whatever is already staged:

```bash
# 1. Number the hunks and working-file lines
python3 ${CLAUDE_SKILL_DIR}/scripts/slice-path.py show <file>

# 2. Preview what would be staged, touching nothing
python3 ${CLAUDE_SKILL_DIR}/scripts/slice-path.py stage <file> --dry-run --lines 40-58

# 3. Stage the slice (no -m -- the commit happens in Step C)
python3 ${CLAUDE_SKILL_DIR}/scripts/slice-path.py stage <file> --lines 40-58

# 4. Verify exactly the right changes are staged
git diff --cached <file>
```

Selectors (repeat them to take several slices in one call; the full list is in `slice-path.py --help`):

- `--lines A-B` takes the change lines at working-file lines A..B as `show` numbers them, and is the most precise choice for a whole function. A deleted line carries the number of the line it sat above, so a range over a replaced line takes both sides.
- For a whole hunk, give `--lines` the range in its `show` header (`[hunk 2] lines 7-13` → `--lines 7-13`). `stage` refuses `--hunk`, because each stage renumbers the hunks left.
- `--add TEXT` / `--del TEXT` take added / deleted lines starting with TEXT, indentation ignored. The flag supplies the sign: `--del old_call`, not `--del '-old_call'`. Add `--block` to take both sides of a replaced line (`--add new_call --block` for a rename), or `--follow N` for the next N lines of the same sign -- but `--follow` runs on into any code added right after, so prefer `--lines` for a function.
- `--regex RE` matches the line with its `+`/`-` sign; `--all` takes every change, mode changes included.
- A value that starts with `-` needs the `=` form: `--del=-x`.

A selector that matches nothing fails with exit 3 and stages nothing; compare its text with `show`. Adding lines after a final line that has no newline also stages that line's newline fix, which `stage` reports as implied; in a plan, a later commit can't take that fix again. A file's mode change (`chmod +x`) goes with its first slice, which `stage` reports as `(and its mode, ...)`. To leave it for a later commit, reset the staged mode with `git update-index --cacheinfo 100644,"$(git rev-parse :<file>)",<file>` (not `--chmod`, which restages the whole file), and the next slice carries it; a plan always puts it in the first commit that takes the file's lines. Untracked files slice the same way, with no `git add -N`. Binary files, submodules and ignored files are refused with exit 4 -- stage those with `git add`.

Staging and committing leave the working tree untouched, so later commits rerun `stage` with the plan's line ranges to peel off the next piece. If the working tree does change mid-sequence (a hook's fix, an edit of your own), rerun `show` and re-derive the ranges before the next `stage`, and check that its dry-run still matches the plan. After staging, verify with `git diff --cached` that the staged content matches the plan.

If the bundled script is missing or broken, fall back to hand-slicing: export `git diff <file>` to a temp patch, keep only the header and the desired `@@` hunks, apply with `git apply --cached`, and delete the temp files.

#### Step B: Write Commit Message

Delegate to the `writing-conventional-commits` skill for message formatting. That skill handles type selection, scope derivation, description in imperative mood, body when needed, and footer references.

Provide it with the staged diff context so it can write an accurate message.

#### Step C: Commit

```bash
git commit -m "$(cat <<'EOF'
<message from conventional-commits skill>
EOF
)"
```

#### Step D: Verify

```bash
git diff --cached    # Should be empty after a successful commit
```

Confirm the commit succeeded before proceeding to the next one. If a pre-commit hook fails, stop the sequence and report the error to the user -- do not continue with remaining commits.

## Phase 5: Confirm

After all commits are created, show a detailed summary:

```bash
git log --oneline -N    # The N commits just created
```

Report for each commit:

- Hash and message
- Files changed

Then show `git status` for any remaining untracked or modified files that were intentionally excluded from the plan.

## Guardrails

- **Secrets**: Skip files matching `.env`, `credentials.*`, `*.key`, `*.pem`, or similar patterns. Warn the user if such files appear in the working tree.
- **No force-push**: This skill creates local commits only.
- **Preserve user intent**: If the user has already staged specific changes, respect that grouping unless it clearly mixes concerns -- in which case, propose restaging rather than silently changing it.
- **Valid state per commit**: Each commit should leave the codebase in a consistent state. If splitting would create a commit where staged code references something not yet committed (e.g., a function call without the function definition), merge those changes into a single commit.
