---
name: commit
description: >
  Inspect staged and unstaged changes, then propose either a single
  conventional commit or an atomic multi-commit split and, after you confirm,
  create the commit(s). Invoke with /commit to turn a working tree into clean
  commits. Delegates message format to the writing-conventional-commits skill
  and decomposition to the atomic-commits skill.
disable-model-invocation: true
argument-hint: [optional scope or guidance]
allowed-tools:
  - Bash(git status *)
  - Bash(git diff *)
  - Bash(git log *)
  - Bash(git add *)
  - Bash(git commit *)
  - Bash(git reset *)
  - Skill(writing-conventional-commits)
  - Skill(atomic-commits)
---

# Commit

Turn the current working tree into clean commit(s): inspect the changes, propose the right shape, and commit only after the user confirms.

Standing rule: never run `git commit` until the user has explicitly approved the proposal via the **AskUserQuestion** tool — for both a single commit and a multi-commit split. This overrides any tendency of a delegated skill to commit on its own.

## Current changes

- Status (branch, upstream, all untracked files): !`git status -sb -uall`
- Staged summary (new/deleted/mode annotated): !`git diff --cached --compact-summary`
- Unstaged summary (new/deleted/mode annotated): !`git diff --compact-summary`
- Recent commits (for scope/style): !`git log --oneline -10`

Extra guidance (optional): $ARGUMENTS

## 1. Read the state

If there are no staged, unstaged, or untracked changes, say there's nothing to commit and stop.

The summaries above are file-level only. Before deciding, read the real hunks for anything whose intent isn't obvious from its path:

- `git diff HEAD` — all tracked changes
- `git diff --cached` — staged only
- `git diff` — unstaged only

Untracked files appear as `??` in status; read their contents directly, since a diff won't show them.

Respect existing staging as intentional: if the user has staged a subset, treat it as their intended first commit unless it plainly mixes unrelated concerns.

## 2. Decide: one commit or several — then delegate

**MANDATORY: ALWAYS INVOKE THE MATCHING SKILL BELOW. NEVER HAND-ROLL THE MESSAGE OR THE COMMIT SPLIT YOURSELF — NOT EVEN FOR A "TRIVIAL" ONE- OR TWO-FILE CHANGE.**

Count the distinct logical concerns across the changes you're considering, then hand the work to the matching skill. Invoking that skill is a required step in this workflow, not a suggestion you weigh against doing it yourself:

- **One logical change** → invoke the `writing-conventional-commits` skill to classify and draft the message, then propose a single commit.
- **Multiple concerns** (e.g. a bug fix + an unrelated refactor + tests for something else) → invoke the `atomic-commits` skill to produce the grouped, ordered commit plan.

Why this is non-negotiable: these skills are the single source of truth for message format and decomposition. Reproduce their logic by hand and your version silently drifts from the standard — which is the exact problem this skill exists to prevent. A change that "looks trivial" or touches only a file or two is not an exception; it's the cheapest case to delegate, not a reason to skip.

State that you're invoking the skill before you do it (e.g. "Invoking `atomic-commits`…") so a skipped handoff is visible rather than silent.

## 3. Propose, then commit on approval

**Single commit** — after `writing-conventional-commits` drafts the message, present it to the user with the **AskUserQuestion** tool: options `Commit`, `Edit message`, `Cancel` (the user can also type a free-form tweak via "Other"). Run `git commit` only when the returned choice is `Commit`; on `Edit message` or a free-form tweak, revise and ask again; on `Cancel`, stop. `writing-conventional-commits` only drafts the message — do the staging (if not already staged) and the commit here.

**Multiple commits** — invoke `atomic-commits` to produce the grouped, ordered commit plan, but stop before it stages or commits anything. Present that plan with the **AskUserQuestion** tool: options `Commit all`, `Edit plan`, `Cancel` (the user can also type a free-form tweak via "Other"). Let `atomic-commits` stage and create the commits only when the returned choice is `Commit all`; on `Edit plan` or a free-form tweak, revise and ask again; on `Cancel`, stop. Reuse `atomic-commits`' decomposition and staging mechanics — don't re-implement them — but keep the approval gate here.

Never `git add -A` blindly, and never bundle unrelated concerns into one commit. If restaging is needed mid-plan, ask before touching the index.
