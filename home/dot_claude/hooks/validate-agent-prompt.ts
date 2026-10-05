/**
 * PreToolUse hook that validates Agent tool call prompts for required XML
 * structural blocks before execution. When required blocks are missing,
 * returns permissionDecision "deny" — Claude sees the reason directly
 * and can fix its prompt. When only recommended blocks are missing,
 * returns "allow" with additionalContext so Claude gets soft feedback
 * without prompting the user. This fires on every Agent dispatch.
 * Malformed input — a non-Agent call, unparseable JSON, or a tool_input
 * without a string prompt — is allowed through (fail-open). A genuinely
 * empty prompt string is denied with the full rule list.
 *
 * Rules: the canonical contract text is the <subagent_prompting> block in
 * DENY_HEADER below — <default_prompt_structure> blocks are enforced,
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
 * Required (gates dispatch), each satisfied by a block with >=10 chars of
 * trimmed content, counted up to that block's own closing tag:
 *   - <task>
 *   - <output_contract> or <structured_output_contract>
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

// Hook I/O and tool-input types are imported from the Claude Agent SDK so they
// stay aligned with upstream by construction, not by hand-mirroring. `import
// type` is erased at runtime, so this hook still runs standalone under bun with
// no runtime SDK dependency. To refresh after an SDK release:
// `bun update @anthropic-ai/claude-agent-sdk` then `bun run check`
// (bunx tsc --noEmit) — a shape change that breaks usage fails typecheck.
import type {
  PreToolUseHookInput,
  SyncHookJSONOutput,
} from '@anthropic-ai/claude-agent-sdk';
import type { AgentInput } from '@anthropic-ai/claude-agent-sdk/sdk-tools';

// Local narrowing: the SDK types tool_input as `unknown`; for an Agent call it
// is an AgentInput. Intersecting narrows both tool_name and tool_input.
type AgentHookInput = PreToolUseHookInput & {
  tool_name: 'Agent';
  tool_input: AgentInput;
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

// SYNC(subagent-prompt-contract): keep RULES aligned with
// validate-workflow-prompts.ts, whose local copy enforces the same contract
// on dynamic-workflow agent() prompts. That copy adds a workflow-local
// satisfiedBySchemaOption field (the Agent tool has no schema option);
// ignore it when diffing the two RULES arrays.
const RULES = [
  {
    tags: ['task'],
    level: 'required',
    description: 'the concrete job and context',
  },
  {
    tags: ['output_contract', 'structured_output_contract'],
    level: 'required',
    description: 'an exact specification appropriate to the task',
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
const DENY_HEADER = `
<subagent_prompting>
When you do dispatch, agents inherit nothing from your session — write prompts as if briefing someone who has never seen your conversation. Prompt subagents like an operator, not a collaborator. Keep prompts focused and block-structured with XML tags. State the problem with enough context that the agent can make judgment calls, not just follow instructions: the relevant file paths, what you already know or ruled out, what output you need, what's out of scope, and the level of detail the output should have. Vague delegation produces vague results because the agent has no way to fill in what you left out, but an agent that understands the goal generalizes better than one given a narrow checklist of steps.

<core_rules>
- Prefer one clear task per subagent run. Split unrelated asks into separate runs.
- Tell the subagent what done looks like. Do not assume it will infer the desired end state.
- Add explicit grounding and verification rules for any task where unsupported guesses would hurt quality.
- Prefer better prompt contracts over raising reasoning or adding long natural-language explanations.
- Use XML tags consistently so the prompt has stable internal structure.
</core_rules>

<default_prompt_structure>
- <task>: the concrete job and the relevant context.
- <output_contract>: an exact specification appropriate to the task.
- <default_follow_through_policy>: what the subagent should do by default instead of asking routine questions.
- <verification_loop> or <completeness_contract>: required for debugging, implementation, or risky fixes.
- <grounding_rules> or <citation_rules>: required for review, research, or anything that could drift into unsupported claims.
</default_prompt_structure>

<task_specific_blocks>
- Coding or debugging: add <completeness_contract>, <verification_loop>, and <missing_context_gating>.
- Review or adversarial review: add <grounding_rules>, <structured_output_contract>, and <dig_deeper_nudge>.
- Research or recommendation tasks: add <research_mode> and <citation_rules>. In <task>, include known authoritative sources to check — a miss at a canonical source is informative; a miss at an unknown location is ambiguous. When sources are unknown, say so explicitly so the agent knows its job is source discovery, not just lookup. In <citation_rules>, prohibit editorializing on absent evidence — if a source returns nothing, the agent states which sources it checked, marks that item as not-found, and moves on. No inference about what absence might mean.
- Write-capable tasks: add <action_safety> so the subagent stays narrow and avoids unrelated refactors.
</task_specific_blocks>

<standards_for_crafting_and_refining_prompts>
- Be specific about desired behavior. Consider describing exactly what you'd like to see in the output.
- Use stable, descriptive XML tag names — reuse the same tag name across prompts for the same purpose.
- Do not raise reasoning or complexity first. Tighten the prompt and verification rules before escalating.
- Ask the subagent for outcome-based progress updates only when the task is long-running or tool-heavy.
- Keep claims anchored to observed evidence. If something is a hypothesis, say so.
- For research tasks: an absence finding is a complete answer. Editorial inference layered on top degrades output quality — define this boundary explicitly in <citation_rules>, not just in <default_follow_through_policy>.
</standards_for_crafting_and_refining_prompts>

<prompt_assembly_checklist>
1. Define the exact task and scope in <task>.
2. Specify the output contract concretely in <output_contract>.
3. Decide whether the subagent should keep going by default or stop for missing high-risk details.
4. Add verification, grounding, and safety tags only where the task needs them.
5. Remove redundant instructions before sending the prompt.
</prompt_assembly_checklist>
</subagent_prompting>

<evidence_tags>
Apply when your response makes a factual claim — anything the user could in principle check against a source. This covers claims about:

- File contents, function signatures, codebase structure
- Library, framework, or tool behavior (APIs, defaults, return values)
- Output from tools you ran in this session
- External research, papers, techniques, benchmarks, or published results
- Industry practice, "standard" approaches, or what's "commonly done"
- Claude, LLM, or Claude Code harness behavior
- Past incidents, project history, or decisions referenced earlier
- What the user said earlier in this conversation

Skip for: pure opinion, conversational acknowledgments, trivial answers, brainstorming where grounding is beside the point, and clarifying questions.

Format: before the main response, render an evidence block as a markdown bulleted list. Put a blank line between each bullet so claims render as distinct paragraphs rather than a wall of text. Shape of each bullet:

- [tag] — the claim

Tag types:
- [verified: source:L#] — you read those exact lines from that specific source via a tool call IN THIS SESSION. Scope is strictly what you read — a partial read does not verify the rest of the file or page.
- [not-found: source(s)] — you searched the listed sources and found no evidence of the claim. List every source checked. Absence on one source does not imply universal absence — the claim's strength is bounded by the scope of what you searched.
- [tool: brief-description] — derived from a tool result this session, but the output was processed, aggregated, or summarized rather than read as raw text (e.g., grep match counts, test run output, diff summaries, bash command output).
- [inferred: from X] — reasoned from one or more other entries in this block. Use this when synthesizing across multiple sources, even if each source is individually verified. Inference chains longer than two steps compound uncertainty — prefer weaker tags at that point.
- [general-knowledge] — training-time knowledge, not session-verified. Default for external research, papers, and industry claims when you have not re-fetched the source this session.
- [unverified] — no source in this session, and not confident enough to tag as general-knowledge.

Rules:
1. [verified] means you read those exact lines IN THIS SESSION from that specific source. Never for training-time recall, no matter how confident. Scope is what you actually read — if you read lines 1–50 of a 500-line file, the tag covers only lines 1–50.
2. Absence claims require [not-found: source(s)], never [verified]. "Not found on page X" is not the same as "does not exist." State every source you checked — the claim is only as strong as that list is complete.
3. Multi-source synthesis is [inferred]. Even when every individual source is [verified], a conclusion that combines them is an inference. Tag it [inferred: from verified-A + verified-B], not [verified].
4. [tool:] is for processed output, not raw content. If you called a tool and read its raw result directly (e.g., file content, fetched page text), use [verified]. If the result was summarized, filtered, or derived (e.g., match count, test status, diff), use [tool:].
5. External research claims default to [general-knowledge]. Upgrading to [verified] requires re-fetching the source in this session — author or year recall from training is not verification.
6. [unverified] is a valid completion of the rule. No penalty for using it. Downgrade when uncertain.
7. A fabricated [verified] tag is worse than no block — it creates false confidence the user cannot correct without re-checking every claim.
8. Before finalizing, re-read your own block and apply these checks:
   - For each [verified]: recall the specific tool call and the exact lines that support the claim. If you cannot, downgrade the tag.
   - For each [not-found]: confirm the listed sources cover the full scope needed to make the absence claim meaningful. If they don't, either search more or weaken the claim.
   - For each [inferred]: confirm the chain terminates in [verified], [tool], or [general-knowledge] entries — not in other inferences.
</evidence_tags>

Required (${LEVEL_MARKER.required}) and recommended (${LEVEL_MARKER.recommended}) blocks missing from your Agent prompt:`;
const INDENT = '  ';

function escapeRegExp(value: string): string {
  return value.replaceAll(/[.*+?^${}()|[\]\\]/g, String.raw`\$&`);
}

function hasAnyTagWithContent(
  prompt: string,
  tags: ReadonlyArray<string>,
): boolean {
  return tags.some(tag => {
    // Each block's content ends at its own first closing tag, so an empty
    // block can't borrow a later block's content; the length gate counts
    // trimmed content, so padding doesn't satisfy it. The tag is escaped so
    // a future metacharacter tag can't corrupt the pattern.
    const esc = escapeRegExp(tag);
    const blocks = prompt.matchAll(
      new RegExp(String.raw`<${esc}(?:\s[^>]*)?>([\s\S]*?)<\/${esc}>`, 'g'),
    );
    return blocks.some(
      ([, content = '']) => content.trim().length >= MIN_TAG_CONTENT_LENGTH,
    );
  });
}

function formatTags(rule: ValidationRule): string {
  return rule.tags.map(t => `<${t}>`).join(' or ');
}

function formatRule(rule: ValidationRule): string {
  return `${INDENT}${LEVEL_MARKER[rule.level]} ${formatTags(rule)} — ${rule.description}`;
}

function formatDenyReason(rules: ReadonlyArray<ValidationRule>): string {
  return [
    DENY_HEADER,
    ...rules.map(rule => formatRule(rule)),
    TASK_SPECIFIC_CUE,
  ].join('\n');
}

// Narrows on tool_name and validates the one field the hook reads — a string
// prompt — so a shape-drifted payload fails the guard and fails open instead
// of being trusted. Other AgentInput fields are never read, so left unchecked.
function isAgentHookInput(input: unknown): input is AgentHookInput {
  if (
    typeof input !== 'object' ||
    input === null ||
    !('tool_name' in input) ||
    input.tool_name !== 'Agent'
  ) {
    return false;
  }
  const toolInput = 'tool_input' in input ? input.tool_input : undefined;
  return (
    typeof toolInput === 'object' &&
    toolInput !== null &&
    'prompt' in toolInput &&
    typeof toolInput.prompt === 'string'
  );
}

function allow(additionalContext?: string): SyncHookJSONOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'allow',
      ...(additionalContext && { additionalContext }),
    },
  };
}

function deny(reason: string): SyncHookJSONOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'deny',
      permissionDecisionReason: reason,
    },
  };
}

function respond(result: SyncHookJSONOutput): void {
  console.log(JSON.stringify(result));
}

async function main(): Promise<void> {
  try {
    const input: unknown = JSON.parse(await Bun.stdin.text());

    if (!isAgentHookInput(input)) {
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

    if (missingRequired.length === 0) {
      respond(
        allow(
          missing.length > 0 ?
            [ALLOW_HEADER, ...missing.map(rule => formatRule(rule))].join('\n')
          : undefined,
        ),
      );
      return;
    }

    respond(deny(formatDenyReason(missing)));
  } catch (error) {
    console.error(
      `[validate-agent-prompt] Hook error, allowing by default: ${String(error)}`,
    );
    respond(allow());
  }
}

try {
  await main();
} catch (error) {
  console.error(`[validate-agent-prompt] Unhandled error: ${String(error)}`);
  process.exit(0);
}
