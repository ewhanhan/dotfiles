"""Read the hook input. Only this module knows its format.

https://code.claude.com/docs/en/hooks#hook-input-and-output
"""

from __future__ import annotations

import json

from .processes import HookError
from .shell import replace_surrogates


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


def read_command(text: bytes) -> str:
    """Return the command that Claude is about to run.

    Raises:
        HookError: The input is not JSON, or it is for another event.
    """
    try:
        event = json.loads(text)
    except ValueError as error:
        message = f"the hook input is not JSON: {error}"
        raise HookError(message) from error
    name = get_field(event, "hook_event_name", str)
    if name != "PreToolUse":
        message = f"the hook does not handle the event: {name}"
        raise HookError(message)
    command = get_field(get_field(event, "tool_input", dict), "command", str)
    return replace_surrogates(command)
