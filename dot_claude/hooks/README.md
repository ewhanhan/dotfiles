# Hooks

Claude Code hooks for skill auto-activation.

---

## What Are Hooks?

Hooks are scripts that run at specific points in Claude's workflow:

- **UserPromptSubmit**: When user submits a prompt
- **PreToolUse**: Before a tool executes
- **PostToolUse**: After a tool completes
- **Stop**: When Claude finishes responding

**Key capability:** Hooks can modify prompts, block actions, and track state.

---

## Current Hook

### skill-activation-prompt (UserPromptSubmit)

**Purpose:** Suggests relevant skills based on user prompts

**How it works:**

1. Reads `~/.claude/skills/skill-rules.json`
2. Matches user prompt against keyword and intent pattern triggers
3. Groups matches by priority (critical, high, medium, low)
4. Injects skill suggestions into Claude's context

**Registration:** Already configured in `~/.claude/settings.json`:

```json
{
  "hooks": {
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/skill-activation-prompt.ts"
          }
        ]
      }
    ]
  }
}
```

**Dependencies:**

```bash
cd ~/.claude/hooks
bun install
```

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
