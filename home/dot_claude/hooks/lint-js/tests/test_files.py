"""Tests for the files that Claude changes with Edit and Write."""

from __future__ import annotations

from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from pathlib import Path

    from .conftest import Hook

UNDEFINED = "oxlint(no-undef): 'nowhere' is not defined."

# Has one problem.
OLD = "older();\n"


@pytest.mark.parametrize(
    "suffix", ["js", "mjs", "cjs", "jsx", "ts", "mts", "cts", "tsx"]
)
def test_checks_every_kind_of_code_file(hook: Hook, suffix: str) -> None:
    call = hook.edit(hook.project / f"a.{suffix}", "nowhere();\n")
    assert f"{UNDEFINED} [a.{suffix}:1:1]" in hook.finish(call).report()


@pytest.mark.parametrize(
    "name",
    [
        *("a.md", "a.json", "a.js.map", "a.js.tmpl", ".git/a.js"),
        # oxlint refuses names like these.
        *("a.min.js", "a-min.js", "a_min.js", "a.min.d.ts", "a-min.test.ts"),
    ],
)
def test_ignores_other_files(hook: Hook, name: str) -> None:
    call = hook.edit(hook.project / name, "nowhere();\n")
    hook.finish(call).assert_silent()


@pytest.mark.parametrize("name", ["min.js", "admin.js", "a.mint.js"])
def test_checks_names_that_only_look_minified(hook: Hook, name: str) -> None:
    call = hook.edit(hook.project / name, "nowhere();\n")
    assert UNDEFINED in hook.finish(call).report()


def test_knows_typescript_from_javascript(hook: Hook) -> None:
    code = "export const n: number = 1;\n"
    typescript = hook.edit(hook.project / "a.ts", code)
    hook.finish(typescript).assert_silent()
    javascript = hook.edit(hook.project / "a.js", code)
    assert "oxlint(syntax)" in hook.finish(javascript).report()


def test_older_problem_in_typescript(hook: Hook) -> None:
    """The old text is TypeScript too, so its problems are known."""
    code = "export const n: number = older;\n"
    path = hook.write("a.ts", code)
    changed = code.replace("older", "older + 1")
    hook.finish(hook.edit(path, changed)).assert_silent()


def test_reports_only_new_problems(hook: Hook) -> None:
    path = hook.write("a.js", OLD)
    report = hook.finish(hook.edit(path, f"{OLD}\nnowhere();\n")).report()
    assert f"{UNDEFINED} [a.js:3:1]" in report
    assert "older" not in report


def test_says_nothing_about_only_older_problems(hook: Hook) -> None:
    path = hook.write("a.js", OLD)
    hook.finish(hook.edit(path, f"\n\n{OLD}")).assert_silent()


def test_tells_apart_two_problems_that_are_the_same(hook: Hook) -> None:
    path = hook.write("a.js", "nowhere();\n")
    text = "nowhere(1);\nconsole.log(1);\nnowhere();\n"
    report = hook.finish(hook.edit(path, text)).report()
    # The one on the last line is older, and has only moved.
    assert f"{UNDEFINED} [a.js:1:1]" in report
    assert "[a.js:3:1]" not in report


def test_reports_a_name_that_a_change_removes(hook: Hook) -> None:
    """The problem is on a line that did not change."""
    use = "nowhere();\n"
    path = hook.write("a.js", f"function nowhere() {{}}\n{use}")
    report = hook.finish(hook.edit(path, use)).report()
    assert f"{UNDEFINED} [a.js:1:1]" in report


def test_position_after_characters_that_are_not_ascii(hook: Hook) -> None:
    call = hook.edit(hook.project / "a.js", 'console.log("é✓😀"); nowhere();\n')
    assert "[a.js:1:21]" in hook.finish(call).report()


# === SYNTAX ERRORS ===
# They hide all other problems.

BROKEN = "const a = ;\n"


def test_fixing_a_syntax_error_does_not_make_older_problems_new(
    hook: Hook,
) -> None:
    path = hook.write("a.js", OLD)
    broken = hook.edit(path, f"{OLD}nowhere();\n{BROKEN}")
    assert "oxlint(syntax)" in hook.finish(broken).report()
    still_broken = hook.edit(path, f"{OLD}nowhere();\n\n{BROKEN}")
    # A file that cannot run is worth a reminder.
    assert "oxlint(syntax)" in hook.finish(still_broken).report()
    # The problem that came with the error is still new.
    report = hook.finish(hook.edit(path, f"{OLD}nowhere();\n")).report()
    assert f"{UNDEFINED} [a.js:2:1]" in report
    assert "older" not in report
    # The next change is compared with the fixed file again.
    hook.finish(hook.edit(path, f"{OLD}nowhere();\n\n")).assert_silent()


def test_new_file_with_a_syntax_error(hook: Hook) -> None:
    path = hook.project / "a.js"
    report = hook.finish(hook.edit(path, f"nowhere();\n{BROKEN}")).report()
    assert "oxlint(syntax)" in report
    assert UNDEFINED not in report
    fixed = hook.edit(path, "nowhere();\n")
    assert UNDEFINED in hook.finish(fixed).report()


def test_syntax_error_from_before_the_session(hook: Hook) -> None:
    """The older problems are unknown, so only changed lines count."""
    path = hook.write("a.js", f"{OLD}{BROKEN}")
    report = hook.finish(hook.edit(path, f"{OLD}nowhere();\n")).report()
    assert f"{UNDEFINED} [a.js:2:1]" in report
    assert "older" not in report


def test_syntax_error_that_only_typescript_has(hook: Hook) -> None:
    broken = "class A { abstract x(): void; }\nnew A();\n"
    path = hook.write("a.ts", OLD)
    report = hook.finish(hook.edit(path, f"{OLD}{broken}")).report()
    assert "oxlint(TS/" in report
    hook.finish(hook.edit(path, OLD)).assert_silent()


# === ENCODINGS ===


def test_file_that_is_not_utf_8(hook: Hook) -> None:
    path = hook.project / "a.js"
    call = hook.edit(path, "")
    path.write_bytes('"é"; nowhere();\n'.encode("latin-1"))
    assert f"{UNDEFINED} [a.js:1:6]" in hook.finish(call).report()


def test_invalid_character_outside_text(hook: Hook) -> None:
    """This problem has no place."""
    path = hook.project / "a.js"
    call = hook.edit(path, "")
    path.write_bytes(b"const a = 1; \xff f(a);\n")
    assert "[a.js:1:1]" in hook.finish(call).report()


def test_ignores_utf_16(hook: Hook) -> None:
    path = hook.project / "a.js"
    call = hook.edit(path, "")
    path.write_text("console.log(1);\n", encoding="utf-16")
    hook.finish(call).assert_silent()


def test_old_text_with_half_of_an_emoji(hook: Hook) -> None:
    path = hook.project / "a.js"
    call = hook.edit(
        path, "nowhere();\n", tool_response={"originalFile": '"\ud83d";\n'}
    )
    assert UNDEFINED in hook.finish(call).report()


# === BATCHES ===


def test_waits_for_the_other_changes_of_a_batch(hook: Hook) -> None:
    path = hook.write("a.js", "")
    calls = (
        hook.edit(path, "nowhere();\n"),
        hook.edit(path, "function nowhere() {}\nnowhere();\n"),
    )
    hook.finish(*calls).assert_silent()


def test_reports_what_every_change_of_a_batch_added(hook: Hook) -> None:
    path = hook.write("a.js", OLD)
    calls = (
        hook.edit(path, f"{OLD}one();\n"),
        hook.edit(path, f"{OLD}one();\ntwo();\n"),
    )
    report = hook.finish(*calls).report()
    assert "'one' is not defined. [a.js:2:1]" in report
    assert "'two' is not defined. [a.js:3:1]" in report
    assert "older" not in report


def test_reports_a_problem_only_once(hook: Hook) -> None:
    path = hook.project / "a.js"
    assert UNDEFINED in hook.finish(hook.edit(path, "nowhere();\n")).report()
    hook.finish(hook.edit(path, "nowhere();\n\n")).assert_silent()


def test_reports_all_files_of_a_batch(hook: Hook) -> None:
    names = ("a.js", "b.ts")
    calls = [hook.edit(hook.project / name, "nowhere();\n") for name in names]
    report = hook.finish(*calls).report()
    assert "[a.js:1:1]" in report
    assert "[b.ts:1:1]" in report


def test_says_nothing_about_a_batch_without_changes(hook: Hook) -> None:
    hook.finish("other").assert_silent()


def test_ignores_a_file_that_is_gone(hook: Hook) -> None:
    path = hook.project / "a.js"
    call = hook.edit(path, "nowhere();\n")
    path.unlink()
    hook.finish(call).assert_silent()


# === PLACES ===


def test_file_outside_the_project(hook: Hook, tmp_path: Path) -> None:
    path = tmp_path.resolve() / "elsewhere" / "a.js"
    call = hook.edit(path, "nowhere();\n")
    assert f"[{path}:1:1]" in hook.finish(call).report()


def test_session_without_a_scratchpad(hook: Hook, tmp_path: Path) -> None:
    hook.env["TMPDIR"] = str(tmp_path)
    path = hook.project / "a.js"
    call = hook.edit(path, "nowhere();\n", scratchpad_dir=None)
    assert UNDEFINED in hook.finish(call, scratchpad_dir=None).report()


def test_one_file_under_two_names(hook: Hook) -> None:
    path = hook.write("a.js", OLD)
    link = hook.project / "link.js"
    link.symlink_to(path)
    calls = (
        hook.edit(path, f"{OLD}one();\n"),
        hook.edit(link, f"{OLD}one();\ntwo();\n"),
    )
    report = hook.finish(*calls).report()
    assert "found 2 new problems in 1 changed file" in report
    assert "link.js" not in report
