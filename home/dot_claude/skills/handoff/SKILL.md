---
name: handoff
description: Compact the current conversation into a handoff document so a fresh Claude session can pick up the work without losing context. Use when the user says "handoff", "continue this in a new session", "before I /clear", "we're running low on context", or otherwise wraps up a session with work remaining. Also use proactively near the end of long sessions when the user signals they want to continue later.
argument-hint: 'What will the next session be used for?'
allowed-tools: Bash(mkdir -p *) Bash(date *) Write
---

The reader is a fresh Claude with zero memory of this conversation. They will see only the handoff doc plus whatever they read from the repo. Write so they can pick up cold.

## Auto-captured context

These snapshots are taken at skill load. If the session has progressed since then, re-run the relevant commands at write time before filling in **Working context**.

- Project root: !`git rev-parse --show-toplevel 2>/dev/null || pwd`
- Branch: !`git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "(not a git repo)"`
- Working tree: !`git status --short 2>/dev/null || echo "(not a git repo)"`
- Recent commits: !`git log --oneline -10 2>/dev/null || echo "(not a git repo)"`
- Existing handoffs: !`ls -t "$(git rev-parse --show-toplevel 2>/dev/null || pwd)/.claude/handoffs/" 2>/dev/null | head -5 || echo "(none yet)"`

## Output location

Save to `<project-root>/.claude/handoffs/handoff-<UTC-timestamp>-<slug>.md` where:

- `<project-root>` is the path injected above (falls back to `pwd` outside a git repo)
- `<UTC-timestamp>` comes from `date -u +%Y%m%dT%H%M%SZ`
- `<slug>` is a 2-4 word kebab-case summary of the focus (e.g. `auth-bug`, `schema-design`); check the Existing handoffs list above to avoid duplicating a slug from earlier today

Create the directory with `mkdir -p .claude/handoffs/` if missing. Print the absolute path at the end of your response so the user can `@`-include it from the next session.

If any existing handoff covers the same focus, list it under **References** so the chain stays visible.

## Verify before writing

Injection captures coarse data. For load-bearing detail, verify with tools rather than recall:

- Confirm file paths with Read or Glob before listing them in Working context.
- Use Grep to find the actual code references for any claim in Pitfalls.
- If "Next steps" includes "fix X in Y", read Y so your description matches what's there.

A handoff that sends the next session chasing wrong paths is worse than one with fewer details.

If the injected `git status` shows untracked files whose names are sensitive (e.g. `.env.local`, secrets directories), do not list those filenames in the doc.

## Structure

Use these sections as a checklist. Include any where you have content; skip a section only when you genuinely have nothing to put under it.

- **Objective**: what the user is trying to accomplish, in their own words where possible
- **Current state**: what's done, what's in progress, where work paused
- **Next steps**: the concrete first action the next session should take
- **Open questions**: decisions pending that need the user's input
- **Working context**: branch, key files (absolute paths), relevant env state (running servers, open tunnels, etc.); start from the auto-captured values above and refresh anything that has changed
- **Suggested skills**: skills the next session should invoke, by name, with a reason
- **Pitfalls**: dead ends, things that didn't work, gotchas the next session would otherwise rediscover
- **References**: paths or URLs to PRDs, plans, ADRs, issues, commits, diffs, prior handoffs in this chain

Weight to the work. A debugging session usually needs "pitfalls" and "what's been ruled out" more than "open questions"; a design session is the opposite.

## What to leave out

Reference rather than duplicate when the source is stable and easy to find. If a referenced artifact's key takeaway is one or two sentences, restate it inline so the next session does not have to chase the link to act.

- Content already in PRDs, plans, ADRs, issues, commits, diffs: link by path or URL
- Verbose conversation logs and tool-call traces: capture the outcome, not the process
- Anything the next session can re-derive from the repo in seconds (file tree, package versions, etc.)

Err on the side of including load-bearing detail. A doc that's a little long but lets the next session start work is better than a tight one that triggers questions back to the user.

## Argument handling

If the slash-command argument is present, treat it as the focus of the next session and shape the doc around it. Examples:

- `ship the PR`: emphasize remaining checks, unresolved review comments, merge blockers
- `debug the flaky test`: emphasize what's been ruled out, the failure pattern, the next hypothesis to try
- `design the schema`: emphasize open questions and tradeoffs already discussed
