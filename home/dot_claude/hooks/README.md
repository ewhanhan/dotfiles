# Hooks

Claude Code hooks for automating workflow tasks.

---

## What Are Hooks?

Hooks are scripts that run at specific points in Claude's workflow:

- **UserPromptSubmit**: When user submits a prompt
- **PreToolUse**: Before a tool executes
- **PostToolUse**: After a tool completes
- **Stop**: When Claude finishes responding

**Key capability:** Hooks can modify prompts, block actions, and track state.

---

## Adding New Hooks

To create a new hook:

1. **Create the script** in `~/.claude/hooks/` (TypeScript with Bun recommended)
2. **Read input from stdin** - hooks receive JSON with context
3. **Output to stdout** - content is injected into Claude's context
4. **Register in settings.json** under the appropriate event type

### Hook Input Format

```typescript
interface HookInput {
  session_id: string;
  transcript_path: string;
  cwd: string;
  prompt: string; // For UserPromptSubmit
  tool_name?: string; // For PreToolUse/PostToolUse
  tool_input?: object; // For PreToolUse/PostToolUse
}
```

### Example: PreToolUse Hook

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/my-bash-validator.ts"
          }
        ]
      }
    ]
  }
}
```

The `matcher` field filters which tools trigger the hook (supports regex).
