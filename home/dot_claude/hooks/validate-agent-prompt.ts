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
 * including grounding_rules).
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
 * ENFORCEMENT SCOPE:
 * Two tiers — required blocks gate dispatch (return "ask"), recommended
 * blocks are piggybacked on required failures (mentioned in the reason
 * but don't trigger "ask" on their own). This maximizes feedback to
 * Claude without excessive prompting. Length thresholds and agent-type
 * skip-lists were removed previously — do not re-add them.
 *
 * WHAT THIS VALIDATES vs WHAT IT DOESN'T:
 * Required (gates dispatch):
 *   - <task> with >=10 chars content
 *   - <compact_output_contract> or <structured_output_contract>
 *   - <grounding_rules> or <citation_rules>
 * Recommended (piggybacked on required failures):
 *   - <default_follow_through_policy>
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
 *   # Expected: permissionDecision "ask", 3 required (✗) + 1 recommended (○)
 */

// Types — code.claude.com/docs/en/hooks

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

const MIN_TAG_CONTENT_LENGTH = 10;

type RuleLevel = 'required' | 'recommended';

type ValidationRule = {
  tags: ReadonlyArray<string>;
  description: string;
  level: RuleLevel;
};

const LEVEL_MARKER: Record<RuleLevel, string> = {
  required: '✗',
  recommended: '○',
};

const RULES = [
  {
    tags: ['task'],
    level: 'required',
    description:
      'the concrete job and the relevant repository or failure context',
  },
  {
    tags: ['compact_output_contract', 'structured_output_contract'],
    level: 'required',
    description: 'exact shape, ordering, and brevity requirements',
  },
  {
    tags: ['grounding_rules', 'citation_rules'],
    level: 'required',
    description:
      'required for review, research, or anything that could drift into unsupported claims',
  },
  {
    tags: ['default_follow_through_policy'],
    level: 'recommended',
    description:
      'what the subagent should do by default instead of asking routine questions',
  },
] as const satisfies ReadonlyArray<ValidationRule>;

function hasAnyTagWithContent(
  prompt: string,
  tags: ReadonlyArray<string>,
): boolean {
  return tags.some(tag =>
    new RegExp(
      `<${tag}(?:\\s[^>]*)?>[\\s\\S]{${MIN_TAG_CONTENT_LENGTH},}?<\\/${tag}>`,
    ).test(prompt),
  );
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

const TASK_SPECIFIC_CUE = `

Consider adding based on task type:
  - Coding or debugging: add <completeness_contract>, <verification_loop>, <missing_context_gating>
  - Review or adversarial review: add <dig_deeper_nudge>
  - Research or recommendation tasks: add <research_mode> and <citation_rules>
  - Write-capable tasks: add <action_safety> so the subagent stays narrow and avoids unrelated refactors`;

function isAgentInput(input: HookInput): input is AgentHookInput {
  return input.tool_name === 'Agent';
}

async function main(): Promise<void> {
  try {
    const input: HookInput = JSON.parse(await Bun.stdin.text());

    if (!isAgentInput(input)) {
      console.log(JSON.stringify(allow()));
      return;
    }

    const { prompt } = input.tool_input;

    if (!prompt) {
      console.error(
        '[validate-agent-prompt] No prompt in tool_input, skipping',
      );
      console.log(JSON.stringify(allow()));
      return;
    }

    const missing = RULES.filter(
      rule => !hasAnyTagWithContent(prompt, rule.tags),
    );
    const missingRequired = missing.filter(r => r.level === 'required');

    if (missingRequired.length === 0) {
      console.log(JSON.stringify(allow()));
      return;
    }

    const reason =
      missing.reduce((msg, rule) => {
        const tagList = rule.tags.map(t => `<${t}>`).join(' or ');
        return `${msg}\n  ${LEVEL_MARKER[rule.level]} ${tagList} — ${rule.description}`;
      }, `Required (${LEVEL_MARKER.required}) and recommended (${LEVEL_MARKER.recommended}) blocks missing from your Agent prompt:`) +
      TASK_SPECIFIC_CUE;

    console.log(JSON.stringify(ask(reason)));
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
