# Hooks Configuration Guide

This guide explains how to configure and customize the hooks system.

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
echo '{"tool_name": "Write", "tool_input": {"file_path": "/tmp/test.ts"}, "cwd": "/tmp"}' | bun run auto-format.ts
```

---

## See Also

- [README.md](./README.md) - Hooks overview
