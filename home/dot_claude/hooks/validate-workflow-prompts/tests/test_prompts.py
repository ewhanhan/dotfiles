"""Tests for the prompts that the hook reads from a script."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

TASK = "\N{BALLOT X} <task>"
OUTPUT = "\N{BALLOT X} <output_contract> or <structured_output_contract>"
GROUNDING = "\N{BALLOT X} <grounding_rules> or <citation_rules>"
FOLLOW_THROUGH = "\N{WHITE CIRCLE} <default_follow_through_policy>"

OPAQUE = "\N{BALLOT X} prompt is fully dynamic (bare variable or call)"
PARTIAL = (
    "\N{BALLOT X} required blocks not found in the statically visible text, "
    "and the dynamic parts can't be checked"
)

BAD_AGENT = 'agent("verify this thing carefully", {})'

# Two halves of a complete prompt.
HALF = (
    "<task>Review the file</task><output_contract>Return JSON</output_contract>"
)
OTHER_HALF = (
    "<grounding_rules>Cite file:line</grounding_rules>"
    "<default_follow_through_policy>Proceed now</default_follow_through_policy>"
)


# === BLOCKS ===


def test_complete_prompt_is_allowed(hook: Hook) -> None:
    hook.send_prompt().assert_allowed()


@pytest.mark.parametrize(
    ("block", "missing"),
    [("task", TASK), ("output", OUTPUT), ("grounding", GROUNDING)],
)
def test_missing_required_block_is_denied(
    hook: Hook, block: str, missing: str
) -> None:
    assert hook.send_prompt(**{block: ""}).problems() == [missing]


def test_prompt_without_blocks_is_denied(hook: Hook) -> None:
    assert hook.send(BAD_AGENT).problems() == [
        TASK,
        OUTPUT,
        GROUNDING,
        FOLLOW_THROUGH,
    ]


def test_missing_recommended_block_is_allowed(hook: Hook) -> None:
    assert FOLLOW_THROUGH in hook.send_prompt(follow_through="").note()


def test_other_tag_names_are_allowed(hook: Hook) -> None:
    hook.send_prompt(
        output="<structured_output_contract>Return JSON"
        "</structured_output_contract>",
        grounding="<citation_rules>Cite file:line</citation_rules>",
    ).assert_allowed()


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("<task>abcdefghij</task>", id="10 characters"),
        pytest.param('<task id="1">abcdefghij</task>', id="attribute"),
        pytest.param(
            "<task>          </task><task>abcdefghij</task>", id="later block"
        ),
    ],
)
def test_enough_content_is_allowed(hook: Hook, task: str) -> None:
    hook.send_prompt(task=task).assert_allowed()


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("<task>abcdefghi</task>", id="9 characters"),
        pytest.param("<task>x         </task>", id="padding"),
        pytest.param(
            "<task>          </task> <task>x</task>", id="two short blocks"
        ),
        pytest.param("<task>abcdefghij", id="not closed"),
    ],
)
def test_too_little_content_is_denied(hook: Hook, task: str) -> None:
    assert hook.send_prompt(task=task).problems() == [TASK]


# === TEXT THAT THE HOOK CAN READ ===


@pytest.mark.parametrize(
    "script",
    [
        pytest.param("agent(BASE)", id="const"),
        pytest.param(
            "pipeline(items, it => agent(`${BASE}\\nFile: ${it.path}`, {}))",
            id="data beside a const",
        ),
        pytest.param(
            'agent(`${ BASE }\n${x ? "a" : `b ${c}`}${JSON.stringify(x)}`)',
            id="code in a template",
        ),
        pytest.param(
            "const OUTER = `${BASE} and more`\nagent(OUTER)", id="nested const"
        ),
        pytest.param("agent(BASE + buildRest())", id="call after a const"),
        pytest.param("agent(BASE + undefined + null)", id="no value"),
        pytest.param('agent(BASE + "\\"`")', id="escaped quote"),
        pytest.param("agent(`\\`${BASE}\\${x}$`)", id="escapes in a template"),
    ],
)
def test_readable_prompt_is_allowed(
    hook: Hook, full_prompt: str, script: str
) -> None:
    hook.send(full_prompt + script).assert_allowed()


@pytest.mark.parametrize(
    "script",
    [
        pytest.param(f"agent('{HALF}' + \"{OTHER_HALF}\")", id="prompt"),
        pytest.param(
            f"const P = '{HALF}' + `{OTHER_HALF}`\nagent(P)", id="const"
        ),
        pytest.param(
            f"const A = '{HALF}'\nconst B = '{OTHER_HALF}'\nagent(A + B)",
            id="two consts",
        ),
    ],
)
def test_joined_text_is_read_whole(hook: Hook, script: str) -> None:
    hook.send(script).assert_allowed()


def test_name_in_quotes_is_not_replaced(hook: Hook, full_prompt: str) -> None:
    result = hook.send(full_prompt + "agent('${BASE}')")
    assert TASK in result.problems()


# === TEXT THAT IS NOT KNOWN YET ===


@pytest.mark.parametrize(
    "prompt",
    [
        pytest.param("buildPrompt(it)", id="call"),
        pytest.param("prompt", id="unknown name"),
        pytest.param("item.prompt", id="property"),
        pytest.param("`${prompt}`", id="template"),
        pytest.param("", id="no prompt"),
        pytest.param("OPTIONS", id="object"),
        pytest.param("changing", id="let"),
        pytest.param("LOOP", id="consts that name each other"),
    ],
)
def test_dynamic_prompt_is_denied(hook: Hook, prompt: str) -> None:
    script = (
        "const OPTIONS = {label: 'x'}\n"
        "let changing = 'text'\n"
        "const LOOP = `${BACK}`\n"
        "const BACK = `${LOOP}`\n"
    )
    result = hook.send(f"{script}agent({prompt})")
    assert result.problems() == [OPAQUE]


@pytest.mark.parametrize(
    "script",
    [
        pytest.param("agent(`Judge ${b.text}`)", id="template"),
        pytest.param("agent('Judge ' + text)", id="unknown name"),
        pytest.param("agent(BASE_TEXT('Judge'))", id="call"),
        pytest.param(
            "const P = '<task>Do it carefully</task>' + rest()\nagent(P)",
            id="const",
        ),
        pytest.param("const P = 'Judge' +", id="const without an end"),
    ],
)
def test_partly_dynamic_prompt_is_denied(hook: Hook, script: str) -> None:
    """The unknown part could hold the block, so do not call it missing."""
    script = script if "agent(" in script else f"agent(P)\n{script}"
    assert hook.send(script).problems() == [PARTIAL]


# === CALLS ===


@pytest.mark.parametrize(
    "script",
    [
        pytest.param(f"await parallel([() => {BAD_AGENT}])", id="nested call"),
        pytest.param(f"const r = `${{await {BAD_AGENT}}}`", id="template"),
        pytest.param(
            f"const r = `${{a.map(x => {{ return `${{{BAD_AGENT}}}` }})}}`",
            id="template in a template",
        ),
        pytest.param('agent ("verify this thing carefully")', id="space"),
        pytest.param('agent("verify this thing carefully"', id="no bracket"),
    ],
)
def test_every_agent_call_is_checked(hook: Hook, script: str) -> None:
    assert TASK in hook.send(script).problems()


@pytest.mark.parametrize(
    "script",
    [
        pytest.param("api.agent(build())", id="method"),
        pytest.param("const agent = 1", id="not a call"),
        pytest.param("subagent('x')", id="longer name"),
        pytest.param("log('agent(1)')", id="string"),
        pytest.param("", id="empty"),
    ],
)
def test_other_code_is_allowed(hook: Hook, script: str) -> None:
    hook.send(script).assert_allowed()
