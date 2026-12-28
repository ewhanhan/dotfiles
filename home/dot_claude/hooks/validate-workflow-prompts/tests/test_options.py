"""Tests for the schema option, which stands in for the output contract."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

OUTPUT = "\N{BALLOT X} <output_contract> or <structured_output_contract>"
UNKNOWN = (
    "\N{BALLOT X} <output_contract> not found, and the options are too dynamic "
    "to tell whether `schema` is set"
)


@pytest.mark.parametrize(
    "options",
    [
        "{schema: {type: 'object'}}",
        "{schema}",
        "{'schema': S}",
        '{"schema": S}',
        "{label: 'x', schema,}",
        "{...rest, [key]: 1, schema: S}",
        "{...{schema: S}, label: 'x'}",
    ],
)
def test_schema_replaces_the_output_contract(hook: Hook, options: str) -> None:
    hook.send_prompt(options, output="").assert_allowed()


@pytest.mark.parametrize(
    "options",
    [
        "{}",
        "{label: 'x'}",
        "{meta: {schema: S}}",
        "{config: cfg.schema}",
        "{schema() {}}",
        "{'schema'}",
        "{1: 2}",
        "{...{label: 'x'}}",
    ],
)
def test_options_without_a_schema_are_denied(hook: Hook, options: str) -> None:
    assert hook.send_prompt(options, output="").problems() == [OUTPUT]


@pytest.mark.parametrize(
    "options",
    ["build()", "options", "{...rest}", "{[key]: S}", "{...a.b}", "{} || {}"],
)
def test_dynamic_options_are_denied(hook: Hook, options: str) -> None:
    """The options could set a schema, so do not call the block missing."""
    assert hook.send_prompt(options, output="").problems() == [UNKNOWN]


def test_dynamic_options_do_not_matter_with_the_block(hook: Hook) -> None:
    hook.send_prompt("build()").assert_allowed()


def test_schema_replaces_only_the_output_contract(hook: Hook) -> None:
    result = hook.send_prompt("{schema: S}", task="")
    assert result.problems() == ["\N{BALLOT X} <task>"]


# === CONSTS ===


@pytest.mark.parametrize(
    ("consts", "options", "problems"),
    [
        pytest.param("const A = {schema: S}", "A", [], id="schema"),
        pytest.param(
            "const A = {schema: S}", "{...A, label: 'x'}", [], id="spread"
        ),
        pytest.param(
            "const A = {schema: S}; const B = {...A}", "B", [], id="two consts"
        ),
        pytest.param("const A = {label: 'x'}", "A", [OUTPUT], id="no schema"),
        pytest.param("let A = {schema: S}", "A", [UNKNOWN], id="let"),
        pytest.param("const A = 'schema'", "A", [UNKNOWN], id="text"),
        pytest.param(
            "const A = {...B}; const B = {...A}", "A", [UNKNOWN], id="loop"
        ),
    ],
)
def test_const_with_options_is_followed(
    hook: Hook, consts: str, options: str, problems: list[str]
) -> None:
    script = (
        f"{consts}\nagent(`<task>Review the file</task>"
        "<grounding_rules>Cite file:line</grounding_rules>"
        "<default_follow_through_policy>Proceed now"
        f"</default_follow_through_policy>`, {options})"
    )
    result = hook.send(script)
    if problems:
        assert result.problems() == problems
    else:
        result.assert_allowed()
