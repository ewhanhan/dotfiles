"""Tests for code that could hide an agent() call from the hook."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from .conftest import Hook

TASK = "\N{BALLOT X} <task>"

BAD_AGENT = 'agent("verify this thing carefully", {})'


@pytest.mark.parametrize(
    "code",
    [
        pytest.param("// don't skip this", id="line comment"),
        pytest.param("/* don't\nskip this */", id="block comment"),
        pytest.param("function f() { throw /'/ }", id="regex after a keyword"),
        pytest.param("x.replace(/'/g, '')", id="regex after a bracket"),
        pytest.param("x = /[/']/.test(y)", id="slash in a character class"),
        pytest.param("x = /\\/'/", id="escaped slash"),
        pytest.param("x = `${y.replace(/'/g, '')}`", id="regex in a template"),
        pytest.param("x = `${{a: {b: 1}}}'`", id="braces in a template"),
        pytest.param("x = 'it\\'s'", id="escaped quote"),
        pytest.param("x = 'a\\\nb'", id="string over two lines"),
        pytest.param("x = 1.5 / 2; y = a / b", id="division"),
        pytest.param("x = (a) / 2; y = '/'", id="division after a bracket"),
        pytest.param("x = , / 2", id="slash without an end"),
        pytest.param("x = .5", id="number"),
        pytest.param("}", id="extra brace"),
    ],
)
def test_code_does_not_hide_the_next_call(hook: Hook, code: str) -> None:
    result = hook.send(f"{code}\n{BAD_AGENT}")
    assert TASK in result.problems()
    assert "1 of 1 agent() prompt(s)" in result.denial()


@pytest.mark.parametrize(
    "code",
    [
        pytest.param(f"// {BAD_AGENT}", id="line comment"),
        pytest.param(f"/* {BAD_AGENT} */", id="block comment"),
        pytest.param(f"x = '{BAD_AGENT}'", id="string"),
        pytest.param(f"x = `{BAD_AGENT}`", id="template"),
        pytest.param("x = /agent(1)/", id="regex"),
    ],
)
def test_call_outside_code_is_ignored(hook: Hook, code: str) -> None:
    hook.send(code).assert_allowed()


@pytest.mark.parametrize(
    ("script", "problem"),
    [
        pytest.param('x = "a\n"', "line 1 (unterminated string)", id="string"),
        pytest.param("\nx = 'a\\", "line 2 (unterminated string)", id="escape"),
        pytest.param("\n\n/* a", "line 3 (unterminated comment)", id="comment"),
        pytest.param("x = `a\nb", "line 1 (unterminated template)", id="text"),
        pytest.param(
            "x = `\n${a", "line 2 (unterminated template)", id="interpolation"
        ),
    ],
)
def test_unreadable_script_is_denied(
    hook: Hook, script: str, problem: str
) -> None:
    """The rest of the script could hold calls that the hook cannot see."""
    denial = hook.send(script).denial()
    assert f"could not read the script past {problem}" in denial
