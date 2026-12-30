"""Read the hook input. Only this module knows its format.

https://code.claude.com/docs/en/hooks#hook-input-and-output
"""

from __future__ import annotations

import json
import tempfile
from dataclasses import dataclass
from pathlib import Path

from .notes import Notes
from .processes import HookError
from .shell import replace_surrogates


@dataclass(frozen=True)
class CommandRequest:
    """PreToolUse: a command that Claude is about to run."""

    command: str


@dataclass(frozen=True)
class EditResult:
    """PostToolUse: a file that Edit or Write changed."""

    call: str
    notes: Notes
    path: Path
    # None for a new file.
    before: str | None


@dataclass(frozen=True)
class Batch:
    """PostToolBatch: the tool calls that just finished together."""

    calls: list[str]
    notes: Notes


type Event = CommandRequest | EditResult | Batch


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


def parse_notes(event: dict[str, object]) -> Notes:
    """Return the notes of the session.

    Claude Code deletes its scratchpad folder together with the session. A
    session without one gets a folder that the system deletes.
    """
    if event.get("scratchpad_dir"):
        parent = get_field(event, "scratchpad_dir", str)
    else:
        parent = tempfile.gettempdir()
    session = get_field(event, "session_id", str)
    return Notes(Path(parent) / f".lint-js-{session}")


def parse_request(event: dict[str, object]) -> CommandRequest:
    """Return the command that Claude is about to run."""
    command = get_field(get_field(event, "tool_input", dict), "command", str)
    return CommandRequest(replace_surrogates(command))


def parse_before(response: dict[str, object]) -> str | None:
    """Return the text of a file before a change, or None for a new file."""
    # If the field is missing, that is an error, or else every problem in the
    # file would look new.
    if response.get("originalFile", "") is None:
        return None
    return replace_surrogates(get_field(response, "originalFile", str))


def parse_edit_result(event: dict[str, object]) -> EditResult:
    """Return the change that Edit or Write made."""
    path = get_field(get_field(event, "tool_input", dict), "file_path", str)
    return EditResult(
        call=get_field(event, "tool_use_id", str),
        notes=parse_notes(event),
        # A batch can change one file under two names.
        path=(Path(get_field(event, "cwd", str)) / path).resolve(),
        before=parse_before(get_field(event, "tool_response", dict)),
    )


def parse_batch(event: dict[str, object]) -> Batch:
    """Return the tool calls that finished together."""
    calls = get_field(event, "tool_calls", list)
    return Batch(
        calls=[get_field(call, "tool_use_id", str) for call in calls],
        notes=parse_notes(event),
    )


PARSERS = {
    "PreToolUse": parse_request,
    "PostToolUse": parse_edit_result,
    "PostToolBatch": parse_batch,
}


def parse_event(text: bytes) -> Event:
    """Return the event that the hook input describes.

    Raises:
        HookError: The input is not JSON, or the hook does not handle the event.
    """
    try:
        event = json.loads(text)
    except ValueError as error:
        message = f"the hook input is not JSON: {error}"
        raise HookError(message) from error
    name = get_field(event, "hook_event_name", str)
    if name not in PARSERS:
        message = f"the hook does not handle the event: {name}"
        raise HookError(message)
    return PARSERS[name](event)
