/**
 * Claude Code Hook: Bash Command Validator
 * =========================================
 * PreToolUse hook for the Bash tool that blocks commands using legacy CLI tools.
 * Enforces modern alternatives (rg instead of grep, fd instead of find).
 *
 * Registration in ~/.claude/settings.json:
 * {
 *   "hooks": {
 *     "PreToolUse": [{
 *       "matcher": "Bash",
 *       "hooks": [{
 *         "type": "command",
 *         "command": "bun ~/.claude/hooks/bash_command_validator.ts"
 *       }]
 *     }]
 *   }
 * }
 */

// --- Types ---

interface BashToolInput {
  readonly command?: string;
}

interface HookInput {
  readonly tool_name: string;
  readonly tool_input: BashToolInput;
}

interface ValidationRule {
  readonly name: string;
  readonly pattern: RegExp;
  readonly message: string;
}

// --- Type Guard ---

function isValidHookInput(obj: unknown): obj is HookInput {
  if (typeof obj !== "object" || obj === null) return false;
  const input = obj as Record<string, unknown>;
  if (typeof input.tool_name !== "string") return false;
  if (input.tool_input !== undefined && typeof input.tool_input !== "object")
    return false;
  return true;
}

// --- Validation Rules ---

const VALIDATION_RULES: readonly ValidationRule[] = [
  {
    name: "no-grep-standalone",
    pattern: /^\s*grep\b(?!.*\|)/,
    message:
      "Use 'rg' (ripgrep) instead of 'grep' for better performance and features",
  },
  {
    name: "no-grep-piped-in",
    pattern: /\|\s*grep\b/,
    message:
      "Use 'rg' (ripgrep) instead of piped grep for better performance. Try: rg 'pattern' file",
  },
  {
    name: "no-grep-piped-out",
    pattern: /^\s*grep\b.*\|/,
    message:
      "Use 'rg' (ripgrep) instead of 'grep' for better performance and features",
  },
  {
    name: "no-find",
    pattern: /^\s*find\b/,
    message:
      "Use 'fd' instead of 'find' for better performance and simpler syntax",
  },
];

// --- Core Logic ---

function validateCommand(command: string): ValidationRule[] {
  return VALIDATION_RULES.filter((rule) => rule.pattern.test(command));
}

function formatViolations(violations: ValidationRule[]): string {
  return violations
    .map((rule) => `**[${rule.name}]**\n${rule.message}`)
    .join("\n\n");
}

// --- Main ---

async function main(): Promise<void> {
  // Read stdin - Claude Code hooks receive input via stdin as JSON
  let rawInput: string;
  try {
    rawInput = (await Bun.stdin.text()).trim();
  } catch (err) {
    console.error(
      `Error: Failed to read stdin: ${err instanceof Error ? err.message : String(err)}`,
    );
    process.exit(1);
  }

  // Parse JSON
  let parsed: unknown;
  try {
    parsed = JSON.parse(rawInput);
  } catch (err) {
    const preview =
      rawInput.length > 100 ? `${rawInput.substring(0, 100)}...` : rawInput;
    console.error(
      `Error: Invalid JSON input: ${err instanceof Error ? err.message : String(err)}`,
    );
    console.error(`  Received: ${preview}`);
    process.exit(1);
  }

  // Validate input structure
  if (!isValidHookInput(parsed)) {
    console.error("Error: Hook input does not match expected structure");
    console.error(
      `  Expected: { tool_name: string, tool_input: { command?: string } }`,
    );
    process.exit(1);
  }

  const input = parsed;

  // Early exit if not a Bash tool (defensive check - matcher should handle this)
  if (input.tool_name !== "Bash") {
    process.exit(0);
  }

  const command = input.tool_input?.command;

  // No command to validate
  if (!command) {
    process.exit(0);
  }

  // Validate command against rules
  const violations = validateCommand(command);
  if (violations.length > 0) {
    // Output JSON to stdout for Claude Code to parse and display nicely
    // Exit 0 required for JSON parsing; permissionDecision: "deny" does the blocking
    const message = formatViolations(violations);
    const response = {
      hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "deny",
        permissionDecisionReason: message,
      },
      systemMessage: message,
    };
    console.log(JSON.stringify(response));
    process.exit(0);
  }
}

main().catch((err) => {
  console.error("Error in bash_command_validator hook:", err);
  process.exit(1);
});
