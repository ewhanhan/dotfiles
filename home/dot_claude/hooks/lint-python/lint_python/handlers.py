"""Answer each kind of hook event."""

from __future__ import annotations

import os
import re
from collections import defaultdict
from dataclasses import replace
from pathlib import Path
from typing import TYPE_CHECKING

from .changes import find_changes, read_text
from .commands import CommandReader
from .events import Batch, CommandRequest, CommandResult
from .history import lint_changes
from .linters import lint_snippet
from .processes import HookError
from .projects import Target, find_file_target
from .replies import build_denial, build_report

if TYPE_CHECKING:
    from claude_agent_sdk.types import SyncHookJSONOutput

    from .events import Event


def project_dir() -> Path:
    """Return the project that Claude Code runs in.

    Raises:
        HookError: Claude Code did not set the variable.
    """
    path = os.environ.get("CLAUDE_PROJECT_DIR", "")
    if not path:
        message = "CLAUDE_PROJECT_DIR is not set"
        raise HookError(message)
    return Path(path).resolve()


def handle_request(event: CommandRequest) -> SyncHookJSONOutput | None:
    """Return the reply to PreToolUse.

    None lets the normal permissions apply.
    """
    event.notes.add_start(event.call)
    # Most commands have no Python, so do not parse them.
    if not re.search(r"python|\buv\b", event.command.text):
        return None
    # The shell joins continued lines, so a line number can be too high.
    last_line = event.command.text.count("\n") + 1
    findings = [
        replace(found, line=min(found.line, last_line))
        for snippet in CommandReader(event.command).snippets
        for found in lint_snippet(snippet)
    ]
    return build_denial(findings) if findings else None


def handle_batch(event: Batch) -> SyncHookJSONOutput | None:
    """Return the reply to PostToolBatch, or None if there is nothing new."""
    targets: defaultdict[Target, list[Path]] = defaultdict(list)
    for path in event.notes.read_changed(event.calls):
        # A later call can delete the file.
        if path.is_file():
            targets[find_file_target(path, read_text(path))].append(path)
    if not targets:
        return None
    texts = event.notes.read_before()
    findings = [
        found
        for target, paths in targets.items()
        for found in lint_changes(target, paths, texts)
    ]
    has_new = any(found.is_new for found in findings)
    return build_report(findings, project_dir()) if has_new else None


def handle(event: Event) -> SyncHookJSONOutput | None:
    """Return the reply to an event, if there is one."""
    if isinstance(event, CommandRequest):
        return handle_request(event)
    if isinstance(event, Batch):
        return handle_batch(event)
    if isinstance(event, CommandResult) and event.is_git_move:
        event.notes.forget_newer(event.call)
    if texts := find_changes(event):
        event.notes.add_changes(event.call, texts)
    return None
