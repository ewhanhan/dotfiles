"""Find the Python code in a shell command, and the files that it names."""

from __future__ import annotations

import getopt
import json
import re
from dataclasses import dataclass
from itertools import chain
from pathlib import Path
from typing import Any, Literal

from .launchers import Launch, read_launch
from .processes import TOOLS, run

# A part of shfmt's syntax tree.
type Node = dict[str, Any]

# -c and -m end the options of Python, so here they take no value.
PYTHON_OPTIONS = "?bBcdEhiImOPqRsSuvVxW:X:"

# What a backslash escapes in each kind of shell text.
UNQUOTED_ESCAPE = re.compile(r"\\(.)", re.DOTALL)
QUOTED_ESCAPE = re.compile(r'\\([$`"\\\n])')
HEREDOC_ESCAPE = re.compile(r"\\([$`\\\n])")
NO_ESCAPE = re.compile(r"(?!)")

# In the name of an interpreter, or in the value of an option of uv.
VERSION = re.compile(r"3\.\d+")


@dataclass(frozen=True)
class Command:
    """A shell command, with the folder that it starts in."""

    text: str
    folder: Path


@dataclass(frozen=True)
class Snippet:
    """Python code inside a shell command."""

    code: str
    # Where the code starts in the command. The column counts from 0.
    line: int
    column: int
    folder: Path
    # The interpreter, if the command gives its path.
    python: Path | None
    # The Python version, if the command names one.
    version: str | None
    # Whether the command adds packages that the project does not have.
    has_extra_packages: bool


# === WORDS ===


def unescape(text: str, escape: re.Pattern[str]) -> str:
    """Return shell text without its backslashes and continued lines."""
    return escape.sub(lambda found: found[1].replace("\n", ""), text)


def read_part(part: Node, escape: re.Pattern[str]) -> str | None:
    """Return the text of one part of a word, or None if the shell sets it."""
    # shfmt leaves out empty values.
    value = str(part.get("Value", ""))
    match part["Type"]:
        case "Lit":
            return unescape(value, escape)
        case "SglQuoted" if part.get("Dollar"):
            encoded = value.encode("latin-1", "backslashreplace")
            return encoded.decode("unicode_escape", "replace")
        case "SglQuoted":
            return value
        case "DblQuoted":
            return read_word(part, QUOTED_ESCAPE)
        case _:
            return None


def read_word(
    word: Node, escape: re.Pattern[str] = UNQUOTED_ESCAPE
) -> str | None:
    """Return the text of a word, or None if the shell sets a part of it."""
    texts: list[str] = []
    for part in word.get("Parts", []):
        text = read_part(part, escape)
        if text is None:
            return None
        texts.append(text)
    return "".join(texts)


def read_heredoc(redirect: Node) -> str | None:
    """Return the text of a heredoc, or None if the shell sets a part of it."""
    # A quoted delimiter turns off escapes and variables.
    is_quoted = any(
        part["Type"] != "Lit" or "\\" in part["Value"]
        for part in redirect["Word"]["Parts"]
    )
    escape = NO_ESCAPE if is_quoted else HEREDOC_ESCAPE
    text = read_word(redirect["Hdoc"], escape)
    if text is not None and redirect["Op"] == "<<-":
        return re.sub(r"^\t+", "", text, flags=re.MULTILINE)
    return text


# === COMMANDS THAT RUN PYTHON ===


def find_code(args: list[str]) -> int | Literal["stdin"] | None:
    """Return which argument of Python is code.

    Return None when Python runs a file or a module.
    """
    try:
        options, rest = getopt.getopt(args, PYTHON_OPTIONS)
    except getopt.GetoptError:
        return None
    names = {name for name, _ in options}
    if "-m" in names:
        return None
    if "-c" in names:
        return len(args) - len(rest)
    return "stdin" if rest[:1] in ([], ["-"]) else None


def child_nodes(node: Node) -> list[Node]:
    """Return the nodes directly inside a node, in the order of the command."""
    values = [
        value if isinstance(value, list) else [value] for value in node.values()
    ]
    return [
        child
        for child in chain.from_iterable(values)
        if isinstance(child, dict)
    ]


class CommandReader:
    """Reads a shell command from start to end, and follows `cd`."""

    def __init__(self, command: Command) -> None:
        """Read a command.

        One that shfmt cannot parse has no code or names.
        """
        self.folder = command.folder.resolve()
        self.snippets: list[Snippet] = []
        # Every word, because any of them can be the path of a file.
        self.names: set[Path] = set()
        result = run(
            *(TOOLS / "shfmt", "--to-json", "--language-dialect=bash"),
            text=command.text,
        )
        if result.returncode == 0:
            self.read_node(json.loads(result.stdout))

    def resolve(self, name: str) -> Path:
        """Return the path that a name in the command stands for."""
        if name.startswith("~/"):
            return Path.home() / name.removeprefix("~/")
        return self.folder / name

    def find_folder(self, name: str) -> Path:
        """Return the folder that a command changes to, without links.

        Stay in the current one if the command has yet to create it.
        """
        folder = self.resolve(name).resolve()
        return folder if folder.is_dir() else self.folder

    def read_node(self, node: Node) -> None:
        """Read a part of the command and everything in it."""
        folder = self.folder
        if "Parts" in node:
            self.names.add(self.resolve(read_word(node) or ""))
        if args := (node.get("Cmd") or {}).get("Args"):
            self.read_command(args, node.get("Redirs", []))
        for child in child_nodes(node):
            self.read_node(child)
        # `cd` in a subshell ends with it.
        if node.get("Type") in {"Subshell", "CmdSubst", "ProcSubst"}:
            self.folder = folder

    def read_command(self, args: list[Node], redirects: list[Node]) -> None:
        """Follow `cd`, or read what the command gives to Python."""
        # A word that the shell sets is empty here, so it matches nothing.
        words = [read_word(arg) or "" for arg in args]
        if words[0] == "cd":
            self.folder = self.find_folder(words[-1])
        launch = read_launch(words)
        if launch is not None:
            self.read_program(args[-len(launch.program) :], redirects, launch)

    def read_program(
        self, args: list[Node], redirects: list[Node], launch: Launch
    ) -> None:
        """Keep the code that Python gets as an argument or as its input."""
        code = find_code(launch.program[1:])
        if code == "stdin":
            self.read_stdin(redirects, launch)
        elif code is not None:
            # The code can be missing, and then Python fails.
            for arg in args[code + 1 :][:1]:
                self.read_argument(arg, launch)

    def read_stdin(self, redirects: list[Node], launch: Launch) -> None:
        """Keep the code in a heredoc or a here-string."""
        for redirect in redirects:
            if "Hdoc" in redirect:
                line = redirect["Hdoc"]["Pos"]["Line"]
                self.add_snippet(read_heredoc(redirect), line, 0, launch)
            elif redirect.get("Op") == "<<<":
                self.read_argument(redirect["Word"], launch)

    def read_argument(self, arg: Node, launch: Launch) -> None:
        """Keep the code in a word."""
        first = arg["Parts"][0]
        # The code starts after the opening quote, which can be $'
        quote = first["Type"] in {"SglQuoted", "DblQuoted"}
        column = first["Pos"]["Col"] - 1 + quote + bool(first.get("Dollar"))
        line = first["Pos"]["Line"]
        self.add_snippet(read_word(arg), line, column, launch)

    def add_snippet(
        self, code: str | None, line: int, column: int, launch: Launch
    ) -> None:
        """Keep code, unless it is empty or the shell sets a part of it."""
        if code is None or not code.strip():
            return
        names = (launch.program[0], launch.python)
        paths = [self.resolve(name) for name in names if "/" in name]
        versions = [VERSION.search(Path(name).name) for name in names]
        self.snippets.append(
            Snippet(
                # Without the line break, ruff reports that it is missing.
                code=code.rstrip("\n") + "\n",
                line=line,
                column=column,
                folder=self.find_folder(launch.folder),
                python=next(iter(paths), None),
                version=next((found[0] for found in versions if found), None),
                has_extra_packages=launch.has_extra_packages,
            )
        )
