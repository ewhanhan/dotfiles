# Hooks Configuration Guide

This guide explains how to configure and customize the hooks system.

---

## Current Setup

| Component    | Value                               |
| ------------ | ----------------------------------- |
| Hook         | `skill-activation-prompt.ts`        |
| Runtime      | Bun                                 |
| Registration | `~/.claude/settings.json`           |
| Skill Rules  | `~/.claude/skills/skill-rules.json` |

---

## Installation

The hook is already registered. To install dependencies:

```bash
cd ~/.claude/hooks
bun install
```

To verify TypeScript compiles:

```bash
bun run check
```

---

## Customizing skill-activation-prompt

### How It Works

1. Reads skill rules from `~/.claude/skills/skill-rules.json`
2. Matches the user's prompt against trigger patterns
3. Groups matches by priority level
4. Outputs formatted suggestions to stdout

### Skill Rules Format

```json
{
  "version": "1.0",
  "skills": {
    "skill-name": {
      "type": "domain",
      "enforcement": "suggest",
      "priority": "high",
      "promptTriggers": {
        "keywords": ["keyword1", "keyword2"],
        "intentPatterns": ["regex pattern"]
      }
    }
  }
}
```

### Priority Levels

| Priority   | Display     | Use Case             |
| ---------- | ----------- | -------------------- |
| `critical` | Required    | Security, compliance |
| `high`     | Recommended | Core workflows       |
| `medium`   | Suggested   | Helpful additions    |
| `low`      | Optional    | Nice-to-have         |

### Adding New Skill Triggers

Edit `~/.claude/skills/skill-rules.json`:

```json
{
  "skills": {
    "my-new-skill": {
      "type": "domain",
      "enforcement": "suggest",
      "priority": "high",
      "promptTriggers": {
        "keywords": ["trigger word"],
        "intentPatterns": ["(create|build).*?something"]
      }
    }
  }
}
```

---

## Creating New Hooks

### Step 1: Create the Script

Create a TypeScript file in `~/.claude/hooks/`:

```typescript
#!/usr/bin/env bun
import { readFileSync } from 'fs';

interface HookInput {
  session_id: string;
  transcript_path: string;
  cwd: string;
  prompt?: string;
  tool_name?: string;
  tool_input?: object;
}

async function main() {
  const input = readFileSync(0, 'utf-8');
  const data: HookInput = JSON.parse(input);

  // Your logic here
  // Output to stdout is injected into Claude's context
  console.log('Your message to Claude');

  process.exit(0);
}

main();
```

### Step 2: Register in settings.json

Add to `~/.claude/settings.json`:

```json
{
  "hooks": {
    "EVENT_TYPE": [
      {
        "matcher": "ToolPattern", // Optional: regex to filter
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/your-hook.ts"
          }
        ]
      }
    ]
  }
}
```

### Hook Event Types

| Event              | When It Fires              | Common Uses                       |
| ------------------ | -------------------------- | --------------------------------- |
| `UserPromptSubmit` | User sends a message       | Inject context, suggest skills    |
| `PreToolUse`       | Before tool executes       | Validate, block dangerous actions |
| `PostToolUse`      | After tool completes       | Track changes, trigger follow-ups |
| `Stop`             | Claude finishes responding | Cleanup, notifications            |
| `Notification`     | Claude sends notification  | External integrations             |

### Using Matchers

The `matcher` field filters which tools trigger `PreToolUse`/`PostToolUse`:

```json
{
  "matcher": "Edit|MultiEdit|Write",  // Triggers on file modifications
  "hooks": [...]
}
```

---

## Troubleshooting

### Hook Not Executing

1. **Check registration:** Verify hook is in `~/.claude/settings.json`
2. **Check Bun:** Run `bun --version` to confirm installation
3. **Check TypeScript:** Run `cd ~/.claude/hooks && bun run check`
4. **Check permissions:** Ensure the .ts file is readable

### Debugging Hooks

Add debug output to stderr (won't affect Claude):

```typescript
console.error('DEBUG: data =', JSON.stringify(data));
```

### Testing Hooks Manually

```bash
echo '{"prompt": "test prompt", "cwd": "/tmp"}' | bun run skill-activation-prompt.ts
```

---

## See Also

- [README.md](./README.md) - Hooks overview
- [skill-rules.json](../skills/skill-rules.json) - Skill trigger configuration
- [settings.json](../settings.json) - Hook registration
