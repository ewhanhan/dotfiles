"""Tests for the scripts that Claude edits."""

from __future__ import annotations

import re
import subprocess
from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from pathlib import Path

    from .conftest import Hook

BASH4_ARRAY = "not support mapfile or readarray"
BASH4_DECLARE = "not support declare -A, -g or -n"
BASH4_EXPANSION = "not support ${x,,}, ${x^^} or ${x@Q}"
SED_LONG = "lint-shell(sed-long-option)"


@pytest.fixture(scope="session")
def optional_checks() -> str:
    """Return ShellCheck's description of its optional checks."""
    return subprocess.run(
        ["shellcheck", "--list-optional"],
        capture_output=True,
        encoding="utf-8",
        check=True,
    ).stdout


@pytest.mark.parametrize(
    ("name", "rule", "code"),
    [
        (
            "add-default-case",
            "SC2249",
            'case "${HOME}" in a) echo hi ;; esac',
        ),
        ("avoid-negated-conditions", "SC2335", '[[ ! "${HOME}" -eq 1 ]]'),
        ("avoid-nullary-conditions", "SC2244", '[[ "${HOME}" ]]'),
        ("check-unassigned-uppercase", "SC2154", 'echo "${NOT_ASSIGNED}"'),
        ("deprecate-which", "SC2230", "which ls"),
        ("quote-safe-variables", "SC2248", "n=1; echo ${n}"),
        ("require-double-brackets", "SC2292", '[ -n "${HOME}" ]'),
        ("require-double-equals", "SC2338", '[[ "${HOME}" = "/" ]]'),
        ("require-variable-braces", "SC2250", 'echo "$HOME"'),
        ("useless-use-of-cat", "SC2002", "cat file | sort"),
    ],
)
def test_optional_check_is_on(
    hook: Hook, optional_checks: str, name: str, rule: str, code: str
) -> None:
    if name not in optional_checks.split():
        pytest.skip(f"this ShellCheck does not have {name}")
    script = hook.write_script("script.sh", code)
    assert f" shellcheck({rule}): " in hook.send_edit(script).report()


@pytest.mark.parametrize(
    ("text", "code"),
    [
        pytest.param("shellcheck(SC2164)", "cd /tmp/build", id="default check"),
        pytest.param(BASH4_ARRAY, "mapfile -t lines", id="mapfile"),
        pytest.param(BASH4_ARRAY, "readarray lines", id="readarray"),
        pytest.param(BASH4_DECLARE, "declare -A map", id="declare -A"),
        pytest.param(BASH4_DECLARE, "declare -g name", id="declare -g"),
        pytest.param(
            BASH4_DECLARE, "typeset -r -n name=other", id="typeset -r -n"
        ),
        pytest.param(BASH4_EXPANSION, 'echo "${1,,}"', id="lowercase"),
        pytest.param(BASH4_EXPANSION, 'echo "${x^}"', id="capitalized"),
        pytest.param(
            BASH4_EXPANSION, 'echo "${list[0]^^}"', id="uppercase array"
        ),
        pytest.param(BASH4_EXPANSION, 'echo "${x@Q}"', id="quoted"),
        pytest.param("lint-shell(sed-i)", "sed -i 's/a/b/' f", id="sed -i"),
        pytest.param(
            "lint-shell(sed-i)",
            "sed -i '' 's/a/b/' f",
            id="sed -i, separate suffix",
        ),
        pytest.param(
            "lint-shell(sed-i)",
            "sed -i'' 's/a/b/' f",
            id="sed -i, attached suffix",
        ),
        pytest.param(
            "lint-shell(sed-i)", "sed -i -e 's/a/b/' f", id="sed -i -e"
        ),
        pytest.param("lint-shell(sed-i)", "sed -Ei 's/a/b/' f", id="sed -Ei"),
        pytest.param(
            "lint-shell(sed-i)", "sed -n -i 's/a/b/p' f", id="sed -n -i"
        ),
        pytest.param(SED_LONG, "sed --in-place 's/a/b/' f", id="--in-place"),
        pytest.param(
            SED_LONG, "sed --in-place=.bak 's/a/b/' f", id="--in-place=.bak"
        ),
        pytest.param(SED_LONG, "sed --quiet '/x/p' f", id="--quiet"),
        pytest.param(
            SED_LONG, "sed -n --expression='/x/p' f", id="--expression"
        ),
        pytest.param(
            "lint-shell(sed-i)",
            "find . -exec sed -i 's/a/b/' {} +",
            id="sed -i inside find",
        ),
        pytest.param(
            "lint-shell(sed-i)", "sed -e 's/a/b/' -i f", id="sed -e -i"
        ),
        pytest.param(
            "lint-shell(sed-i)", "sed 's/a;b/c/' -i f", id="-i after a script"
        ),
        pytest.param(
            "lint-shell(sed-i)",
            r"""sed "s/\"a\"/b/" -i f""",
            id="-i after an escaped quote",
        ),
        pytest.param(
            "lint-shell(sed-i)", "(sed 's/a/b/' f -i)", id="-i at the end"
        ),
        pytest.param("lint-shell(sed-i)", "sed -ie 's/a/b/' f", id="sed -ie"),
        pytest.param("lint-shell(sed-i)", "sed -iE 's/a/b/' f", id="sed -iE"),
    ],
)
def test_problem_is_reported(hook: Hook, text: str, code: str) -> None:
    script = hook.write_script("script.sh", code)
    assert text in hook.send_edit(script).report()


@pytest.mark.parametrize(
    "code",
    [
        pytest.param('printf "ok\\n"', id="clean code"),
        pytest.param(
            'declare -r list=(a b); echo "${list[@]}"', id="declare -r"
        ),
        pytest.param(
            'declare -a list=(a b); echo "${list[@]}"', id="declare -a"
        ),
        pytest.param(
            'name="a,b"; echo "${name/,/^}" "${name:-a,b}"',
            id="comma in an expansion",
        ),
        pytest.param("sed -i.bak 's/a/b/' f", id="sed -i.bak"),
        pytest.param("sed 's/-i/x/' f", id="-i inside a sed pattern"),
        pytest.param("grep -i sed f", id="grep -i sed"),
        pytest.param("sed --version", id="sed --version"),
        pytest.param("sed 's/ --a/b/' f", id="-- inside a sed pattern"),
        pytest.param("sed -n -- '/x/p' f", id="sed --"),
        pytest.param("sed 's/a/b/' f | grep --quiet x", id="grep --quiet"),
        pytest.param("sed 's/a/b/' f | grep -i x", id="grep -i after sed"),
        pytest.param("sed 's/a/b/' f; grep -i x f", id="grep -i in a list"),
        pytest.param("sed 's/a -i b/c/' f", id="-i as a word in a script"),
        pytest.param("sed 's/a/b/' f # not -i f", id="-i in a comment"),
        pytest.param("sed -e 's/a/b/' -i.bak f", id="sed -e -i.bak"),
        pytest.param("echo hi # sed -i 's/a/b/' f", id="sed -i in a comment"),
        pytest.param("echo hi # mapfile", id="mapfile in a comment"),
    ],
)
def test_good_script_is_allowed(hook: Hook, code: str) -> None:
    hook.send_edit(hook.write_script("script.sh", code)).assert_silent()


def test_empty_script_needs_a_shebang(hook: Hook) -> None:
    script = hook.write("empty.sh", "")
    assert "shellcheck(SC2148)" in hook.send_edit(script).report()


def test_problem_names_its_line(hook: Hook) -> None:
    script = hook.write_script("script.sh", "echo hi\nsed -i 's/a/b/' f")
    assert "[script.sh:3:5]" in hook.send_edit(script).report()


@pytest.mark.parametrize(
    ("rule", "column", "code"),
    [
        ("bash4", 7, "true; mapfile -t _"),
        ("bash4", 7, "true; declare -r -A map"),
        ("bash4", 7, 'echo "${HOME^^}"'),
        ("sed-long-option", 8, "sed -n --quiet '/x/p' f"),
        ("sed-i", 8, "sed -n -i 's/a/b/p' f"),
    ],
)
def test_own_check_names_the_column(
    hook: Hook, rule: str, column: int, code: str
) -> None:
    report = hook.send_edit(hook.write_script("script.sh", code)).report()
    assert re.search(
        rf"lint-shell\({rule}\): .* \[script\.sh:2:{column}\]$",
        report,
        re.MULTILINE,
    )


def test_sourced_file_is_found_from_the_folder_of_the_script(
    hook: Hook,
) -> None:
    hook.write_script("lib/names.sh", 'export greeting="hello"')
    script = hook.write_script(
        "lib/greet.sh", 'source names.sh\necho "${greeting}"'
    )
    hook.send_edit(script).assert_silent()


CASE_WITH_BASH4_SYNTAX = """\
case "${1}" in
  a) echo a ;;&
  *) echo other ;;
esac
"""


def test_newer_bash_is_allowed_when_the_shebang_can_find_it(
    hook: Hook,
) -> None:
    code = f"#!/usr/bin/env bash\nmapfile -t _\n{CASE_WITH_BASH4_SYNTAX}"
    hook.send_edit(hook.write("new.sh", code)).assert_silent()


def test_syntax_that_bash_3_rejects_is_reported(hook: Hook) -> None:
    version = subprocess.run(
        ["/bin/bash", "-c", r'printf "%s\n" "${BASH_VERSINFO[0]}"'],
        capture_output=True,
        encoding="utf-8",
        check=True,
    ).stdout.strip()
    if version != "3":
        pytest.skip(f"/bin/bash is version {version}")
    script = hook.write_script("new.sh", CASE_WITH_BASH4_SYNTAX)
    report = hook.send_edit(script).report()
    assert " \N{MULTIPLICATION SIGN} bash(syntax): syntax error" in report
    assert "[new.sh:3:1]" in report


def test_bats_files_may_do_what_tests_need(hook: Hook) -> None:
    # ShellCheck reports a changed PATH only when a later test reads it.
    code = r"""#!/usr/bin/env bats
@test "single quotes, a changed PATH and a variable from Bats" {
  export PATH="/mock:${PATH}"
  printf '%s\n' 'echo "${HOME}"' >"${BATS_ANYTHING}/script"
}
@test "PATH again, and a sample with sed -i" {
  echo "${PATH}" "sed -i s/a/b/ f"
}
"""
    hook.send_edit(hook.write("example.bats", code)).assert_silent()


# === WHICH FILES ===


@pytest.mark.parametrize(
    ("name", "first_line"),
    [
        ("bin/tool", "#!/bin/sh"),
        ("bin/tool", "#!/bin/bash"),
        ("bin/tool", "#!/bin/dash"),
        ("bin/tool", "#!/bin/ksh"),
        ("bin/tool", "#!/usr/bin/env bash"),
        ("bin/tool", "#!/usr/bin/env -S bash -u"),
        ("library.sh", "# shellcheck shell=bash"),
        ("library.bash", "# shellcheck shell=bash"),
        ("name with spaces.sh", "#!/bin/bash"),
    ],
)
def test_shell_script_is_linted(hook: Hook, name: str, first_line: str) -> None:
    path = hook.write(name, f"{first_line}\ncd /tmp/build\n")
    assert f"[{name}:2:1]" in hook.send_edit(path).report()


@pytest.mark.parametrize(
    ("name", "first_line"),
    [
        ("bin/tool", "#!/bin/zsh"),
        ("bin/tool", "#!/usr/bin/env python3"),
        ("notes.md", "# Notes"),
        ("run.sh.tmpl", "#!/bin/bash"),
        ("plugin.zsh", "#!/bin/bash"),
    ],
)
def test_other_file_is_ignored(hook: Hook, name: str, first_line: str) -> None:
    path = hook.write(name, f"{first_line}\ncd /tmp/build\n")
    hook.send_edit(path).assert_silent()


def test_file_that_write_created_is_linted(hook: Hook) -> None:
    script = hook.write_script("new.sh", "cd /tmp/build")
    assert "shellcheck(SC2164)" in hook.send_edit(script, tool="Write").report()


def test_file_that_read_opened_is_ignored(hook: Hook) -> None:
    script = hook.write_script("old.sh", "cd /tmp/build")
    hook.send_edit(script, tool="Read").assert_silent()


def test_file_outside_the_project_is_ignored(
    hook: Hook, tmp_path: Path
) -> None:
    script = tmp_path / "outside.sh"
    script.write_text("#!/bin/bash\ncd /tmp/build\n", encoding="utf-8")
    hook.send_edit(script).assert_silent()


def test_file_that_no_longer_exists_is_ignored(hook: Hook) -> None:
    hook.send_edit(hook.project / "deleted.sh").assert_silent()


def test_file_edited_twice_is_reported_once(hook: Hook) -> None:
    script = hook.write_script("twice.sh", "cd /tmp/build")
    text = hook.send_edit(script, script).report()
    assert (
        "found 1 problem in 1 edited script: \N{WARNING SIGN} 1 warning."
        in text
    )
