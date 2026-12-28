"""Tests for the text that Claude gets."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

# Claude Code replaces longer hook text with a short preview.
MAX_HOOK_TEXT = 10_000

ERROR = "\N{MULTIPLICATION SIGN}"
WARNING = "\N{WARNING SIGN}"
NOTE = "\N{INFORMATION SOURCE}"

FOLLOW_THROUGH = (
    f" {WARNING} <default_follow_through_policy>: Missing or too short. Say "
    "what the subagent should do by default instead of asking routine "
    "questions.\n"
)
CROWDED_TASK = "<task>Review the file</task>"


def test_denial_lists_the_problems_first(hook: Hook) -> None:
    assert (
        hook
        .send_prompt("")
        .denial()
        .startswith(
            "Agent prompt check stopped this call before it ran: "
            f"{ERROR} 3 errors, {WARNING} 1 warning.\n"
            "\n"
            f" {ERROR} <task>: Missing or too short. Give the concrete job and "
            "context.\n"
            f" {ERROR} <output_contract> or <structured_output_contract>: "
            "Missing or too short. Give an exact specification appropriate to "
            "the task.\n"
            f" {ERROR} <grounding_rules> or <citation_rules>: Missing or too "
            "short. Say what must support each claim, so that the subagent "
            "does not drift into unsupported claims.\n"
            f"{FOLLOW_THROUGH}"
            "\n"
            "Consider adding based on task type:\n"
        )
    )


def test_denial_explains_how_to_write_a_prompt(hook: Hook) -> None:
    reason = hook.send_prompt("").denial()
    assert "\n\n<subagent_prompting>\n" in reason
    assert reason.endswith("\n</evidence_tags>")


def test_longest_denial_is_shown_whole(hook: Hook) -> None:
    assert len(hook.send_prompt("").denial()) < MAX_HOOK_TEXT


def test_denial_leaves_out_the_layout(hook: Hook) -> None:
    result = hook.send_blocks(task=CROWDED_TASK, output="")
    assert NOTE not in result.denial()


# === HINTS ===


def test_missing_block_can_be_sent_later(hook: Hook) -> None:
    assert hook.send_blocks(follow_through="").note() == (
        f"Agent prompt check allowed this call: {WARNING} 1 warning.\n"
        "\n"
        f"{FOLLOW_THROUGH}"
        "\n"
        "hint: Do not start the agent again. If it needs what is missing, send "
        "it a follow-up message."
    )


def test_layout_is_only_for_the_next_prompt(hook: Hook) -> None:
    assert hook.send_blocks(task=CROWDED_TASK).note() == (
        f"Agent prompt check allowed this call: {NOTE} 1 note.\n"
        "\n"
        f" {NOTE} <task>: Put the opening and closing tags on their own lines. "
        "[line 1:1]\n"
        "\n"
        "hint: Fix the layout in your next prompt. The agent can read this one "
        "as it is."
    )


def test_note_gives_a_hint_for_each_kind_of_problem(hook: Hook) -> None:
    note = hook.send_blocks(
        task=CROWDED_TASK,
        output="<output_contract>Return a list</output_contract>",
        follow_through="",
    ).note()
    assert note.startswith(
        "Agent prompt check allowed this call: "
        f"{WARNING} 1 warning, {NOTE} 2 notes.\n"
    )
    assert "\nhint: Do not start the agent again." in note
    assert "\nhint: Fix the layout in your next prompt." in note


# === UNCLOSED BLOCKS ===


@pytest.mark.parametrize(
    ("task", "column"),
    [
        pytest.param("<task>Review the file", 1, id="no closing tag"),
        pytest.param("<task>Review the file</taks>", 1, id="misspelled"),
        pytest.param("<task> </task><task>Review it", 15, id="second block"),
        pytest.param('<task id="1">Review the file', 1, id="attribute"),
    ],
)
def test_denial_names_an_unclosed_block(
    hook: Hook, task: str, column: int
) -> None:
    text = f"\n {ERROR} <task>: Never closed. Add </task>. [line 1:{column}]\n"
    assert text in hook.send_blocks(task=task).denial()


def test_denial_lists_every_unclosed_block(hook: Hook) -> None:
    result = hook.send_blocks(
        task="<task>\nReview the file",
        grounding="  <citation_rules>Cite file:line",
    )
    assert (
        f"\n {ERROR} <task>: Never closed. Add </task>. [line 1:1]\n"
        f" {ERROR} <citation_rules>: Never closed. Add </citation_rules>. "
        "[line 6:3]\n"
    ) in result.denial()


def test_note_names_an_unclosed_block(hook: Hook) -> None:
    result = hook.send_blocks(
        follow_through="<default_follow_through_policy>Proceed"
    )
    assert (
        "Never closed. Add </default_follow_through_policy>. [line 10:1]"
    ) in result.note()


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("Add a `<task>` block", id="in code"),
        pytest.param("```\n<task>\n```", id="in a code block"),
        pytest.param("<task>short</task>", id="too short"),
    ],
)
def test_denial_does_not_call_other_problems_unclosed(
    hook: Hook, task: str
) -> None:
    reason = hook.send_blocks(task=task).denial()
    assert f"\n {ERROR} <task>: Missing or too short." in reason
    assert "Never closed" not in reason
