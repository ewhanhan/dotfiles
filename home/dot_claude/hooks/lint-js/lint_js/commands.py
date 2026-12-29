"""Find the JavaScript in a shell command."""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING

from .launchers import find_program, names
from .shell import parse, read_heredoc, read_word

if TYPE_CHECKING:
    from .shell import Node

# Most commands have no JavaScript, so do not parse them. When code goes to a
# file, its name and the start of the heredoc are in the same line.
MAY_HAVE_CODE = re.compile(r"\bnode\b|\.[cm]?js\b.*<<|<<.*\.[cm]?js\b")

CODE_OPTIONS = names("-e -p -pe --eval --print")

# Other options of node that take the next argument as their value.
VALUED_OPTIONS = names(
    "-C -r --conditions --env-file --import --input-type --require"
)

JS_SUFFIX = re.compile(r"\.[cm]?js$")


@dataclass(frozen=True)
class Snippet:
    """JavaScript inside a shell command."""

    code: str
    # The file name that oxlint gets. inline.jsonc has settings for some names.
    name: str
    # Where the code starts in the command. The column counts bytes from 0.
    line: int
    column: int


def make_snippets(
    code: str | None, name: str, line: int, column: int
) -> list[Snippet]:
    """Return the code, unless it is empty or the shell sets a part of it."""
    if code is None or not code.strip():
        return []
    return [Snippet(code, name, line, column)]


def read_argument(arg: Node, name: str) -> list[Snippet]:
    """Return the code in a word."""
    first = arg["Parts"][0]
    # The code starts after the opening quote, which can be $'
    quote = first["Type"] in {"SglQuoted", "DblQuoted"}
    column = first["Pos"]["Col"] - 1 + quote + bool(first.get("Dollar"))
    return make_snippets(read_word(arg), name, first["Pos"]["Line"], column)


def read_input(redirects: list[Node], name: str) -> list[Snippet]:
    """Return the code in a heredoc or a here-string."""
    for redirect in redirects:
        if "Hdoc" in redirect:
            line = redirect["Hdoc"]["Pos"]["Line"]
            return make_snippets(read_heredoc(redirect), name, line, 0)
        if redirect["Op"] == "<<<":
            return read_argument(redirect["Word"], name)
    return []


# === CODE FOR NODE ===


def find_code(args: list[str]) -> tuple[str, int | None] | None:
    """Return the file name for the code that node gets, and its argument.

    Return no argument for the standard input, and None if node runs a file.

    The names end in .ts, because node also runs TypeScript here.
    https://nodejs.org/api/typescript.html
    """
    rest = list(args)
    while rest and rest[0].startswith("-") and rest[0] != "-":
        option = rest.pop(0)
        # Not in: node -p -e 1
        if option in CODE_OPTIONS and rest and not rest[0].startswith("-"):
            return "eval.ts", len(args) - len(rest)
        if option in VALUED_OPTIONS:
            rest = rest[1:]
    return ("stdin.ts", None) if rest[:1] in ([], ["-"]) else None


def read_node_code(args: list[Node], redirects: list[Node]) -> list[Snippet]:
    """Return the code that a command gives to node."""
    # A word that the shell sets is empty here, so it matches nothing.
    program = find_program([read_word(arg) or "" for arg in args])
    if not program or Path(program[0]).name != "node":
        return []
    found = find_code(program[1:])
    if found is None:
        return []
    name, index = found
    if index is None:
        return read_input(redirects, name)
    return read_argument(args[-len(program) :][index + 1], name)


# === CODE FOR A FILE ===


def read_end(word: Node) -> str:
    """Return the end of a word. The shell may set the start: "$D/a.js"."""
    last = word["Parts"][-1]
    if last["Type"] == "DblQuoted" and "Parts" in last:
        return read_end(last)
    return read_word({"Parts": [last]}) or ""


def read_file_code(args: list[Node], redirects: list[Node]) -> list[Snippet]:
    """Return the code that a command writes, as in: cat >a.js <<'EOF'.

    Skip `>>`, because a part of a file uses names from the rest of it.
    """
    if [read_word(arg) for arg in args] != ["cat"]:
        return []
    for redirect in redirects:
        suffix = JS_SUFFIX.search(read_end(redirect["Word"]))
        if redirect["Op"] in {">", ">|"} and suffix:
            return read_input(redirects, f"file{suffix[0]}")
    return []


def find_snippets(command: str) -> list[Snippet]:
    """Return the JavaScript in a command."""
    if not MAY_HAVE_CODE.search(command):
        return []
    snippets: list[Snippet] = []
    for node in parse(command):
        if args := (node.get("Cmd") or {}).get("Args"):
            redirects = node.get("Redirs", [])
            snippets += read_node_code(args, redirects)
            snippets += read_file_code(args, redirects)
    return snippets
