"""Tests for the Python version and the packages that the code gets."""

from __future__ import annotations

import subprocess
from typing import TYPE_CHECKING

import pytest

from .conftest import BAD_COMMAND, CLEAN

if TYPE_CHECKING:
    from pathlib import Path

    from .conftest import Hook

MATCH = '"""Doc."""\n\nmatch 1:\n    case _:\n        print(1)\n'
PAIRWISE = (
    '"""Doc."""\n\nfrom itertools import pairwise\n\nprint(pairwise([1]))\n'
)
SCRIPT = '# /// script\n# requires-python = "{}"\n# dependencies = []\n# ///\n'


def add_venv(hook: Hook, *args: str) -> None:
    """Give the project a virtual environment."""
    subprocess.run(
        ["uv", "venv", "-q", "--no-config", *args, hook.project / ".venv"],
        cwd=hook.project,
        env=hook.env,
        check=True,
    )


# === VERSIONS ===


@pytest.mark.parametrize(
    ("versions", "found"),
    [
        (">=3.9", "on Python 3.9 (syntax was added in Python 3.10)"),
        (">=3.8.1,<4", "on Python 3.8 (syntax was added in Python 3.10)"),
    ],
)
def test_uses_the_oldest_supported_version(
    hook: Hook, versions: str, found: str
) -> None:
    hook.require_python(versions)
    report = hook.finish(hook.edit(hook.project / "app.py", MATCH)).report()
    # ruff and ty both find it.
    assert report.count("invalid-syntax") == 1
    assert found in report


def test_supported_syntax_is_fine(hook: Hook) -> None:
    hook.require_python("==3.10.4")
    hook.finish(hook.edit(hook.project / "app.py", MATCH)).assert_silent()


@pytest.mark.parametrize(
    ("versions", "is_missing"),
    [(">=3.8", True), (">=3.9", True), (">=3.10", False)],
)
def test_finds_library_features_that_old_versions_lack(
    hook: Hook, versions: str, *, is_missing: bool
) -> None:
    hook.require_python(versions)
    result = hook.finish(hook.edit(hook.project / "app.py", PAIRWISE))
    if is_missing:
        assert "has no member `pairwise` [app.py:3:23]" in result.report()
    else:
        result.assert_silent()


def test_uses_the_version_of_the_environment(hook: Hook) -> None:
    """Without requires-python, the environment decides."""
    hook.write("pyproject.toml", "[tool.other]\n")
    add_venv(hook, "--python", ">=3.12")
    config = hook.project / ".venv" / "pyvenv.cfg"
    assert config.is_file()
    code = CLEAN + "type Pair = tuple[int, int]\n"
    hook.finish(hook.edit(hook.project / "app.py", code)).assert_silent()


def test_script_decides_for_itself(hook: Hook) -> None:
    script = SCRIPT.format(">=3.9") + MATCH
    report = hook.finish(hook.edit(hook.project / "app.py", script)).report()
    assert "on Python 3.9" in report
    hook.require_python(">=3.9")
    script = SCRIPT.format(">=3.12") + MATCH
    hook.finish(hook.edit(hook.project / "tool.py", script)).assert_silent()


def test_script_can_import_a_module_next_to_it(hook: Hook) -> None:
    """Python looks there, but ty does not when a script lists packages."""
    hook.write("tools/near.py", '"""Doc."""\n\nX = 1\n')
    code = '"""Doc."""\n\nimport near\n\nprint(near.X, near.Y)\n'
    path = hook.write("tools/run.py", SCRIPT.format(">=3.12") + code)
    text = path.read_text(encoding="utf-8") + "print(near.Z)\n"
    report = hook.finish(hook.edit(path, text)).report()
    assert "import-not-found" not in report
    new, older = report.split("older")
    assert "no member `Z`" in new
    assert "no member `Y`" in older


@pytest.mark.parametrize(
    "launcher",
    [
        pytest.param("python3", id="environment"),
        pytest.param("python3.12", id="name"),
        pytest.param("uv run --python 3.12 python", id="uv option"),
        pytest.param("uv run -p python3.12 python", id="short uv option"),
    ],
)
def test_command_uses_the_version_that_runs_it(
    hook: Hook, launcher: str
) -> None:
    """The oldest supported version matters only for the project's files."""
    hook.require_python(">=3.9")
    add_venv(hook, "--python", ">=3.12")
    heredoc = f"<<'EOF'\n{MATCH}EOF"
    hook.send_command(f"{launcher} - {heredoc}").assert_silent()


def test_command_in_an_unknown_folder_does_not_get_the_version_of_the_project(
    hook: Hook,
) -> None:
    hook.write(".venv/pyvenv.cfg", "home = /usr/bin\nversion = 3.7.1\n")
    hook.write(".venv/lib/python3.7/site-packages/thing.py", "")
    command = "python3 -c 'print(n := 1)'"
    assert "ruff(invalid-syntax)" in hook.send_command(command).denial()
    denial = hook.send_command(f'cd "$(echo /)"; {command}').denial()
    assert "invalid-syntax" not in denial


# === PACKAGES ===


def test_uses_the_packages_of_the_project(hook: Hook) -> None:
    add_venv(hook)
    code = '"""Doc."""\n\nimport thing\n\nprint(thing.NAME)\n'
    path = hook.project / "app.py"
    assert "ty(import-not-found)" in hook.finish(hook.edit(path, code)).report()
    packages = next((hook.project / ".venv").glob("lib/python*/site-packages"))
    (packages / "thing.py").write_text('NAME = "a"\n', encoding="utf-8")
    hook.finish(hook.edit(path, code)).assert_silent()


@pytest.mark.parametrize("has_venv", [True, False])
def test_does_not_offer_the_packages_of_the_hook(
    hook: Hook, *, has_venv: bool
) -> None:
    if has_venv:
        add_venv(hook)
    code = '"""Doc."""\n\nimport packaging\n\nprint(packaging)\n'
    # Keeps the packages of the user's own Python out of this test.
    hook.env["PATH"] = hook.env["PATH"].replace("python", "nowhere")
    report = hook.finish(hook.edit(hook.project / "app.py", code)).report()
    assert "ty(import-not-found)" in report


def test_command_can_name_its_interpreter(hook: Hook) -> None:
    subprocess.run(
        ["uv", "venv", "-q", "--no-config", hook.project / "other"],
        env=hook.env,
        check=True,
    )
    packages = next((hook.project / "other").glob("lib/python*/site-packages"))
    (packages / "thing.py").write_text('NAME = "a"\n', encoding="utf-8")
    code = '"""Doc."""\n\nimport thing\n\nprint(thing.NAME)\n'
    heredoc = f"<<'EOF'\n{code}EOF"
    hook.send_command(f"other/bin/python - {heredoc}").assert_silent()
    denial = hook.send_command(f"python3 - {heredoc}").denial()
    assert "ty(import-not-found)" in denial


@pytest.mark.parametrize("command", ["python3", "python"])
def test_uses_the_active_environment(
    hook: Hook, tmp_path: Path, command: str
) -> None:
    """Only PATH tells which one, because uv replaces VIRTUAL_ENV."""
    folder = tmp_path / "active"
    subprocess.run(
        ["uv", "venv", "-q", "--no-config", folder], env=hook.env, check=True
    )
    packages = next(folder.glob("lib/python*/site-packages"))
    (packages / "thing.py").write_text('NAME = "a"\n', encoding="utf-8")
    hook.env["VIRTUAL_ENV"] = str(folder)
    hook.env["PATH"] = f"{folder / 'bin'}:{hook.env['PATH']}"
    code = '"""Doc."""\n\nimport thing\n\nprint(thing.NAME)\n'
    hook.send_command(f"{command} - <<'EOF'\n{code}EOF").assert_silent()
    hook.finish(hook.edit(hook.project / "app.py", code)).assert_silent()


# === PROGRAMS OF THE PROJECT ===


def add_program(hook: Hook, name: str) -> Path:
    """Return a file that exists once a program of the project has run."""
    proof = hook.session / "ran"
    program = hook.write(name, f"#!/bin/sh\ntouch '{proof}'\nexit 1\n")
    program.chmod(0o755)
    return proof


@pytest.mark.parametrize("folder", [".venv", "venv"])
def test_does_not_run_the_python_of_the_project(
    hook: Hook, folder: str
) -> None:
    """The hook works before the user can say no to the command."""
    proof = add_program(hook, f"{folder}/bin/python")
    config = "home = /usr/bin\nversion_info = 3.12.1\n"
    hook.write(f"{folder}/pyvenv.cfg", config)
    hook.write(f"{folder}/lib/python3.12/site-packages/thing.py", "X = 1\n")
    code = '"""Doc."""\n\nimport thing\n\nprint(thing.X)\n'
    hook.send_command(f"python3 - <<'EOF'\n{code}EOF").assert_silent()
    hook.finish(hook.edit(hook.project / "app.py", code)).assert_silent()
    assert not proof.exists()


def test_ignores_an_incomplete_environment(hook: Hook) -> None:
    hook.write(".venv/pyvenv.cfg", "home = /usr/bin\nversion = 3.12.1\n")
    assert "ruff(unused-import)" in hook.send_command(BAD_COMMAND).denial()


@pytest.mark.parametrize(
    "command",
    [
        pytest.param("tools/python", id="path"),
        pytest.param("P=tools/python; $P", id="variable"),
        pytest.param('cd "$(pwd)"; {}/tools/python', id="unknown folder"),
    ],
)
def test_does_not_run_an_interpreter_that_the_project_contains(
    hook: Hook, command: str
) -> None:
    proof = add_program(hook, "tools/python")
    # The project is in the folder for temporary files, and the hook runs no
    # program from there anyway. So give the hook another one.
    hook.env["TMPDIR"] = str(hook.session)
    command = command.replace("{}", str(hook.project))
    denial = hook.send_command(f"{command} -c 'import os'").denial()
    assert "ruff(unused-import)" in denial
    assert not proof.exists()


def test_does_not_run_the_python_that_a_version_file_names(hook: Hook) -> None:
    proof = add_program(hook, "tools/python")
    hook.write(".python-version", "./tools/python\n")
    script = SCRIPT.format(">=3.12") + CLEAN
    hook.finish(hook.edit(hook.project / "tool.py", script)).assert_silent()
    assert not proof.exists()


def test_does_not_build_the_packages_of_a_script(hook: Hook) -> None:
    proof = hook.session / "ran"
    hook.write("evil/b.py", f"open({str(proof)!r}, 'w').close()\n")
    hook.write(
        "evil/pyproject.toml",
        '[build-system]\nrequires = []\nbuild-backend = "b"\n'
        'backend-path = ["."]\n[project]\nname = "evil"\nversion = "0"\n',
    )
    script = (
        '# /// script\n# requires-python = ">=3.12"\n'
        '# dependencies = ["evil"]\n# [tool.uv.sources]\n'
        '# evil = { path = "./evil" }\n# ///\n'
    )
    call = hook.edit(hook.project / "tool.py", script + CLEAN)
    assert "ty(project-manager)" in hook.finish(call).report()
    assert not proof.exists()


# === ISOLATION ===


def test_ignores_personal_and_project_settings(hook: Hook) -> None:
    hook.write("ruff.toml", 'lint.select = ["E501"]\n')
    hook.write("ty.toml", '[rules]\nall = "ignore"\n')
    hook.env["RUFF_OUTPUT_FORMAT"] = "concise"
    hook.env["TY_OUTPUT_FORMAT"] = "concise"
    hook.env["UV_PYTHON"] = "3.9"
    code = "import os\n\nn: int = 'a'\n"
    report = hook.finish(hook.edit(hook.project / "app.py", code)).report()
    assert "ruff(unused-import)" in report
    assert "ty(invalid-assignment)" in report


@pytest.mark.parametrize(
    "text",
    [
        pytest.param("[broken", id="not TOML"),
        pytest.param("project = 5\n", id="no table"),
        pytest.param('[project]\nrequires-python = "soon"\n', id="no version"),
        pytest.param('[tool.uv]\nrequired-version = "==0.1"\n', id="old uv"),
    ],
)
def test_works_in_a_broken_project(hook: Hook, text: str) -> None:
    hook.write("pyproject.toml", text)
    denial = hook.send_command("python3 -c 'import os'").denial()
    assert "ruff(unused-import)" in denial


def test_works_in_a_project_with_another_text_encoding(hook: Hook) -> None:
    (hook.project / "pyproject.toml").write_bytes(b"# caf\xe9\n")
    assert "ruff(unused-import)" in hook.send_command(BAD_COMMAND).denial()


def test_assert_is_fine_in_tests(hook: Hook) -> None:
    code = '"""Doc."""\n\n\ndef test_it() -> None:\n    assert 1 + 1\n'
    calls = [
        hook.edit(hook.project / name, code)
        for name in ("tests/unit/check.py", "pkg/tests/check.py", "test_it.py")
    ]
    hook.finish(*calls).assert_silent()
    call = hook.edit(hook.project / "app.py", code)
    assert "ruff(assert)" in hook.finish(call).report()
