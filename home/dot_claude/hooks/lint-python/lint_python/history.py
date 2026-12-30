"""Tell new problems from the ones that were there before Claude's changes."""

from __future__ import annotations

import difflib
import shutil
import tempfile
from collections import Counter, defaultdict
from dataclasses import replace
from pathlib import Path
from typing import TYPE_CHECKING

from .changes import read_text
from .linters import Finding, lint_files

if TYPE_CHECKING:
    from collections.abc import Iterable
    from collections.abc import Set as AbstractSet

    from .notes import Texts
    from .projects import Target


def restore_files(root: Path, copy: Path, texts: Texts) -> None:
    """Write files as they were before Claude's changes."""
    for path, text in texts.items():
        restored = copy / path.relative_to(root)
        restored.parent.mkdir(parents=True, exist_ok=True)
        if text is None or restored.exists():
            continue
        restored.write_text(text, encoding="utf-8")
        if path.exists():
            shutil.copymode(path, restored)


def link_children(folder: Path, copy: Path, skipped: AbstractSet[Path]) -> None:
    """Fill a folder with links to what it lacks from another one."""
    children = set(folder.iterdir()) if folder.is_dir() else set()
    for child in children - skipped:
        link = copy / child.name
        # macOS ignores case, so another name can be the same file.
        if not link.exists():
            link.symlink_to(child)


def restore_project(root: Path, copy: Path, texts: Texts) -> None:
    """Make a copy of a project as it was before Claude's changes.

    Only the changed files are real. Everything else is a link, so write the
    files first: text that goes to a link would replace the user's file.
    """
    restore_files(root, copy, texts)
    folders = {
        folder
        for path in texts
        for folder in path.parents
        if folder.is_relative_to(root)
    }
    for folder in folders:
        link_children(folder, copy / folder.relative_to(root), texts.keys())


def lint_before(
    target: Target, paths: list[Path], texts: Texts
) -> list[Finding]:
    """Return the findings for files as they were before Claude's changes."""
    texts = {
        path: text
        for path, text in texts.items()
        if path.is_relative_to(target.root)
    }
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder).resolve()
        restore_project(target.root, root, texts)
        copies = [root / path.relative_to(target.root) for path in paths]
        found = lint_files(target.move(root), copies)
    return [
        replace(item, path=target.root / item.path.relative_to(root))
        for item in found
    ]


def map_lines(before: str, after: str) -> dict[int, int]:
    """Return the new line number of each line that did not change."""
    matcher = difflib.SequenceMatcher(
        None, before.split("\n"), after.split("\n")
    )
    return {
        old + offset + 1: new + offset + 1
        for old, new, size in matcher.get_matching_blocks()
        for offset in range(size)
    }


def mark_older(
    findings: list[Finding], old: list[Finding], lines: dict[int, int]
) -> list[Finding]:
    """Return the findings for one file, with the older ones marked.

    A finding is older if the file had the same one before. When there are more
    of them now, those on unchanged lines are the older ones.

    SYNC(older-problems): lint_js/files.py in ../lint-js does the same, but it
    leaves out the older ones.
    """
    remaining = Counter((found.rule, found.message) for found in old)
    places = {
        (found.rule, found.message, lines.get(found.line)) for found in old
    }

    def has_moved(found: Finding) -> bool:
        return (found.rule, found.message, found.line) not in places

    marked: list[Finding] = []
    for found in sorted(findings, key=has_moved):
        kind = (found.rule, found.message)
        marked.append(replace(found, is_new=remaining[kind] <= 0))
        remaining[kind] -= 1
    return marked


def group_by_path(findings: Iterable[Finding]) -> dict[Path, list[Finding]]:
    """Return the findings for each file."""
    groups: defaultdict[Path, list[Finding]] = defaultdict(list)
    for found in findings:
        groups[found.path].append(found)
    return groups


def lint_changes(
    target: Target, paths: list[Path], texts: Texts
) -> list[Finding]:
    """Return the findings for changed files, with the older ones marked."""
    findings = group_by_path(lint_files(target, paths))
    # Only a file that has problems now can have older ones.
    old_paths = [path for path in findings if texts.get(path) is not None]
    old = group_by_path(
        lint_before(target, old_paths, texts) if old_paths else []
    )
    return [
        marked
        for path, found in findings.items()
        for marked in mark_older(
            found,
            old.get(path, []),
            map_lines(texts.get(path) or "", read_text(path)),
        )
    ]
