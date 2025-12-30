# Git Commands Reference

Commands for commit workflow. Optimized for non-interactive execution.

> **Note on ⚠️ TTY markers**: Commands marked "TTY" require interactive terminal input (prompts, editors). Claude Code cannot use these in automated workflows. Use non-interactive alternatives when scripting.

## Table of Contents

- [Staging Commands](#staging-commands)
- [Commit Commands](#commit-commands)
- [Review Commands](#review-commands)
- [Splitting Commits](#splitting-commits)
- [Amending and Fixing](#amending-and-fixing)
- [Interactive Rebase](#interactive-rebase)

---

## Staging Commands

| Command                   | Use When                                    |
| ------------------------- | ------------------------------------------- |
| `git add <file>`          | Stage specific file                         |
| `git add <file1> <file2>` | Stage multiple specific files               |
| `git add .`               | Stage all changes in current directory      |
| `git add -u`              | Stage only tracked files (ignore new files) |
| `git add -p <file>`       | Stage partial file (hunk selection) ⚠️ TTY  |

### Unstaging

| Command                       | Use When                      |
| ----------------------------- | ----------------------------- |
| `git restore --staged <file>` | Unstage specific file         |
| `git restore --staged .`      | Unstage all files             |
| `git reset -p`                | Unstage specific hunks ⚠️ TTY |

### Interactive Staging ⚠️ Requires TTY

`git add -p` opens interactive hunk selector.

**Hunk options:** `y`=stage, `n`=skip, `s`=split smaller, `q`=quit

**If TTY unavailable:** Use `git add <file>` for whole files.

---

## Commit Commands

| Command                             | Use When                     |
| ----------------------------------- | ---------------------------- |
| `git commit -m "msg"`               | Single-line commit message   |
| `git commit -m "subj" -m "body"`    | Commit with body paragraph   |
| `git commit -am "msg"`              | Stage tracked files + commit |
| `git commit --allow-empty -m "msg"` | Empty commit (CI triggers)   |
| `git commit --no-verify -m "msg"`   | Skip pre-commit hooks        |
| `git commit -S -m "msg"`            | GPG-signed commit            |

### Multi-line Messages

```bash
# Multiple body paragraphs
git commit -m "subject" -m "first paragraph" -m "second paragraph"

# Using heredoc (shell)
git commit -F - <<EOF
feat(auth): add OAuth2 login

Implements Google and GitHub OAuth providers.
Includes token refresh handling.

Closes #123
EOF
```

### Metadata Options

| Option                         | Purpose                      |
| ------------------------------ | ---------------------------- |
| `--author="Name <email>"`      | Override commit author       |
| `--date="2024-01-15 10:30:00"` | Override commit date         |
| `--dry-run`                    | Show what would be committed |

---

## Review Commands

Commands for reviewing changes before committing.

| Command                         | Purpose                     |
| ------------------------------- | --------------------------- |
| `git status`                    | Show working tree status    |
| `git diff`                      | Working directory vs staged |
| `git diff --cached`             | Staged vs last commit       |
| `git diff --cached --stat`      | Staged changes summary      |
| `git diff --cached --check`     | Check for whitespace errors |
| `git diff --cached --name-only` | List staged files           |
| `git log --oneline -5`          | Recent commits for context  |

---

## Splitting Commits

### Decision Table

| Method          | Use When                                 | TTY Required |
| --------------- | ---------------------------------------- | ------------ |
| Mixed Reset     | Changes span files, exclude by file      | No           |
| Interactive Add | Changes in same file, need hunk control  | Yes          |
| Stash           | Preserve unrelated unstaged work         | No           |
| Rebase          | Commit already made, split retroactively | Yes          |

**Default choice:** Mixed Reset (works without TTY)

### Method 1: Mixed Reset (Recommended)

```bash
git add .
git restore --staged <file-for-later>
git commit -m "first change"
git add <file-for-later>
git commit -m "second change"
```

### Method 2: Interactive Add ⚠️ TTY

```bash
git add -p <file>
# Select hunks to stage
git commit -m "first change"
git add -p <file>
git commit -m "second change"
```

### Method 3: Stash

```bash
git add -p
git stash --keep-index
git commit -m "first change"
git stash pop
git add .
git commit -m "second change"
```

Include untracked files: `git stash --keep-index -u`

### Method 4: Rebase ⚠️ TTY

Split an already-made commit:

```bash
git rebase -i HEAD~1
# Change 'pick' to 'edit'
git reset HEAD~1
git add -p
git commit -m "first part"
git add .
git commit -m "second part"
git rebase --continue
```

---

## Amending and Fixing

| Command                                      | Use When                          |
| -------------------------------------------- | --------------------------------- |
| `git commit --amend -m "new msg"`            | Change last commit message        |
| `git commit --amend --no-edit`               | Add staged changes to last commit |
| `git commit --amend --author="Name <email>"` | Fix author                        |
| `git commit --fixup=<commit>`                | Create fixup for older commit     |

### Amend Safety ⚠️

**DANGER**: Never amend commits that have been pushed to shared branches.

- Amending rewrites history (creates new commit hash)
- Others who pulled the original commit will have conflicts
- Requires `--force` push, which can destroy teammates' work

**Safe to amend**: Only unpushed commits on your local branch.

### Reset Options

| Command                   | Effect                             |
| ------------------------- | ---------------------------------- |
| `git reset --soft HEAD~1` | Undo commit, keep changes staged   |
| `git reset HEAD~1`        | Undo commit, keep changes unstaged |
| `git reset --hard HEAD~1` | Undo commit, discard changes ⚠️    |

### Fixup Workflow

```bash
git add <fix>
git commit --fixup=<target-commit>
git rebase -i --autosquash <base>
```

---

## Interactive Rebase ⚠️ TTY

Requires interactive editor. Use for history rewriting.

### Commands

```bash
git rebase -i HEAD~N          # Rebase last N commits
git rebase -i <commit>        # Rebase onto commit
git rebase --abort            # Cancel rebase
git rebase --continue         # Continue after edit/conflict
git rebase --skip             # Skip problematic commit
```

### Rebase Keywords

| Keyword  | Action                                 |
| -------- | -------------------------------------- |
| `pick`   | Use commit as-is                       |
| `reword` | Edit message only                      |
| `edit`   | Stop to amend                          |
| `squash` | Meld into previous, keep both messages |
| `fixup`  | Meld into previous, discard message    |
| `drop`   | Remove commit                          |

---

**Related Files:**

- [SKILL.md](SKILL.md) - Main skill documentation
- [COHESION_PATTERNS.md](COHESION_PATTERNS.md) - When to split commits
