# Skills

Production-tested skills for Claude Code that auto-activate based on context.

---

## What Are Skills?

Skills are modular knowledge bases that Claude loads when needed. They provide:

- Domain-specific guidelines
- Best practices
- Code examples
- Anti-patterns to avoid

Skills activate via Claude Code's built-in plugin system and skill descriptions.

---

## Available Skills

### skill-developer (Meta-Skill)

**Purpose:** Creating and managing Claude Code skills

**Files:** 7 resource files (426 lines total)

**Use when:**

- Creating new skills
- Understanding skill structure
- Debugging skill activation

**Customization:** ✅ None - copy as-is

**[View Skill →](skill-developer/)**

---

## How to Add a Skill to Your Project

Copy a skill directory into your project's `.claude/skills/`:

```bash
cp -r source-skills/my-skill your-project/.claude/skills/
```

---

## Creating Your Own Skills

See the **skill-developer** skill for complete guide on:

- Skill YAML frontmatter structure
- Resource file organization
- Testing skill activation

**Quick template:**

```markdown
---
name: my-skill
description: What this skill does
---

# My Skill Title

## Purpose

[Why this skill exists]

## When to Use This Skill

[Auto-activation scenarios]

## Quick Reference

[Key patterns and examples]

## Resource Files

- [topic-1.md](resources/topic-1.md)
- [topic-2.md](resources/topic-2.md)
```

---

## Troubleshooting

### Skill isn't activating

**Check:**

1. Is skill directory in `.claude/skills/`?
2. Does the SKILL.md have a clear `description` in frontmatter?
3. Is the skill installed via a plugin or present in `.claude/skills/`?

**Debug:**

```bash
# Check skill exists
ls -la .claude/skills/
```
