"""Remember things about a session from one hook event to the next."""

from __future__ import annotations

import contextlib
import hashlib
import json
import tempfile
from dataclasses import dataclass
from pathlib import Path

# Changed files, with their text before the change. A new file has none.
type Texts = dict[Path, str | None]


@dataclass(frozen=True)
class Notes:
    """The notes of one session.

    Parallel tool calls run their hooks at the same time, so each call writes
    its own file.
    """

    folder: Path

    def open_folder(self, name: str) -> Path:
        """Return a private folder for one kind of note."""
        path = self.folder / name
        path.mkdir(mode=0o700, parents=True, exist_ok=True)
        return path

    def add_start(self, call: str) -> None:
        """Note that a command is about to run."""
        (self.open_folder("started") / call).touch()

    def is_newer(self, path: Path, call: str) -> bool:
        """Return whether a file changed after a command started."""
        try:
            started = (self.folder / "started" / call).stat().st_mtime_ns
            return path.stat().st_mtime_ns >= started
        except (OSError, ValueError):
            # Not every word of a command is the path of a file.
            return False

    def add_changes(self, call: str, texts: Texts) -> None:
        """Note the files that a tool call changed."""
        for path, text in texts.items():
            self.add_before(path, text)
        paths = [str(path) for path in texts]
        note = self.open_folder("changed") / call
        note.write_text(json.dumps(paths), encoding="utf-8")

    def add_before(self, path: Path, text: str | None) -> None:
        """Keep the text of a file from before Claude's first change."""
        name = hashlib.sha256(str(path).encode()).hexdigest()
        note = self.open_folder("before") / name
        with tempfile.NamedTemporaryFile(
            "w", dir=self.folder, encoding="utf-8"
        ) as file:
            json.dump({"path": str(path), "text": text}, file)
            file.flush()
            # Another hook can read the notes now, so add only a complete one.
            with contextlib.suppress(FileExistsError):
                note.hardlink_to(file.name)

    def forget_newer(self, call: str) -> None:
        """Drop the texts of files that changed after a command started."""
        for note in self.open_folder("before").iterdir():
            path = Path(json.loads(note.read_text(encoding="utf-8"))["path"])
            if self.is_newer(path, call):
                note.unlink(missing_ok=True)

    def read_changed(self, calls: list[str]) -> set[Path]:
        """Return the files that these tool calls changed."""
        notes = [self.folder / "changed" / call for call in calls]
        return {
            Path(path)
            for note in notes
            if note.is_file()
            for path in json.loads(note.read_text(encoding="utf-8"))
        }

    def read_before(self) -> Texts:
        """Return each changed file, with its text before the first change."""
        notes = [
            json.loads(path.read_text(encoding="utf-8"))
            for path in self.open_folder("before").iterdir()
        ]
        return {Path(note["path"]): note["text"] for note in notes}
