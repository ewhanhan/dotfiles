"""Tests for the text that Claude gets."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

REQUIRED = "\N{BALLOT X}"
RECOMMENDED = "\N{WHITE CIRCLE}"

BAD_AGENT = 'agent("verify this thing carefully", {})'
EXAMPLE = "Valid pattern \N{EM DASH} blocks static, data dynamic:"
FOLLOW_THROUGH = (
    f"    {RECOMMENDED} <default_follow_through_policy> \N{EM DASH} what the "
    "subagent should do by default instead of asking routine questions"
)


def test_denial_lists_what_each_prompt_lacks(hook: Hook) -> None:
    denial = hook.send(BAD_AGENT).denial()
    assert denial.startswith(
        "Workflow blocked: 1 of 1 agent() prompt(s) don't meet the subagent "
        "prompt contract.\n\n"
    )
    assert (
        '\n\n  agent #1 \N{EM DASH} prompt preview: "verify this thing '
        'carefully"":\n'
        f"    {REQUIRED} <task> \N{EM DASH} the concrete job and context\n"
        f"    {REQUIRED} <output_contract> or <structured_output_contract> "
        "\N{EM DASH} an exact specification appropriate to the task\n"
        f"    {REQUIRED} <grounding_rules> or <citation_rules> \N{EM DASH} "
        "required for review, research, or anything that could drift into "
        "unsupported claims\n"
        f"{FOLLOW_THROUGH}\n"
        "\n"
        "Consider adding based on task type:\n"
    ) in denial


def test_denial_counts_only_the_bad_prompts(
    hook: Hook, full_prompt: str
) -> None:
    script = f"{full_prompt}agent(BASE)\n{BAD_AGENT}\nagent(BASE)"
    denial = hook.send(script).denial()
    assert "1 of 3 agent() prompt(s)" in denial
    assert "agent #2" in denial
    assert "agent #1" not in denial


def test_note_lists_what_each_prompt_could_add(hook: Hook) -> None:
    preview = "<task>Review the file for bugs</task> <output_contract>Retur"
    assert hook.send_prompt(follow_through="").note() == (
        "Recommended blocks missing from some workflow agent() prompts:\n"
        "  agent #1 \N{EM DASH} prompt preview: "
        f'"{preview}\N{HORIZONTAL ELLIPSIS}":\n'
        f"{FOLLOW_THROUGH}"
    )


@pytest.mark.parametrize(
    ("prompt", "preview"),
    [
        pytest.param("a\n  b\tc", "a b c", id="one line"),
        pytest.param("x" * 58, "x" * 58, id="short"),
        pytest.param("x" * 70, "x" * 60 + "\N{HORIZONTAL ELLIPSIS}", id="long"),
    ],
)
def test_denial_shows_the_start_of_a_prompt(
    hook: Hook, prompt: str, preview: str
) -> None:
    denial = hook.send(f"agent(`{prompt}`)").denial()
    assert f'prompt preview: "{preview}' in denial


@pytest.mark.parametrize(
    ("options", "name"),
    [
        ("{label: 'scan'}", "scan"),
        ('{label : "a b"}', "a b"),
        ("{label: name}", "#1"),
        ("{myLabel: 'scan'}", "#1"),
    ],
)
def test_denial_names_a_prompt_by_its_label(
    hook: Hook, options: str, name: str
) -> None:
    denial = hook.send_prompt(options, task="").denial()
    assert f"  agent {name} \N{EM DASH} prompt preview: " in denial


def test_example_is_only_for_dynamic_prompts(hook: Hook) -> None:
    assert EXAMPLE in hook.send("agent(build())").denial()
    assert EXAMPLE not in hook.send(BAD_AGENT).denial()


def test_example_is_allowed(hook: Hook) -> None:
    """Claude copies the example, so it must pass the check."""
    denial = hook.send("agent(build())").denial()
    example = denial.split(EXAMPLE)[1].split("\n\n")[0]
    assert "agent(" in example
    assert "<default_follow_through_policy>" in hook.send(example).note()
