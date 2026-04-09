/**
 * PreToolUse hook that validates Agent tool call prompts for required XML
 * structural blocks before execution. When blocks are missing, returns
 * permissionDecision "ask" — Claude Code shows the user a dialog listing
 * what's missing, and the user can approve (proceed anyway) or deny
 * (the tool call is blocked). This fires on every Agent dispatch.
 * The only skip condition is a missing/empty prompt (safety guard
 * for malformed input).
 *
 * Rules enforced: ~/.claude/CLAUDE.md <subagent_prompting> section,
 * specifically <default_prompt_structure> (universal requirements
 * including grounding_rules for research — Explore/Plan types).
 *
 * WHY THIS EXISTS:
 * CLAUDE.md is passive context — Claude reads it but doesn't reliably
 * follow it. This hook is the only enforcement mechanism that can
 * intercept an Agent tool call before execution. Without it, prompt
 * structure rules are aspirational, not enforced.
 *
 * FAIL-OPEN IS INTENTIONAL:
 * The catch block allows on error (with stderr logging). A broken
 * validation hook should not block all agent dispatch — that would be
 * worse than missing validation. Do not change this to fail-closed.
 *
 * NO BYPASSES BY DESIGN:
 * Length thresholds and agent-type skip-lists were removed because they
 * created silent validation bypasses. Do not re-add them. The CLAUDE.md
 * rules make no exceptions — if a prompt is too short for structure, it
 * shouldn't be an Agent call (<subagent_dispatch> says to prefer direct
 * tool calls for simple lookups). If an agent type "doesn't need"
 * structure, that's the same reasoning that led to the compliance
 * failure this hook was built to prevent.
 *
 * WHAT THIS VALIDATES vs WHAT IT DOESN'T:
 * Validates:
 *   - <task> with >=10 chars content
 *   - <compact_output_contract> or <structured_output_contract>
 *   - <default_follow_through_policy>
 *   - <grounding_rules> or <citation_rules> (only for Explore/Plan
 *     subagent_type — these are Claude Code's research-oriented agents)
 * Does NOT validate:
 *   - Content quality (a <task>aaaaaaaaaa</task> passes)
 *   - Task-specific blocks from <task_specific_blocks> in CLAUDE.md
 *     (verification_loop, action_safety, etc. — heuristic task-type
 *     detection has too high a false-positive rate)
 *
 * SOURCE OF TRUTH:
 * This file is managed by chezmoi. Edit the source at:
 *   ~/.local/share/chezmoi/home/dot_claude/hooks/validate-agent-prompt.ts
 * Direct edits to ~/.claude/hooks/ will be overwritten on chezmoi apply.
 * Hook registration lives in chezmoi data, not settings.json directly:
 *   ~/.local/share/chezmoi/home/.chezmoidata/claude.toml (hooks.PreToolUse)
 *
 * TESTING:
 *   echo '{"session_id":"t","transcript_path":"/tmp/t","cwd":"/tmp","permission_mode":"default","hook_event_name":"PreToolUse","tool_use_id":"t","tool_name":"Agent","tool_input":{"prompt":"no tags here","description":"t"}}' | bun ~/.claude/hooks/validate-agent-prompt.ts
 *   # Expected: permissionDecision "ask", missing <task>, output contract, <default_follow_through_policy>
 */

// --- Types (verified against code.claude.com/docs/en/hooks) ---

type BaseHookFields = {
  session_id: string;
  transcript_path: string;
  cwd: string;
  permission_mode: string;
  hook_event_name: 'PreToolUse';
  tool_use_id: string;
  agent_id?: string;
  agent_type?: string;
};

type AgentToolInput = {
  prompt: string;
  description: string;
  subagent_type?: string;
  model?: string;
};

type AgentHookInput = BaseHookFields & {
  tool_name: 'Agent';
  tool_input: AgentToolInput;
};

type OtherHookInput = BaseHookFields & {
  tool_name: string;
  tool_input: Record<string, unknown>;
};

type HookInput = AgentHookInput | OtherHookInput;

type HookOutput = {
  hookSpecificOutput: {
    hookEventName: 'PreToolUse';
    permissionDecision: 'allow' | 'ask';
    permissionDecisionReason?: string;
  };
};

// --- Configuration ---

const MIN_TAG_CONTENT_LENGTH = 10;

/** Agent types that are research/exploration — require grounding tags */
const RESEARCH_TYPES = new Set(['Explore', 'Plan']);

// --- Validation ---

function hasTagWithContent(prompt: string, tag: string): boolean {
  return new RegExp(
    `<${tag}[\\s>][\\s\\S]{${MIN_TAG_CONTENT_LENGTH},}?<\\/${tag}>`,
  ).test(prompt);
}

function hasAnyTagWithContent(prompt: string, tags: string[]): boolean {
  return tags.some(t => hasTagWithContent(prompt, t));
}

function allow(): HookOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'allow',
    },
  };
}

function ask(reason: string): HookOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'ask',
      permissionDecisionReason: reason,
    },
  };
}

function isAgentInput(input: HookInput): input is AgentHookInput {
  return input.tool_name === 'Agent';
}

// --- Main ---

async function main(): Promise<void> {
  try {
    const input: HookInput = JSON.parse(await Bun.stdin.text());

    if (!isAgentInput(input)) {
      console.log(JSON.stringify(allow()));
      return;
    }

    const { prompt, subagent_type } = input.tool_input;

    if (!prompt) {
      console.error(
        '[validate-agent-prompt] No prompt in tool_input, skipping',
      );
      console.log(JSON.stringify(allow()));
      return;
    }

    const missing: string[] = [];

    if (!hasTagWithContent(prompt, 'task')) {
      missing.push('<task>');
    }

    if (
      !hasAnyTagWithContent(prompt, [
        'compact_output_contract',
        'structured_output_contract',
      ])
    ) {
      missing.push('<compact_output_contract> or <structured_output_contract>');
    }

    if (!hasTagWithContent(prompt, 'default_follow_through_policy')) {
      missing.push('<default_follow_through_policy>');
    }

    if (
      subagent_type &&
      RESEARCH_TYPES.has(subagent_type) &&
      !hasAnyTagWithContent(prompt, ['grounding_rules', 'citation_rules'])
    ) {
      missing.push('<grounding_rules> or <citation_rules>');
    }

    if (missing.length === 0) {
      console.log(JSON.stringify(allow()));
      return;
    }

    console.log(
      JSON.stringify(
        ask(
          `Subagent prompt missing required blocks (CLAUDE.md <subagent_prompting>):\n` +
            missing.map(m => `  - ${m}`).join('\n') +
            `\n\nAlso check: out-of-scope boundary, compressed output length.`,
        ),
      ),
    );
  } catch (err) {
    console.error(
      `[validate-agent-prompt] Hook error, allowing by default: ${err}`,
    );
    console.log(JSON.stringify(allow()));
  }
}

main().catch(err => {
  console.error(`[validate-agent-prompt] Unhandled error: ${err}`);
  process.exit(0);
});
