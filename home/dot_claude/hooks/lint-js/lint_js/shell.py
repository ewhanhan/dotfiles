"""Read the words of a shell command from the syntax tree of shfmt.

SYNC(shell-words): lint_python/commands.py in ../lint-python has these functions
too. There, they also know the values of variables.
"""

from __future__ import annotations

import json
import re
from itertools import accumulate, chain
from typing import Any

from .processes import run

# A part of shfmt's syntax tree.
type Node = dict[str, Any]

# Each character of a text, with its offset in the command, in bytes. The shell
# removes characters, so the text alone does not tell where they come from.
type Characters = list[tuple[str, int]]

# What a backslash escapes in each kind of shell text. shfmt has already joined
# continued lines.
UNQUOTED_ESCAPE = re.compile(r"\\.", re.DOTALL)
QUOTED_ESCAPE = re.compile(r'\\[$`"\\]')
HEREDOC_ESCAPE = re.compile(r"\\[$`\\]")
NO_ESCAPE = re.compile(r"(?!)")


def locate(text: str, start: int) -> Characters:
    """Return text that is at this offset of the command."""
    sizes = (len(character.encode()) for character in text)
    return list(zip(text, accumulate(sizes, initial=start), strict=False))


def join(characters: Characters) -> str:
    """Return the text alone."""
    return "".join(character for character, _ in characters)


def remove(characters: Characters, removed: set[int]) -> Characters:
    """Return the text without the characters at these indexes."""
    return [
        character
        for index, character in enumerate(characters)
        if index not in removed
    ]


def find_offset(characters: Characters, index: int) -> int:
    """Return where a character is in the command, or where the text ends."""
    if index < len(characters):
        return characters[index][1]
    last, offset = characters[-1]
    return offset + len(last.encode())


def replace_surrogates(text: str) -> str:
    """Return valid text. JSON and $'' can hold half of an emoji.

    When Node starts a program, it replaces such a character in the same way.
    """
    return re.sub(r"[\ud800-\udfff]", "\N{REPLACEMENT CHARACTER}", text)


def decode_ansi_c(text: str) -> str:
    """Return the text of $'' without its escapes."""
    encoded = text.encode("latin-1", "backslashreplace")
    return replace_surrogates(encoded.decode("unicode_escape", "replace"))


def read_quotes(part: Node) -> Characters:
    """Return the text in '' or $''."""
    value, start = str(part.get("Value", "")), part["Pos"]["Offset"]
    if part.get("Dollar"):
        # An escape changes the length, so give all of the text the same place.
        return [(character, start) for character in decode_ansi_c(value)]
    return locate(value, start + 1)


def read_part(part: Node, escape: re.Pattern[str]) -> Characters | None:
    """Return the text of one part of a word, or None if the shell sets it."""
    # shfmt leaves out empty values.
    value = str(part.get("Value", ""))
    start = part["Pos"]["Offset"]
    match part["Type"]:
        case "Lit":
            escapes = {found.start() for found in escape.finditer(value)}
            return remove(locate(value, start), escapes)
        case "SglQuoted":
            return read_quotes(part)
        case "DblQuoted":
            return read_characters(part, QUOTED_ESCAPE)
        case _:
            return None


def read_characters(
    word: Node, escape: re.Pattern[str] = UNQUOTED_ESCAPE
) -> Characters | None:
    """Return the text of a word, or None if the shell sets a part of it."""
    characters: Characters = []
    for part in word.get("Parts", []):
        found = read_part(part, escape)
        if found is None:
            return None
        characters += found
    return characters


def read_word(word: Node) -> str | None:
    """Return only the text of a word."""
    characters = read_characters(word)
    return None if characters is None else join(characters)


def read_heredoc(redirect: Node) -> Characters | None:
    """Return the text of a heredoc, or None if the shell sets a part of it."""
    # A quoted delimiter turns off escapes and variables.
    is_quoted = any(
        part["Type"] != "Lit" or "\\" in part["Value"]
        for part in redirect["Word"]["Parts"]
    )
    escape = NO_ESCAPE if is_quoted else HEREDOC_ESCAPE
    characters = read_characters(redirect["Hdoc"], escape)
    if characters is None or redirect["Op"] != "<<-":
        return characters
    tabs = re.finditer(r"^\t+", join(characters), re.MULTILINE)
    return remove(characters, {i for tab in tabs for i in range(*tab.span())})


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
