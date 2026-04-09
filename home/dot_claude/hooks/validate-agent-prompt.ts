/**
 * PreToolUse hook that validates Agent tool call prompts for required XML
 * structural blocks before execution. When required blocks are missing,
 * returns permissionDecision "deny" — Claude sees the reason directly
 * and can fix its prompt. When only recommended blocks are missing,
 * returns "allow" with additionalContext so Claude gets soft feedback
 * without prompting the user. This fires on every Agent dispatch.
 * The only skip condition is a missing/empty prompt (safety guard
 * for malformed input).
 *
 * Rules: ~/.claude/CLAUDE.md <subagent_prompting> section —
 * <default_prompt_structure> blocks are enforced,
 * <task_specific_blocks> are included as cues.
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
 * Two tiers — required blocks gate dispatch (return "deny" with reason
 * shown to Claude), recommended blocks return "allow" with
 * additionalContext when they're the only thing missing, or are
 * piggybacked on required failures in the deny reason. The deny path
 * also includes task-specific block cues from <task_specific_blocks>.
 * Length thresholds and agent-type skip-lists were removed previously
 * — do not re-add them.
 *
 * WHAT THIS VALIDATES vs WHAT IT DOESN'T:
 * Required (gates dispatch):
 *   - <task> with >=10 chars content
 *   - <compact_output_contract> or <structured_output_contract>
 *   - <grounding_rules> or <citation_rules>
 * Recommended (additionalContext on allow, piggybacked on deny):
 *   - <default_follow_through_policy>
 * Does NOT validate:
 *   - Content quality (a <task>aaaaaaaaaa</task> passes)
 *   - Task-specific blocks from <task_specific_blocks> in CLAUDE.md
 *     (verification_loop, action_safety, etc. — included as cues in
 *     the deny reason but not structurally validated)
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
 *   # Expected: permissionDecision "deny", 3 required (✗) + 1 recommended (○) + task-specific cues
 */

// Types — @anthropic-ai/claude-agent-sdk
// Source: code.claude.com/docs/en/agent-sdk/typescript

type BaseHookInput = {
  session_id: string;
  transcript_path: string;
  cwd: string;
  permission_mode?: string;
  agent_id?: string;
  agent_type?: string;
};

type PreToolUseHookInput = BaseHookInput & {
  hook_event_name: 'PreToolUse';
  tool_name: string;
  tool_input: unknown;
  tool_use_id: string;
};

type AgentToolInput = {
  prompt: string;
  description: string;
  subagent_type?: string;
  model?: string;
};

type AgentHookInput = PreToolUseHookInput & {
  tool_name: 'Agent';
  tool_input: AgentToolInput;
};

type PreToolUseHookOutput = {
  hookEventName: 'PreToolUse';
  permissionDecision?: 'allow' | 'deny' | 'ask' | 'defer';
  permissionDecisionReason?: string;
  updatedInput?: Record<string, unknown>;
  additionalContext?: string;
};

type HookOutput = {
  continue?: boolean;
  stopReason?: string;
  suppressOutput?: boolean;
  systemMessage?: string;
  hookSpecificOutput?: PreToolUseHookOutput;
};

type RuleLevel = 'required' | 'recommended';

type ValidationRule = {
  tags: ReadonlyArray<string>;
  description: string;
  level: RuleLevel;
};

const MIN_TAG_CONTENT_LENGTH = 10;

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

const TASK_SPECIFIC_CUE = `
Consider adding based on task type:
  - Coding or debugging: add <completeness_contract>, <verification_loop>, <missing_context_gating>
  - Review or adversarial review: add <dig_deeper_nudge>
  - Research or recommendation tasks: add <research_mode> and <citation_rules>
  - Write-capable tasks: add <action_safety> so the subagent stays narrow and avoids unrelated refactors`;

const ALLOW_HEADER = 'Recommended blocks missing from your Agent prompt:';
const DENY_HEADER = `Required (${LEVEL_MARKER.required}) and recommended (${LEVEL_MARKER.recommended}) blocks missing from your Agent prompt:`;
const INDENT = '  ';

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

function formatTags(rule: ValidationRule): string {
  return rule.tags.map(t => `<${t}>`).join(' or ');
}

function formatRule(rule: ValidationRule): string {
  return `${INDENT}${LEVEL_MARKER[rule.level]} ${formatTags(rule)} — ${rule.description}`;
}

function formatDenyReason(rules: ReadonlyArray<ValidationRule>): string {
  return [DENY_HEADER, ...rules.map(formatRule), TASK_SPECIFIC_CUE].join('\n');
}

function isAgentInput(input: PreToolUseHookInput): input is AgentHookInput {
  return input.tool_name === 'Agent';
}

function allow(additionalContext?: string): HookOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'allow',
      ...(additionalContext && { additionalContext }),
    },
  };
}

function deny(reason: string): HookOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'deny',
      permissionDecisionReason: reason,
    },
  };
}

function respond(result: HookOutput): void {
  console.log(JSON.stringify(result));
}

async function main(): Promise<void> {
  try {
    const input: PreToolUseHookInput = JSON.parse(await Bun.stdin.text());

    if (!isAgentInput(input)) {
      respond(allow());
      return;
    }

    const { prompt } = input.tool_input;

    if (!prompt) {
      respond(deny(formatDenyReason(RULES)));
      return;
    }

    const missing = RULES.filter(
      rule => !hasAnyTagWithContent(prompt, rule.tags),
    );
    const missingRequired = missing.filter(r => r.level === 'required');

    if (!missingRequired.length) {
      respond(
        allow(
          missing.length > 0 ?
            [ALLOW_HEADER, ...missing.map(formatRule)].join('\n')
          : undefined,
        ),
      );
      return;
    }

    respond(deny(formatDenyReason(missing)));
  } catch (err) {
    console.error(
      `[validate-agent-prompt] Hook error, allowing by default: ${err}`,
    );
    respond(allow());
  }
}

main().catch(err => {
  console.error(`[validate-agent-prompt] Unhandled error: ${err}`);
  process.exit(0);
});
