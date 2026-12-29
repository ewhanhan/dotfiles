"""Read the hook input. Only this module knows its format.

https://code.claude.com/docs/en/hooks#hook-input-and-output
"""

from __future__ import annotations

import json
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from .commands import Command, replace_surrogates
from .notes import Notes
from .processes import HookError


@dataclass(frozen=True)
class ToolCall:
    """A tool call, and the notes of the session that it belongs to."""

    call: str
    notes: Notes


@dataclass(frozen=True)
class CommandRequest(ToolCall):
    """PreToolUse: a command that Claude is about to run."""

    command: Command


@dataclass(frozen=True)
class CommandResult(ToolCall):
    """PostToolUse or PostToolUseFailure: a command that ran."""

    command: Command
    has_failed: bool
    # The changes that Claude Code recorded.
    diff: dict[str, Any]

    @property
    def is_git_move(self) -> bool:
        """Whether Git replaced the files, as in: git checkout."""
        return bool(self.diff.get("skipped"))


@dataclass(frozen=True)
class EditResult(ToolCall):
    """PostToolUse: a file that Edit or Write changed."""

    path: Path
    # None for a new file.
    before: str | None


@dataclass(frozen=True)
class Batch:
    """PostToolBatch: the tool calls that just finished together."""

    calls: list[str]
    notes: Notes


type ToolResult = CommandResult | EditResult
type Event = CommandRequest | ToolResult | Batch


def get_field[T](parent: object, name: str, kind: type[T]) -> T:
    """Return a field of a JSON object.

    A missing field is an error, because an empty value would look like clean
    code.

    Raises:
        HookError: The field is missing or has another type.
    """
    value = parent.get(name) if isinstance(parent, dict) else None
    if not isinstance(value, kind):
        message = f"no valid {name} in the hook input"
        raise HookError(message)
    return value


def parse_notes(event: dict[str, Any]) -> Notes:
    """Return the notes of the session.

    Claude Code deletes its scratchpad folder together with the session. A
    session without one gets a folder that the system deletes.
    """
    parent = event.get("scratchpad_dir") or tempfile.gettempdir()
    session = get_field(event, "session_id", str)
    return Notes(Path(parent) / f".lint-python-{session}")


def parse_command(event: dict[str, Any]) -> Command:
    """Return the command of a tool call."""
    tool_input = get_field(event, "tool_input", dict)
    return Command(
        text=replace_surrogates(get_field(tool_input, "command", str)),
        folder=Path(get_field(event, "cwd", str)),
    )


def parse_request(event: dict[str, Any]) -> CommandRequest:
    """Return the command that Claude is about to run."""
    return CommandRequest(
        call=get_field(event, "tool_use_id", str),
        notes=parse_notes(event),
        command=parse_command(event),
    )


def parse_command_result(event: dict[str, Any]) -> CommandResult:
    """Return what is known about a command that ran."""
    # A command that fails has no response.
    has_failed = event["hook_event_name"] == "PostToolUseFailure"
    response = {} if has_failed else get_field(event, "tool_response", dict)
    return CommandResult(
        call=get_field(event, "tool_use_id", str),
        notes=parse_notes(event),
        command=parse_command(event),
        has_failed=has_failed,
        diff=response.get("bashEditDiff", {}),
    )


def parse_edit_result(event: dict[str, Any]) -> EditResult:
    """Return the change that Edit or Write made."""
    path = get_field(get_field(event, "tool_input", dict), "file_path", str)
    # Claude Code does not document originalFile. It is null for a new file.
    before = get_field(event, "tool_response", dict).get("originalFile")
    return EditResult(
        call=get_field(event, "tool_use_id", str),
        notes=parse_notes(event),
        path=Path(get_field(event, "cwd", str)) / path,
        before=before,
    )


def parse_tool_result(event: dict[str, Any]) -> ToolResult:
    """Return what a tool call did."""
    if get_field(event, "tool_name", str) == "Bash":
        return parse_command_result(event)
    return parse_edit_result(event)


def parse_batch(event: dict[str, Any]) -> Batch:
    """Return the tool calls that finished together."""
    calls = get_field(event, "tool_calls", list)
    return Batch(
        calls=[get_field(call, "tool_use_id", str) for call in calls],
        notes=parse_notes(event),
    )


PARSERS = {
    "PreToolUse": parse_request,
    "PostToolUse": parse_tool_result,
    "PostToolUseFailure": parse_tool_result,
    "PostToolBatch": parse_batch,
}


def parse_event(text: bytes) -> Event:
    """Return the event that the hook input describes.

    Raises:
        HookError: The input is not a JSON object, or the hook does not handle
            the event.
    """
    try:
        event = json.loads(text)
    except ValueError as error:
        message = f"the hook input is not JSON: {error}"
        raise HookError(message) from error
    if not isinstance(event, dict):
        message = "the hook input is not a JSON object"
        raise HookError(message)
    name = get_field(event, "hook_event_name", str)
    if name not in PARSERS:
        message = f"the hook does not handle the event: {name}"
        raise HookError(message)
    return PARSERS[name](event)
