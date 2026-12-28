#!/usr/bin/env python3
"""Claude Code hook: check that an Agent prompt has the required XML blocks.

PreToolUse (Agent)  Deny a prompt without the required blocks. Allow one without
                    the recommended blocks, or with a layout that is hard to
                    read, and tell Claude about it.

The hook checks that each block has some content, not that the content is good.
Limits on prompt length and exceptions for some agent types were removed. Do not
add them back.

Usage: validate-agent-prompt.py <hook-input.json
"""

from __future__ import annotations

import json
import re
import sys
from collections import Counter
from dataclasses import dataclass
from typing import TYPE_CHECKING, Literal

# Only for ty, which then reports when Claude Code changes the reply format. The
# deployed hook has no packages.
if TYPE_CHECKING:
    from claude_agent_sdk.types import SyncHookJSONOutput

Severity = Literal["error", "warning", "note"]

MIN_CONTENT_CHARS = 10

# Most severe first. lint-shell.py uses the same symbols and message layout.
SYMBOLS: dict[Severity, str] = {
    "error": "\N{MULTIPLICATION SIGN}",
    "warning": "\N{WARNING SIGN}",
    "note": "\N{INFORMATION SOURCE}",
}

# Prompts can mention a tag in code without using it.
CODE = r"```.*?```|`[^`\n]*`"


@dataclass(frozen=True)
class Rule:
    """A block that a prompt needs, under any of its tag names.

    Without the block, a prompt has an error if the block is required, or a
    warning if it is recommended.
    """

    tags: tuple[str, ...]
    severity: Severity
    instruction: str


@dataclass(frozen=True)
class Problem:
    """One problem with the blocks that the subject names."""

    severity: Severity
    subject: str
    message: str
    position: str | None = None


# SYNC(subagent-prompt-contract): validate-workflow-prompts.ts enforces the same
# rules on the agent() prompts of a workflow, in other words. It calls an error
# "required" and a warning "recommended". Only that copy has the field
# satisfiedBySchemaOption, because the Agent tool has no schema option.
RULES = (
    Rule(("task",), "error", "Give the concrete job and context."),
    Rule(
        ("output_contract", "structured_output_contract"),
        "error",
        "Give an exact specification appropriate to the task.",
    ),
    Rule(
        ("grounding_rules", "citation_rules"),
        "error",
        "Say what must support each claim, so that the subagent does not drift "
        "into unsupported claims.",
    ),
    Rule(
        ("default_follow_through_policy",),
        "warning",
        "Say what the subagent should do by default instead of asking routine "
        "questions.",
    ),
)

# Claude reads this after a denial. It names more blocks than RULES checks.
PROMPT_GUIDE = """<subagent_prompting>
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
</evidence_tags>"""  # ruff: ignore[line-too-long, ambiguous-unicode-character-string]

TASK_SPECIFIC_CUE = """Consider adding based on task type:
  - Coding or debugging: add <completeness_contract>, <verification_loop>, <missing_context_gating>
  - Review or adversarial review: add <dig_deeper_nudge>
  - Research or recommendation tasks: add <research_mode> and <citation_rules>
  - Write-capable tasks: add <action_safety> so the subagent stays narrow and avoids unrelated refactors"""  # ruff: ignore[line-too-long]


def get_prompt(event: object) -> str | None:
    """Return the prompt of an Agent call, or None for any other input."""
    if not isinstance(event, dict) or event.get("tool_name") != "Agent":
        return None
    tool_input = event.get("tool_input")
    prompt = tool_input.get("prompt") if isinstance(tool_input, dict) else None
    return prompt if isinstance(prompt, str) else None


def has_block(prompt: str, tag: str) -> bool:
    """Return whether a block with this tag has enough content.

    Each block ends at its own first closing tag, so an empty block cannot
    borrow the content of a later one.
    """
    name = re.escape(tag)
    blocks = re.findall(
        rf"<{name}(?:\s[^>]*)?>(.*?)</{name}>", prompt, re.DOTALL
    )
    return any(len(block.strip()) >= MIN_CONTENT_CHARS for block in blocks)


def find_unclosed(prompt: str, tag: str) -> int | None:
    """Return the offset of the first opening tag that is never closed."""
    name = re.escape(tag)
    matches = re.finditer(
        rf"{CODE}|(?P<tag><{name}(?:\s[^>]*)?>)(?!.*</{name}>)",
        prompt,
        re.DOTALL,
    )
    return next((found.start() for found in matches if found["tag"]), None)


def find_crowded(prompt: str, tag: str) -> int | None:
    """Return the offset of the first tag that shares its line with content.

    An opening tag counts at the start of a line or after another tag, and a
    closing tag at the end of a line or before another tag. Elsewhere, a
    sentence may only mention the tag.
    """
    name = re.escape(tag)
    matches = re.finditer(
        rf"{CODE}"
        rf"|(?:^|>)[ \t]*(?P<opening><{name}(?:\s[^>]*)?>)[ \t]*\S"
        rf"|\S[ \t]*(?P<closing></{name}>)[ \t\r]*(?:$|<)",
        prompt,
        re.DOTALL | re.MULTILINE,
    )
    for found in matches:
        if found.lastgroup is not None:
            return found.start(found.lastgroup)
    return None


def format_position(prompt: str, offset: int) -> str:
    """Return the line and column of an offset, both from 1."""
    line = prompt.count("\n", 0, offset) + 1
    column = offset - prompt.rfind("\n", 0, offset)
    return f"line {line}:{column}"


def describe_missing(rule: Rule, prompt: str) -> Problem:
    """Return the problem of a prompt that does not satisfy a rule."""
    for tag in rule.tags:
        offset = find_unclosed(prompt, tag)
        if offset is not None:
            return Problem(
                rule.severity,
                f"<{tag}>",
                f"Never closed. Add </{tag}>.",
                format_position(prompt, offset),
            )
    return Problem(
        rule.severity,
        " or ".join(f"<{tag}>" for tag in rule.tags),
        f"Missing or too short. {rule.instruction}",
    )


def check_blocks(prompt: str) -> list[Problem]:
    """Return a problem for each rule that the prompt does not satisfy."""
    return [
        describe_missing(rule, prompt)
        for rule in RULES
        if not any(has_block(prompt, tag) for tag in rule.tags)
    ]


def check_layout(prompt: str) -> list[Problem]:
    """Return a problem for each block that is hard to read in a transcript."""
    return [
        Problem(
            "note",
            f"<{tag}>",
            "Put the opening and closing tags on their own lines.",
            format_position(prompt, offset),
        )
        for rule in RULES
        for tag in rule.tags
        if has_block(prompt, tag)
        and (offset := find_crowded(prompt, tag)) is not None
    ]


# === REPLIES ===


def format_tally(problems: list[Problem]) -> str:
    """Return the count of each severity, for example: 2 errors."""
    counts = Counter(problem.severity for problem in problems)
    return ", ".join(
        f"{symbol} {counts[name]} {name}{'' if counts[name] == 1 else 's'}"
        for name, symbol in SYMBOLS.items()
        if counts[name]
    )


def format_problem(problem: Problem) -> str:
    """Return the problem as text, with its position at the end."""
    text = f" {SYMBOLS[problem.severity]} {problem.subject}: {problem.message}"
    return text if problem.position is None else f"{text} [{problem.position}]"


def build_message(outcome: str, problems: list[Problem], *advice: str) -> str:
    """Return the title, problems and advice, with blank lines between them."""
    title = f"Agent prompt check {outcome}: {format_tally(problems)}."
    lines = "\n".join(format_problem(problem) for problem in problems)
    return "\n\n".join([title, lines, *advice])


def build_hints(missing: list[Problem], crowded: list[Problem]) -> str:
    """Return what Claude should do now that the call is allowed."""
    hints: list[str] = []
    if missing:
        hints.append(
            "hint: Do not start the agent again. If it needs what is missing, "
            "send it a follow-up message."
        )
    if crowded:
        hints.append(
            "hint: Fix the layout in your next prompt. The agent can read this "
            "one as it is."
        )
    return "\n".join(hints)


def allow(context: str | None = None) -> SyncHookJSONOutput:
    """Return the reply that lets the call run."""
    reply: SyncHookJSONOutput = {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "allow",
        }
    }
    if context is not None:
        reply["hookSpecificOutput"]["additionalContext"] = context
    return reply


def deny(reason: str) -> SyncHookJSONOutput:
    """Return the reply that stops the call and tells Claude why."""
    return {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }
    }


def check(event: object) -> SyncHookJSONOutput:
    """Return the reply to the hook input."""
    prompt = get_prompt(event)
    if prompt is None:
        return allow()
    missing = check_blocks(prompt)
    if any(problem.severity == "error" for problem in missing):
        return deny(
            build_message(
                "stopped this call before it ran",
                missing,
                TASK_SPECIFIC_CUE,
                PROMPT_GUIDE,
            )
        )
    crowded = check_layout(prompt)
    if not missing and not crowded:
        return allow()
    hints = build_hints(missing, crowded)
    return allow(build_message("allowed this call", missing + crowded, hints))


def main() -> None:
    """Read the hook input and print the reply.

    Input that cannot be read is allowed: a broken check must not stop every
    Agent call.
    """
    try:
        text = sys.stdin.buffer.read().decode("utf-8-sig", "replace")
        reply = check(json.loads(text))
    except (ValueError, RecursionError) as error:
        print(
            "[validate-agent-prompt] Hook error, allowing by default: "
            f"{error!r}",
            file=sys.stderr,
        )
        reply = allow()
    print(json.dumps(reply))


if __name__ == "__main__":
    main()
