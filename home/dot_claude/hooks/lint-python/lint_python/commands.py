"""Find the Python code in a shell command, and the files that it names."""

from __future__ import annotations

import getopt
import json
import re
from collections import Counter
from dataclasses import dataclass
from itertools import chain
from pathlib import Path
from types import MappingProxyType
from typing import TYPE_CHECKING, Any, Literal

from .launchers import Launch, read_launch
from .processes import TOOLS, run

if TYPE_CHECKING:
    from collections.abc import Mapping

# A part of shfmt's syntax tree.
type Node = dict[str, Any]

# -c and -m end the options of Python, so here they take no value.
PYTHON_OPTIONS = "?bBcdEhiImOPqRsSuvVxW:X:"

# What a backslash escapes in each kind of shell text.
UNQUOTED_ESCAPE = re.compile(r"\\(.)", re.DOTALL)
QUOTED_ESCAPE = re.compile(r'\\([$`"\\\n])')
HEREDOC_ESCAPE = re.compile(r"\\([$`\\\n])")
NO_ESCAPE = re.compile(r"(?!)")

# shfmt leaves out empty fields. So with any other field, the shell changes the
# value of the variable, as in: ${D:-a}
# https://github.com/mvdan/sh/blob/v3.15.0/syntax/nodes.go#L744
VARIABLE_FIELDS = {"Type", "Pos", "End", "Dollar", "Rbrace", "Short", "Param"}

# With other fields, this is not a plain D=a, but for example: D+=a
ASSIGN_FIELDS = {"Pos", "End", "Name", "Value"}

# What `cd` and variables change in these ends with them.
SUBSHELLS = {"Subshell", "CmdSubst", "ProcSubst"}

# These may never run, so a variable that they set is not known after them.
BRANCHES = {
    "CaseClause",
    "ForClause",
    "FuncDecl",
    "IfClause",
    "WhileClause",
}

NO_VARIABLES: Mapping[str, str] = MappingProxyType({})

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
    # None if only running the command would tell.
    folder: Path | None
    # The interpreter, if the command gives its path.
    python: Path | None
    # The Python version, if the command names one.
    version: str | None
    # Whether the command adds packages that the project does not have.
    has_extra_packages: bool


# === WORDS ===
# SYNC(shell-words): lint_js/shell.py in ../lint-js has these too, but without
# variables.


def unescape(text: str, escape: re.Pattern[str]) -> str:
    """Return shell text without its backslashes and continued lines."""
    return escape.sub(lambda found: found[1].replace("\n", ""), text)


def decode_ansi_c(text: str) -> str:
    """Return the text of $'' without its escapes."""
    encoded = text.encode("latin-1", "backslashreplace")
    return encoded.decode("unicode_escape", "replace")


def read_part(
    part: Node, escape: re.Pattern[str], variables: Mapping[str, str]
) -> str | None:
    """Return the text of one part of a word.

    Return None if the shell sets it, unless it is one of the variables.
    """
    # shfmt leaves out empty values.
    value = str(part.get("Value", ""))
    match part["Type"]:
        case "Lit":
            return unescape(value, escape)
        case "SglQuoted":
            return decode_ansi_c(value) if part.get("Dollar") else value
        case "DblQuoted":
            return read_word(part, QUOTED_ESCAPE, variables)
        case "ParamExp" if part.keys() <= VARIABLE_FIELDS:
            return variables.get(part["Param"]["Value"])
        case _:
            return None


def read_word(
    word: Node,
    escape: re.Pattern[str] = UNQUOTED_ESCAPE,
    variables: Mapping[str, str] = NO_VARIABLES,
) -> str | None:
    """Return the text of a word.

    Return None if the shell sets a part of it, other than the variables.
    """
    texts: list[str] = []
    for part in word.get("Parts", []):
        text = read_part(part, escape, variables)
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


def all_nodes(node: Node) -> list[Node]:
    """Return a node and everything in it."""
    inside = map(all_nodes, child_nodes(node))
    return [node, *chain.from_iterable(inside)]


def count_names(tree: Node) -> Counter[str | None]:
    """Return how often a command may set each name.

    Any word can be the name of a variable, as in: read D
    """
    nodes = all_nodes(tree)
    # `export D` has a name, but does not change the value.
    names = [
        node["Name"].get("Value")
        for node in nodes
        if "Name" in node and "Naked" not in node
    ]
    words = [read_word(node) for node in nodes if "Parts" in node]
    return Counter(names + words)


def find_assigns(node: Node) -> list[Node]:
    """Return what a command sets for later ones, unlike in: D=a ls."""
    match node:
        case {"Type": "CallExpr", "Assigns": assigns} if "Args" not in node:
            return assigns
        case {"Type": "DeclClause", "Variant": {"Value": "export"}}:
            return node.get("Args", [])
        case _:
            return []


class CommandReader:
    """Reads a shell command from start to end, and follows where it runs."""

    def __init__(self, command: Command) -> None:
        """Read a command.

        One that shfmt cannot parse has no code or names.
        """
        # None if only running the command would tell.
        self.folder: Path | None = command.folder.resolve()
        # The variables that the command sets once, to a text that is known.
        self.variables = NO_VARIABLES
        self.name_counts: Counter[str | None] = Counter()
        self.snippets: list[Snippet] = []
        # Every word, because any of them can be the path of a file.
        self.names: set[Path] = set()
        result = run(
            *(TOOLS / "shfmt", "--to-json", "--language-dialect=bash"),
            text=command.text,
        )
        if result.returncode == 0:
            tree = json.loads(result.stdout)
            self.name_counts = count_names(tree)
            self.read_node(tree)

    def read_name(self, word: Node) -> str:
        """Return the text of a word. It is empty if it is not known."""
        return read_word(word, variables=self.variables) or ""

    def resolve(self, name: str) -> Path | None:
        """Return the path that a name stands for, or None if not known."""
        if name.startswith("~/"):
            return Path.home() / name.removeprefix("~/")
        path = Path(name)
        if path.is_absolute():
            return path
        # An empty path would stand for the folder itself.
        return self.folder / path if self.folder and name else None

    def find_folder(self, name: str) -> Path | None:
        """Return the folder that a command changes to, without links.

        Stay in the current one if the command has yet to create it.
        """
        path = self.resolve(name)
        if path is None:
            return None
        folder = path.resolve()
        return folder if folder.is_dir() else self.folder

    def read_node(self, node: Node) -> None:
        """Read a part of the command, and undo what ends with it."""
        folder, variables = self.folder, self.variables
        self.read_parts(node)
        kind = node.get("Type")
        if kind in SUBSHELLS:
            self.folder = folder
        if kind in SUBSHELLS | BRANCHES:
            self.variables = variables

    def read_parts(self, node: Node) -> None:
        """Read a part of the command and everything in it."""
        if "Parts" in node and (path := self.resolve(self.read_name(node))):
            self.names.add(path)
        if args := (node.get("Cmd") or {}).get("Args"):
            self.read_command(args, node.get("Redirs", []))
        for assign in find_assigns(node):
            self.set_variable(assign)
        for child in child_nodes(node):
            self.read_node(child)

    def set_variable(self, assign: Node) -> None:
        """Keep a variable, if it can have only this value."""
        if assign.keys() != ASSIGN_FIELDS:
            return
        name = assign["Name"]["Value"]
        value = read_word(assign["Value"], variables=self.variables)
        if value is not None and self.name_counts[name] == 1:
            self.variables = {**self.variables, name: value}

    def read_command(self, args: list[Node], redirects: list[Node]) -> None:
        """Follow a change of folder, or read what the command gives Python."""
        # A word that is not known is empty here, so it matches nothing.
        words = [self.read_name(arg) for arg in args]
        match words:
            case ["cd"] | ["cd", "-"] | ["pushd" | "popd", *_]:
                self.folder = None
            case ["cd", *_, name]:
                self.folder = self.find_folder(name)
            case _:
                pass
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
                python=next(filter(None, paths), None),
                version=next((found[0] for found in versions if found), None),
                has_extra_packages=launch.has_extra_packages,
            )
        )
