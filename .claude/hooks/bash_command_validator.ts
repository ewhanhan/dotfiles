#!/usr/bin/env bun
/**
 * Claude Code Hook: Bash Command Validator
 * =========================================
 * PreToolUse hook for the Bash tool that validates commands against rules.
 * Suggests modern CLI alternatives (rg instead of grep, fd instead of find).
 *
 * Registration in ~/.claude/settings.json:
 * {
 *   "hooks": {
 *     "PreToolUse": [{
 *       "matcher": "Bash",
 *       "hooks": [{
 *         "type": "command",
 *         "command": "~/.claude/scripts/bash_command_validator.ts"
 *       }]
 *     }]
 *   }
 * }
 */

import { readFileSync } from "fs";

interface HookInput {
  tool_name: string;
  tool_input: {
    command?: string;
  };
}

const VALIDATION_RULES: [RegExp, string][] = [
  [
    /^grep\b(?!.*\|)/,
    "Use 'rg' (ripgrep) instead of 'grep' for better performance and features",
  ],
  [
    /\|\s*grep\b/,
    "Use 'rg' (ripgrep) instead of piped grep for better performance. Try: rg 'pattern' file",
  ],
  [
    /^find\b/,
    "Use 'fd' instead of 'find' for better performance and simpler syntax",
  ],
];

function validateCommand(command: string): string[] {
  return VALIDATION_RULES.filter(([pattern]) => pattern.test(command)).map(
    ([, message]) => message,
  );
}

function main() {
  let input: HookInput;
  try {
    input = JSON.parse(readFileSync(0, "utf-8"));
  } catch {
    console.error("Error: Invalid JSON input");
    process.exit(1);
  }

  if (input.tool_name !== "Bash") {
    process.exit(0);
  }

  const command = input.tool_input?.command || "";
  if (!command) {
    process.exit(0);
  }

  const issues = validateCommand(command);
  if (issues.length > 0) {
    issues.forEach((msg) => console.error(`• ${msg}`));
    // Exit code 2 blocks tool call and shows stderr to Claude
    process.exit(2);
  }
}

main();
