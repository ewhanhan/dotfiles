"""Tests for the check that a prompt is easy to read in a transcript."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook


@pytest.mark.parametrize(
    ("task", "position"),
    [
        pytest.param("<task>Review the file</task>", "1:1", id="one line"),
        pytest.param(
            "<task>Review it\nnow, please\n</task>", "1:1", id="opening"
        ),
        pytest.param("<task>\nReview the file</task>", "2:16", id="closing"),
        pytest.param("  <task> Review it now</task>", "1:3", id="indented"),
        pytest.param(
            '<task id="1">Review it now</task>', "1:1", id="attribute"
        ),
        pytest.param(
            "<context>JWT</context><task>Review it now</task>",
            "1:23",
            id="after a tag",
        ),
        pytest.param(
            "Use `<task>`.\n<task>Review it now</task>", "2:1", id="after code"
        ),
        pytest.param(
            "<task>\r\nReview the file</task>\r", "2:16", id="Windows line ends"
        ),
    ],
)
def test_tag_that_shares_a_line_is_noted(
    hook: Hook, task: str, position: str
) -> None:
    text = "<task>: Put the opening and closing tags on their own lines."
    note = hook.send_blocks(task=task).note()
    assert f"{text} [line {position}]\n" in note


def test_repeated_tag_is_noted_once(hook: Hook) -> None:
    task = "<task>Review the file</task><task>Then stop there</task>"
    assert hook.send_blocks(task=task).note().count("<task>:") == 1


@pytest.mark.parametrize(
    "content",
    [
        pytest.param("Explain the <task> tag", id="mention"),
        pytest.param("Close it with </task> at the end", id="closing tag"),
        pytest.param("Use `<task>text</task>`", id="in code"),
        pytest.param(
            "```\n<output_contract>Return JSON</output_contract>\n```",
            id="in a code block",
        ),
        pytest.param("<file>a.py</file>", id="other tag"),
        pytest.param("    - a.py\n\n\n    - b.py", id="indentation"),
    ],
)
def test_content_is_not_noted(hook: Hook, content: str) -> None:
    hook.send_blocks(
        task=f"<task>\nReview the file.\n{content}\n</task>"
    ).assert_allowed()
