---
description: Audit and sync skill-rules.json with available skills
allowed-tools: Read, Edit, Bash(fd:*), AskUserQuestion, Glob, Grep
argument-hint: [--apply]
---

# Skill Rules Synchronization

Audit the skill activation system and synchronize skill-rules.json with available skills.

## Context

The skill activation hook (`~/.claude/hooks/skill-activation-prompt.ts`) matches user prompts against rules in `skill-rules.json` and suggests relevant skills.

**Skills vs Commands — Critical Distinction:**

| Type        | Structure                 | Example                         |
| ----------- | ------------------------- | ------------------------------- |
| **Skill**   | Directory with `SKILL.md` | `~/.claude/skills/foo/SKILL.md` |
| **Command** | Standalone `.md` file     | `~/.claude/commands/foo.md`     |

The `<available_skills>` section in system context lists **both**, but skill-rules.json should only track **actual skills** (things with SKILL.md files).

**Two-layer rule system:**

1. User rules: `~/.claude/skills/skill-rules.json` (base)
2. Project rules: `${CLAUDE_PROJECT_DIR}/.claude/skills/skill-rules.json` (overlay)

## Task

### Phase 1: Discover Available Skills (Source of Truth)

Find actual skills by locating SKILL.md files, then validate against `<available_skills>`.

**Step 1: File Discovery**

**User skills:**

- Pattern: `~/.claude/skills/*/SKILL.md`
- Skill name: directory name (e.g., `writing-conventional-commits`)

**Plugin skills:**

- Use `fd` to find: `fd -t f "SKILL.md" ~/.claude/plugins/cache`
- Extract from path: `.../plugins/cache/{org}/{plugin}/{version}/skills/{skill-name}/SKILL.md`
- Skill name format: `plugin-name:skill-name`

**Step 2: Validate Against `<available_skills>`**

Cross-reference discovered skills with the `<available_skills>` section in your system context:

- **Invocable**: SKILL.md exists AND appears in `<available_skills>` → include in skill list
- **Not loaded**: SKILL.md exists but NOT in `<available_skills>` → skip (plugin not active for this project)

Build a mapping of validated skill names → SKILL.md paths (used later for sync).

### Phase 2: Context Detection

Determine the target file:

1. Check if `${CLAUDE_PROJECT_DIR}/.claude/skills/skill-rules.json` exists

**PROJECT MODE** (if file exists):

- Target: `${CLAUDE_PROJECT_DIR}/.claude/skills/skill-rules.json`

**USER MODE** (otherwise):

- Target: `~/.claude/skills/skill-rules.json`

### Phase 3: Comparison

Read the target skill-rules.json and compare against discovered skills from Phase 1:

1. **Missing skills** — Discovered but not in skill-rules.json
   - Has SKILL.md and appears in `<available_skills>`, but has no trigger rules

2. **Orphaned entries** — In skill-rules.json but not invocable
   - Reference skills that no longer exist

3. **Matched skills** — In both
   - Properly configured

### Phase 4: Report

```
=== SKILL RULES AUDIT ===

TARGET: /path/to/skill-rules.json

MISSING (have SKILL.md + in <available_skills> but no trigger rules):
  - plugin-dev:hook-development
  - plugin-dev:mcp-integration
  ...

ORPHANED (in skill-rules.json but not invocable):
  - some-removed-skill
  ...

MATCHED (properly configured):
  - plugin-dev:skill-development ✓
  - writing-conventional-commits ✓
  ...

Summary: X missing, Y orphaned, Z matched
```

### Phase 5: Sync (only if --apply argument provided)

If `$ARGUMENTS` contains `--apply`:

1. **For each missing skill:**
   - Use the path mapping from Phase 1 to locate the SKILL.md file
   - Read the full SKILL.md content
   - Analyze the frontmatter `description` for trigger phrases
   - Examine the skill body for key concepts and terminology
   - Generate optimal `promptTriggers`:
     - `keywords`: Extract quoted trigger phrases + key terms
     - `intentPatterns`: Create regex patterns for user invocations
   - Set priority: `high` for domain skills
   - Show the proposed JSON entry

2. **For each orphaned entry:**
   - Show the entry that will be removed

3. **Show full dry-run diff** of proposed changes

4. **Ask for confirmation** using AskUserQuestion:
   - "Apply these changes to skill-rules.json?"
   - Options: "Yes, apply changes" / "No, cancel"

5. Only write changes after explicit user confirmation

## Important Guidelines

- **SKILL.md file discovery + `<available_skills>` validation** determines what skills exist and are invocable
- `<available_skills>` alone is unreliable — it contains both skills and commands
- Never modify skill-rules.json without showing the dry-run first
- Ensure generated JSON uses escaped quotes (`\"`) not smart quotes
- Skill names must exactly match the format in `<available_skills>`
