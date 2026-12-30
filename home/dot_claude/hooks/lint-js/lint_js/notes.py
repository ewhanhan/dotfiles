"""Remember the text of changed files from one hook event to the next."""

from __future__ import annotations

import hashlib
import json
from contextlib import suppress
from dataclasses import dataclass
from pathlib import Path
from typing import TypedDict, cast

# Changed files, with their text before the change. A new file has none.
type Texts = dict[Path, str | None]


class Note(TypedDict):
    """A changed file."""

    path: str
    before: str | None


@dataclass(frozen=True)
class Notes:
    """The notes of one session. Each is only for the next check of its file.

    Parallel tool calls run their hooks at the same time, so each call writes
    its own file.
    """

    folder: Path

    def write(self, name: str, path: Path, before: str | None) -> None:
        """Write a note."""
        self.folder.mkdir(mode=0o700, parents=True, exist_ok=True)
        note: Note = {"path": str(path), "before": before}
        text = json.dumps(note)
        (self.folder / name).write_text(text, encoding="utf-8")

    def take(self, name: str) -> Texts:
        """Return the file in a note, if there is one, and delete the note."""
        # Subagents share the session, so another hook can take it first.
        with suppress(FileNotFoundError):
            file = self.folder / name
            note = cast("Note", json.loads(file.read_text(encoding="utf-8")))
            file.unlink()
            return {Path(note["path"]): note["before"]}
        return {}

    def add_change(self, call: str, path: Path, before: str | None) -> None:
        """Note the file that a tool call changed."""
        self.write(call, path, before)

    def keep(self, path: Path, before: str | None) -> None:
        """Note the text to compare a file with after its next change."""
        self.write(name_kept(path), path, before)

    def take_changes(self, calls: list[str]) -> Texts:
        """Return the files that these tool calls changed."""
        texts: Texts = {}
        for call in calls:
            # Only the first change of a file has the text from before all.
            texts = self.take(call) | texts
        for path in list(texts):
            texts |= self.take(name_kept(path))
        return texts


def name_kept(path: Path) -> str:
    """Return the name of the note that keeps the text of a file."""
    return f"kept-{hashlib.sha256(str(path).encode()).hexdigest()}"
