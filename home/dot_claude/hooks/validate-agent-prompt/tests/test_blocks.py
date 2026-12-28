"""Tests for the blocks that a prompt needs."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

ERROR = "\N{MULTIPLICATION SIGN}"
WARNING = "\N{WARNING SIGN}"

TASK = f"{ERROR} <task>"
OUTPUT = f"{ERROR} <output_contract> or <structured_output_contract>"
GROUNDING = f"{ERROR} <grounding_rules> or <citation_rules>"
FOLLOW_THROUGH = f"{WARNING} <default_follow_through_policy>"


def test_complete_prompt_is_allowed(hook: Hook) -> None:
    hook.send_blocks().assert_allowed()


@pytest.mark.parametrize(
    ("block", "missing"),
    [("task", TASK), ("output", OUTPUT), ("grounding", GROUNDING)],
)
def test_missing_required_block_is_denied(
    hook: Hook, block: str, missing: str
) -> None:
    assert hook.send_blocks(**{block: ""}).missing() == [missing]


@pytest.mark.parametrize("prompt", ["", "verify this thing carefully"])
def test_prompt_without_blocks_is_denied(hook: Hook, prompt: str) -> None:
    assert hook.send_prompt(prompt).missing() == [
        TASK,
        OUTPUT,
        GROUNDING,
        FOLLOW_THROUGH,
    ]


def test_missing_recommended_block_is_allowed(hook: Hook) -> None:
    assert FOLLOW_THROUGH in hook.send_blocks(follow_through="").note()


def test_other_tag_names_are_allowed(hook: Hook) -> None:
    hook.send_blocks(
        output="<structured_output_contract>\nReturn JSON\n"
        "</structured_output_contract>",
        grounding="<citation_rules>\nCite file:line\n</citation_rules>",
    ).assert_allowed()


# === CONTENT ===


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("<task>\nabcdefghij\n</task>", id="10 characters"),
        pytest.param("<task>\nabcde\nfghi\n</task>", id="several lines"),
        pytest.param('<task id="1">\nabcdefghij\n</task>', id="attribute"),
        pytest.param(
            "<task>\n          \n</task>\n<task>\nabcdefghij\n</task>",
            id="later block",
        ),
    ],
)
def test_enough_content_is_allowed(hook: Hook, task: str) -> None:
    hook.send_blocks(task=task).assert_allowed()


@pytest.mark.parametrize(
    "task",
    [
        pytest.param("<task>abcdefghi</task>", id="9 characters"),
        pytest.param("<task>x         </task>", id="padding"),
        pytest.param(
            "<task>          </task> <task>x</task>", id="two short blocks"
        ),
        pytest.param("<task>abcdefghij", id="not closed"),
        pytest.param("<tasks>abcdefghij</tasks>", id="longer tag name"),
    ],
)
def test_too_little_content_is_denied(hook: Hook, task: str) -> None:
    assert hook.send_blocks(task=task).missing() == [TASK]


def test_every_required_block_needs_content(hook: Hook) -> None:
    short = "<output_contract>JSON</output_contract>"
    assert hook.send_blocks(output=short).missing() == [OUTPUT]
