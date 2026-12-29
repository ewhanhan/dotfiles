"""Tests for the rules: likely bugs stop a command, and other things do not."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

from .conftest import BAD_COMMAND

if TYPE_CHECKING:
    from .conftest import Hook


@pytest.mark.parametrize(
    ("rule", "code"),
    [
        ("syntax", "const a = ;"),
        ("no-undef", "nowhere()"),
        ("no-const-assign", "const a = 1; a = 2"),
        ("no-dupe-keys", "f({ a: 1, a: 2 }); function f() {}"),
        ("no-unsafe-negation", "if (!process.argv in {}) process.exit()"),
        ("use-isnan", "if (process.pid === NaN) process.exit()"),
        (
            "oxc/const-comparisons",
            "if (process.pid < 2 && process.pid > 3) f()",
        ),
    ],
)
def test_a_likely_bug_stops_the_command(
    hook: Hook, rule: str, code: str
) -> None:
    assert (
        f"oxlint({rule}): " in hook.send_command(f"node -e '{code}'").denial()
    )


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("node -e 'const a = 1'", id="unused variable"),
        pytest.param("node -e 'try { a() } catch (e) {} function a() {}'"),
        pytest.param("node -p '/^a/.test(\"abc\")'", id="style"),
        pytest.param('node -e \'"x".replace(/\\x1b/g, "")\'', id="colors"),
        pytest.param(
            "cat >a.js <<'EOF'\nasync () => document.title;\nEOF",
            id="function for a browser",
        ),
        pytest.param(
            "cat >a.test.mjs <<'EOF'\nit('a', () => expect(1).toBe(1));\nEOF",
            id="test",
        ),
        pytest.param(
            "cat >a.mjs <<'EOF'\n#!/usr/bin/env node\n"
            "import { b } from './b.mjs';\n\nawait b();\nEOF",
            id="module",
        ),
    ],
)
def test_harmless_code_runs(hook: Hook, command: str) -> None:
    hook.send_command(command).assert_silent()


def test_the_comment_from_the_hint_works(hook: Hook) -> None:
    denial = hook.send_command(BAD_COMMAND).denial()
    assert "`// oxlint-disable-line RULE`" in denial
    command = "node -e 'nowhere() // oxlint-disable-line no-undef'"
    hook.send_command(command).assert_silent()


def test_ignores_the_settings_of_the_project(hook: Hook) -> None:
    settings = '{"rules": {"no-undef": "off"}}'
    (hook.project / ".oxlintrc.json").write_text(settings, encoding="utf-8")
    assert "no-undef" in hook.send_command(BAD_COMMAND).denial()
