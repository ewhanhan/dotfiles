"""Tests for where the hook finds scripts to check."""

from __future__ import annotations

import json
from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

TASK = "\N{BALLOT X} <task>"

BAD = 'agent("verify this thing carefully", {})'
UNKNOWN_CHILD = "runs a script the validator can't locate statically"


@pytest.fixture
def good(full_prompt: str) -> str:
    """Return a script that the hook allows."""
    return f"{full_prompt}agent(BASE, {{}})"


# === TOOL INPUT ===


def test_script_file_is_checked(hook: Hook) -> None:
    path = str(hook.write("workflow.js", BAD))
    assert TASK in hook.start(scriptPath=path).problems()


@pytest.mark.parametrize("script", ["", "  \n", None])
def test_script_file_is_checked_without_a_script(
    hook: Hook, script: str | None
) -> None:
    path = str(hook.write("workflow.js", BAD))
    assert TASK in hook.start(script=script, scriptPath=path).problems()


def test_bad_script_file_is_denied_beside_a_good_script(
    hook: Hook, good: str
) -> None:
    path = str(hook.write("workflow.js", BAD))
    denial = hook.start(script=good, scriptPath=path).denial()
    assert denial.startswith("[tool_input.scriptPath] Workflow blocked: ")


def test_bad_script_is_denied_beside_a_good_script_file(
    hook: Hook, good: str
) -> None:
    path = str(hook.write("workflow.js", good))
    denial = hook.start(script=BAD, scriptPath=path).denial()
    assert denial.startswith("[tool_input.script] Workflow blocked: ")


def test_good_script_and_script_file_are_allowed(hook: Hook, good: str) -> None:
    path = str(hook.write("workflow.js", good))
    hook.start(script=good, scriptPath=path).assert_allowed()


@pytest.mark.parametrize("path", ["missing.js", "", "a\0b"])
def test_script_file_that_cannot_be_opened_is_allowed(
    hook: Hook, path: str
) -> None:
    hook.start(scriptPath=path).assert_allowed()


def test_workflow_started_by_name_is_allowed(hook: Hook) -> None:
    hook.start(name="deep-research").assert_allowed()


# === WORKFLOWS THAT RUN OTHERS ===


@pytest.mark.parametrize(
    "reference",
    [
        pytest.param("{scriptPath: './child.js'}", id="relative path"),
        pytest.param("{scriptPath: `child.js`}, {topic: 'x'}", id="arguments"),
        pytest.param("{label: x, scriptPath: PATH}", id="const"),
    ],
)
def test_child_script_is_checked(hook: Hook, reference: str) -> None:
    hook.write("child.js", BAD)
    script = f"const PATH = 'child.js'\nawait workflow({reference})"
    assert TASK in hook.send(script).problems()


@pytest.mark.parametrize(
    "script",
    [
        pytest.param("workflow({'scriptPath': 'child.js'})", id="quoted key"),
        pytest.param(
            "const scriptPath = 'child.js'\nworkflow({scriptPath})",
            id="shorthand",
        ),
        pytest.param(
            "const scriptPath = 'child.js'\nworkflow({scriptPath: scriptPath})",
            id="const named like the key",
        ),
    ],
)
def test_object_is_not_taken_for_a_saved_workflow(
    hook: Hook, script: str
) -> None:
    hook.write("child.js", BAD)
    assert TASK in hook.send(script).problems()


def test_child_script_with_a_full_path_is_checked(hook: Hook) -> None:
    path = json.dumps(str(hook.write("child.js", BAD)))
    assert TASK in hook.send(f"workflow({{scriptPath: {path}}})").problems()


def test_good_child_script_is_allowed(hook: Hook, good: str) -> None:
    hook.write("child.js", good)
    hook.send("workflow({scriptPath: 'child.js'})").assert_allowed()


def test_denial_names_the_child_script(hook: Hook, good: str) -> None:
    hook.write("child.js", BAD)
    denial = hook.send(f"{good}\nworkflow({{scriptPath: 'child.js'}})").denial()
    assert denial.startswith(
        "[workflow({scriptPath: 'child.js'})] Workflow blocked: "
    )


@pytest.mark.parametrize(
    "script",
    [
        pytest.param("workflow('deep-research', {topic: 'x'})", id="saved"),
        pytest.param("workflow({scriptPath: 'missing.js'})", id="missing file"),
        pytest.param("api.workflow(pick())", id="method"),
    ],
)
def test_workflow_without_a_script_is_allowed(hook: Hook, script: str) -> None:
    hook.send(script).assert_allowed()


@pytest.mark.parametrize(
    "reference",
    [
        "{scriptPath: pick()}",
        "pick()",
        "",
        "{path: './child.js'}",
        "{'path': './child.js'}",
    ],
)
def test_child_script_that_is_not_known_is_denied(
    hook: Hook, reference: str
) -> None:
    call = f"workflow({reference})"
    assert f"{call} {UNKNOWN_CHILD}" in hook.send(call).denial()


def test_children_of_a_child_are_not_checked(hook: Hook) -> None:
    """A workflow that another one runs cannot run more of them."""
    hook.write("child.js", "workflow(pick())")
    hook.send("workflow({scriptPath: 'child.js'})").assert_allowed()
