"""Tests for the text that Claude gets."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook


def test_note_lists_the_recommended_block(hook: Hook) -> None:
    assert hook.send_blocks(follow_through="").note() == (
        "Recommended blocks missing from your Agent prompt:\n"
        "  ○ <default_follow_through_policy> — what the subagent should do by "
        "default instead of asking routine questions"
    )


def test_denial_describes_each_missing_block(hook: Hook) -> None:
    text = (
        "Required (✗) and recommended (○) blocks missing from your Agent "
        "prompt:\n"
        "  ✗ <task> — the concrete job and context\n"
        "  ✗ <output_contract> or <structured_output_contract> — an exact "
        "specification appropriate to the task\n"
        "  ✗ <grounding_rules> or <citation_rules> — required for review, "
        "research, or anything that could drift into unsupported claims\n"
        "  ○ <default_follow_through_policy> — what the subagent should do by "
        "default instead of asking routine questions\n"
    )
    assert text in hook.send_prompt("").denial()


def test_denial_explains_how_to_write_a_prompt(hook: Hook) -> None:
    reason = hook.send_prompt("").denial()
    assert reason.startswith("\n<subagent_prompting>\n")
    assert "\nConsider adding based on task type:\n" in reason


# === UNCLOSED BLOCKS ===


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("<task>Review the file", id="no closing tag"),
        pytest.param("<task>Review the file</taks>", id="misspelled"),
        pytest.param("<task> </task><task>Review the file", id="second block"),
        pytest.param('<task id="1">Review the file', id="attribute"),
    ],
)
def test_denial_names_an_unclosed_block(hook: Hook, task: str) -> None:
    text = "\n  ✗ <task> — opened on line 1 but never closed. Add </task>.\n"
    assert text in hook.send_blocks(task=task).denial()


def test_denial_lists_every_unclosed_block(hook: Hook) -> None:
    result = hook.send_blocks(
        task="<task>\nReview the file",
        grounding="<citation_rules>Cite file:line",
    )
    assert (
        "\n  ✗ <task> — opened on line 1 but never closed. Add </task>.\n"
        "  ✗ <citation_rules> — opened on line 4 but never closed. "
        "Add </citation_rules>.\n"
    ) in result.denial()


def test_note_names_an_unclosed_block(hook: Hook) -> None:
    result = hook.send_blocks(
        follow_through="<default_follow_through_policy>Proceed"
    )
    assert (
        "opened on line 4 but never closed. "
        "Add </default_follow_through_policy>."
    ) in result.note()


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("Add a `<task>` block", id="mentioned in code"),
        pytest.param("<task>short</task>", id="too short"),
    ],
)
def test_denial_does_not_call_other_problems_unclosed(
    hook: Hook, task: str
) -> None:
    reason = hook.send_blocks(task=task).denial()
    assert "\n  ✗ <task> — the concrete job and context\n" in reason
    assert "never closed" not in reason
