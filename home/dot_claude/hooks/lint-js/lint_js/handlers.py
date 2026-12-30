"""Answer each kind of hook event."""

from __future__ import annotations

import os
from pathlib import Path
from typing import TYPE_CHECKING

from .commands import find_snippets
from .events import Batch, CommandRequest
from .files import is_code_file, lint_files
from .linter import lint_snippets
from .processes import HookError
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
    findings = lint_snippets(find_snippets(event.command))
    return build_denial(findings, event.command) if findings else None


def handle_batch(event: Batch) -> SyncHookJSONOutput | None:
    """Return the reply to PostToolBatch, or None if there is nothing new."""
    texts = event.notes.take_changes(event.calls)
    files = lint_files(texts)
    for file in files:
        if file.is_broken:
            event.notes.keep(file.path, texts[file.path])
    changed = [file for file in files if file.findings]
    return build_report(changed, project_dir()) if changed else None


def handle(event: Event) -> SyncHookJSONOutput | None:
    """Return the reply to an event, if there is one."""
    if isinstance(event, CommandRequest):
        return handle_request(event)
    if isinstance(event, Batch):
        return handle_batch(event)
    if is_code_file(event.path):
        event.notes.add_change(event.call, event.path, event.before)
    return None
