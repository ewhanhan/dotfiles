"""Find the Python files that a tool call changed."""

from __future__ import annotations

import re
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import TYPE_CHECKING, Any

from .commands import CommandReader
from .events import CommandResult, EditResult, ToolResult
from .processes import read_output

if TYPE_CHECKING:
    from .notes import Texts

PYTHON_SUFFIXES = {".py", ".pyi", ".pyw"}

PYTHON_SHEBANG = re.compile(r"#!.*(\bpython|\buv run\b.* (--script|-s)\b)")


def is_python_file(path: Path) -> bool:
    """Return whether a file is Python code.

    Templates are skipped, because the tools cannot parse their syntax.
    """
    if not path.is_file() or path.suffix == ".tmpl":
        return False
    if path.suffix in PYTHON_SUFFIXES:
        return True
    with path.open(encoding="utf-8", errors="replace") as file:
        return PYTHON_SHEBANG.match(file.readline(200)) is not None


def read_text(path: Path) -> str:
    """Return the text of a file."""
    return path.read_text(encoding="utf-8", errors="replace")


# === TEXT BEFORE A CHANGE ===


def undo_hunks(text: str, hunks: list[dict[str, Any]]) -> str | None:
    """Return the text before a diff.

    Return None if the diff does not fit, because the file changed again.
    """
    lines = text.split("\n")
    # From the end, so that the earlier line numbers stay right.
    for hunk in reversed(hunks):
        start = max(hunk["newStart"] - 1, 0)
        end = start + hunk["newLines"]
        # The first character of a line says which side it belongs to.
        after = [line[1:] for line in hunk["lines"] if line[:1] in {" ", "+"}]
        if lines[start:end] != after:
            return None
        lines[start:end] = [
            line[1:] for line in hunk["lines"] if line[:1] in {" ", "-"}
        ]
    return "\n".join(lines)


def read_committed(path: Path) -> str | None:
    """Return the last committed text of a file, or None if it has none."""
    return read_output("git", "-C", path.parent, "show", f"HEAD:./{path.name}")


# === COMMANDS ===


def read_diff(diff: dict[str, Any]) -> Texts:
    """Return the changed files whose text before is in the diff.

    Claude Code gives the hunks of only the first files.
    """
    texts: Texts = {}
    for file in diff.get("files", []):
        path = Path(file["filePath"])
        if file.get("hunks") and is_python_file(path):
            text = undo_hunks(read_text(path), file["hunks"])
            if text is not None:
                texts[path.resolve()] = text
    created = map(Path, diff.get("createdFiles", []))
    return texts | {
        path.resolve(): None for path in created if is_python_file(path)
    }


def list_uncommitted(folder: Path) -> set[Path]:
    """Return the files in the repository that differ from the last commit."""
    output = read_output(
        *("git", "-C", folder, "ls-files", "-z", "--modified", "--others"),
        *("--exclude-standard", "--", ":/"),
    )
    names = (output or "").split("\0")
    return {folder / name for name in names if name}


def find_newer(result: CommandResult) -> set[Path]:
    """Return the Python files that are newer than the start of a command.

    Claude Code records nothing outside Git repositories or for a command that
    fails. So look at the files that the command names, and then at uncommitted
    ones.
    """
    paths = CommandReader(result.command).names
    if result.has_failed or result.diff.get("unavailable"):
        paths |= list_uncommitted(result.command.folder)
    return {
        path.resolve()
        for path in paths
        if result.notes.is_newer(path, result.call) and is_python_file(path)
    }


def find_command_changes(result: CommandResult) -> Texts:
    """Return the Python files that a command changed."""
    if result.is_git_move:
        return {}
    texts = read_diff(result.diff)
    listed = map(Path, result.diff.get("changedFiles", []))
    changed = {path.resolve() for path in listed if is_python_file(path)}
    others = list((changed | find_newer(result)) - texts.keys())
    # A command can change so many files that one at a time takes too long.
    with ThreadPoolExecutor() as pool:
        committed = pool.map(read_committed, others)
        return texts | dict(zip(others, committed, strict=True))


def find_edit_changes(result: EditResult) -> Texts:
    """Return the file that Edit or Write changed, if it is Python."""
    if not is_python_file(result.path):
        return {}
    path = result.path.resolve()
    before = result.before
    return {path: read_committed(path) if before is None else before}


def find_changes(result: ToolResult) -> Texts:
    """Return the Python files that a tool call changed."""
    if isinstance(result, CommandResult):
        return find_command_changes(result)
    return find_edit_changes(result)
