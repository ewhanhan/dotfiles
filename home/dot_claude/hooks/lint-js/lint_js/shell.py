"""Read the words of a shell command from the syntax tree of shfmt.

SYNC(shell-words): lint_python/commands.py in ../lint-python has these functions
too. There, they also know the values of variables.
"""

from __future__ import annotations

import json
import re
from itertools import chain
from typing import Any

from .processes import run

# A part of shfmt's syntax tree.
type Node = dict[str, Any]

# What a backslash escapes in each kind of shell text.
UNQUOTED_ESCAPE = re.compile(r"\\(.)", re.DOTALL)
QUOTED_ESCAPE = re.compile(r'\\([$`"\\\n])')
HEREDOC_ESCAPE = re.compile(r"\\([$`\\\n])")
NO_ESCAPE = re.compile(r"(?!)")


def unescape(text: str, escape: re.Pattern[str]) -> str:
    """Return shell text without its backslashes and continued lines."""
    return escape.sub(lambda found: found[1].replace("\n", ""), text)


def decode_ansi_c(text: str) -> str:
    """Return the text of $'' without its escapes."""
    encoded = text.encode("latin-1", "backslashreplace")
    return encoded.decode("unicode_escape", "replace")


def read_part(part: Node, escape: re.Pattern[str]) -> str | None:
    """Return the text of one part of a word, or None if the shell sets it."""
    # shfmt leaves out empty values.
    value = str(part.get("Value", ""))
    match part["Type"]:
        case "Lit":
            return unescape(value, escape)
        case "SglQuoted":
            return decode_ansi_c(value) if part.get("Dollar") else value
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


def parse(command: str) -> list[Node]:
    """Return all parts of a command. One that shfmt cannot parse has none."""
    result = run("shfmt", "--to-json", "--language-dialect=bash", text=command)
    return all_nodes(json.loads(result.stdout)) if not result.returncode else []
