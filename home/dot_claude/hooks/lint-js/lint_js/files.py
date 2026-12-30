"""Find the problems that Claude's changes added to files."""

from __future__ import annotations

import difflib
import re
from collections import Counter
from dataclasses import dataclass
from typing import TYPE_CHECKING

from .linter import FILE_RULES, Finding, has_syntax_error, lint_sources

if TYPE_CHECKING:
    from pathlib import Path

    from .notes import Texts

# oxlint refuses minified files.
CODE_FILE = re.compile(r"^(?!.*[._-]min\.).*\.([cm]?[jt]s|[jt]sx)$")


@dataclass(frozen=True)
class ChangedFile:
    """A file, and the problems that a change added to it."""

    path: Path
    source: bytes
    findings: list[Finding]
    # Whether a syntax error hides other problems.
    is_broken: bool


def is_code_file(path: Path) -> bool:
    """Return whether oxlint can check a file."""
    # oxlint skips the folders of Git.
    return bool(CODE_FILE.search(path.name)) and ".git" not in path.parts


def map_lines(before: bytes, after: bytes) -> dict[int, int]:
    """Return the new index of each line that did not change."""
    matcher = difflib.SequenceMatcher(
        None, before.split(b"\n"), after.split(b"\n")
    )
    return {
        old + offset: new + offset
        for old, new, size in matcher.get_matching_blocks()
        for offset in range(size)
    }


def find_line(finding: Finding, source: bytes) -> int:
    """Return the index of the line that has a problem."""
    return source.count(b"\n", 0, finding.offset)


def drop_older(
    findings: list[Finding], older: list[Finding], before: bytes, after: bytes
) -> list[Finding]:
    """Return the problems that the file did not have before.

    A problem is older if there was the same one before. When there are more of
    them now, those on unchanged lines are the older ones.

    SYNC(older-problems): lint_python/history.py in ../lint-python does the
    same, but it also reports the older ones.
    """
    lines = map_lines(before, after)
    if has_syntax_error(older) and not has_syntax_error(findings):
        # The error hid the older problems, so only changed lines are sure.
        unchanged = set(lines.values())
        return [
            found
            for found in findings
            if find_line(found, after) not in unchanged
        ]
    remaining = Counter((found.rule, found.message) for found in older)
    places = {
        (found.rule, found.message, lines.get(find_line(found, before)))
        for found in older
    }

    def has_moved(found: Finding) -> bool:
        line = find_line(found, after)
        return (found.rule, found.message, line) not in places

    new: list[Finding] = []
    for found in sorted(findings, key=has_moved):
        kind = (found.rule, found.message)
        if remaining[kind] <= 0:
            new.append(found)
        remaining[kind] -= 1
    return new


def lint_change(path: Path, before: str | None, after: str) -> ChangedFile:
    """Return a file with the problems that a change added.

    The path must be absolute. oxlint gets copies of the file.
    """
    # The rules have settings for some folders.
    name = str(path.relative_to(path.anchor))
    texts = [after] if before is None else [after, before]
    findings, *older = lint_sources(
        [(name, text) for text in texts], FILE_RULES
    )
    source = after.encode()
    new = findings
    if before is not None:
        new = drop_older(findings, older[0], before.encode(), source)
    return ChangedFile(path, source, new, has_syntax_error(findings))


def lint_files(texts: Texts) -> list[ChangedFile]:
    """Return the changed files with their new problems."""
    files: list[ChangedFile] = []
    for path, before in texts.items():
        # Another tool call can delete the file.
        if path.is_file():
            after = path.read_text(encoding="utf-8", errors="replace")
            # oxlint cannot read UTF-16.
            if "\0" not in after:
                files.append(lint_change(path, before, after))
    return files
