"""Tests for the rules: what is a likely bug, and what is not."""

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


# === FILES ===


@pytest.mark.parametrize(
    ("rule", "code"),
    [
        ("no-undef", "nowhere();"),
        ("no-unused-vars", 'import { join } from "node:path";'),
        ("no-constant-condition", "if (process.pid && false) process.exit();"),
        ("use-isnan", "if (process.pid === NaN) process.exit();"),
    ],
)
def test_reports_a_likely_bug_in_a_file(
    hook: Hook, rule: str, code: str
) -> None:
    call = hook.edit(hook.project / "a.ts", code)
    assert f"oxlint({rule}): " in hook.finish(call).report()


@pytest.mark.parametrize(
    ("name", "code"),
    [
        ("a.test.ts", "it('a', () => expect(1).toBe(1));"),
        ("__tests__/deep/a.js", "it('a', () => expect(1).toBe(1));"),
        ("test/a.js", "it('a', () => expect(1).toBe(1));"),
        ("audit-wf_1a2b-3c.js", "log(await agent(args));"),
        (".claude/workflows/a.js", "await workflow(budget.total);"),
        ("user.js", 'user_pref("a", true);'),
    ],
)
def test_some_files_have_more_names(hook: Hook, name: str, code: str) -> None:
    """In any other file, these names are undefined."""
    known = hook.edit(hook.project / name, code)
    hook.finish(known).assert_silent()
    unknown = hook.edit(hook.project / "other.js", code)
    assert "oxlint(no-undef)" in hook.finish(unknown).report()


@pytest.mark.parametrize(
    ("name", "code"),
    [
        pytest.param("a.ts", "Bun.serve({});", id="Bun"),
        pytest.param("a.js", "async () => document.title;", id="function"),
        pytest.param(
            "a.ts",
            "export const stop = (t: NodeJS.Timeout) => clearTimeout(t);",
            id="global type",
        ),
    ],
)
def test_says_nothing_about_a_harmless_file(
    hook: Hook, name: str, code: str
) -> None:
    hook.finish(hook.edit(hook.project / name, code)).assert_silent()


@pytest.mark.parametrize(
    ("name", "code"),
    [("eval.ts", "fs.statSync('a');"), ("file.js", "it('a', () => {});")],
)
def test_names_of_snippets_mean_nothing_for_files(
    hook: Hook, name: str, code: str
) -> None:
    """inline.jsonc has more names for the code in a command."""
    call = hook.edit(hook.project / name, code)
    assert "oxlint(no-undef)" in hook.finish(call).report()


def test_ignores_the_settings_of_the_project_for_files(hook: Hook) -> None:
    hook.write(".oxlintrc.json", '{"rules": {"no-undef": "off"}}')
    call = hook.edit(hook.project / "a.js", "nowhere();")
    assert "oxlint(no-undef)" in hook.finish(call).report()
