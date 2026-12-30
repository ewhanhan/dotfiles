"""Tests for the rules: what stops a command, and what does not."""

from __future__ import annotations

import subprocess
from typing import TYPE_CHECKING

import pytest

from .conftest import BAD_COMMAND, HOOK

if TYPE_CHECKING:
    from pathlib import Path

    from .conftest import Hook


@pytest.mark.parametrize(
    ("rule", "code"),
    [
        ("invalid-syntax", "print(1"),
        # The category for code that is wrong.
        ("undefined-name", "nowhere()"),
        # The category for code that is probably wrong.
        (
            "subprocess-run-without-check",
            "import subprocess\nsubprocess.run(['a'])",
        ),
        ("bare-except", "try:\n    f = 1\nexcept:\n    print(1)"),
        (
            "try-except-pass",
            "try:\n    f = 1\nexcept Exception:\n    pass",
        ),
        # The rules that inline.toml names.
        (
            "asyncio-dangling-task",
            (
                "import asyncio\nasync def f():\n"
                "    asyncio.create_task(asyncio.sleep(1))\nasyncio.run(f())"
            ),
        ),
        (
            "batched-without-explicit-strict",
            "import itertools\nprint(itertools.batched('abc', 2))",
        ),
        ("float-equality-comparison", "print(float(input()) == 0.3)"),
        ("loop-iterator-mutation", "a = [1]\nfor b in a:\n    a.remove(b)"),
        ("map-without-explicit-strict", "print(map(max, 'a', 'bc'))"),
        ("modified-iterating-set", "a = {1}\nfor b in a:\n    a.remove(b)"),
        (
            "unclear-boolean-precedence",
            "a, b, c = input()\nprint(a or b and c)",
        ),
        ("zip-without-explicit-strict", "print(zip('a', 'bc'))"),
    ],
)
def test_a_likely_bug_stops_the_command(
    hook: Hook, rule: str, code: str
) -> None:
    # Some of these rules are about parameters that Python 3.14 added.
    command = f"python3.14 - <<'EOF'\n{code}\nEOF"
    assert f"ruff({rule}): " in hook.send_command(command).denial()


@pytest.mark.parametrize(
    "code",
    [
        pytest.param("import os,sys;print( 1 )", id="style"),
        pytest.param("def f(a): return a\nprint(f(1))", id="annotations"),
        pytest.param("t = open('a').read(); print(t)", id="open"),
        pytest.param("t = input(); assert t.count('a') == 1, t", id="assert"),
        pytest.param(
            "try: print(1)\nexcept Exception as e: print(e)", id="printed error"
        ),
        pytest.param("from os.path import *\nprint(join('a'))", id="star"),
        pytest.param("import nowhere\nprint(nowhere.a)", id="missing module"),
        pytest.param("n: int = 'a'\nprint(n)", id="wrong type"),
        pytest.param("def f(): a = 1\nf()", id="unused variable"),
        pytest.param("import sys\nprint(sys.path)\nexit()", id="exit"),
        pytest.param(
            "from typing import Dict\nd: Dict[str, int] = {}\nprint(d)",
            id="outdated type",
        ),
        pytest.param(
            "import datetime\nprint(datetime.datetime.now())", id="local time"
        ),
        pytest.param("print(1)  # ruff: ignore[line-too-long]", id="ignore"),
        pytest.param("print(1)  # noqa: E501", id="noqa"),
        pytest.param("#!/usr/bin/env python3\nprint(1)", id="shebang"),
    ],
)
def test_harmless_code_runs(hook: Hook, code: str) -> None:
    hook.send_command(f"python3 - <<'EOF'\n{code}\nEOF").assert_silent()


def test_ignores_the_settings_of_the_project(hook: Hook) -> None:
    hook.write("ruff.toml", 'lint.ignore = ["undefined-name"]\n')
    assert "undefined-name" in hook.send_command(BAD_COMMAND).denial()


@pytest.mark.parametrize("rules", ["inline.toml", "ruff.toml"])
def test_ruff_knows_every_rule(tools: Path, rules: str) -> None:
    """After an update, ruff only warns about a rule that no longer exists."""
    config = f"--config={HOOK.with_name(rules)}"
    done = subprocess.run(
        [tools / "ruff", "check", "--no-cache", "--exit-zero", config, "-"],
        input="",
        capture_output=True,
        encoding="utf-8",
        check=False,
    )
    assert (done.returncode, done.stderr) == (0, "")
