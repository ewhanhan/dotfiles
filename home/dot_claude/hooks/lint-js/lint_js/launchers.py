"""Find the program that a command starts, as in: timeout 5 node -e '1'.

SYNC(launchers): lint_python/launchers.py in ../lint-python does this for
Python. There, it also keeps what the launchers change.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from itertools import dropwhile
from pathlib import Path

# What can stand between a launcher and its command, such as: A=1
PREFIX = re.compile(r"\w+=.*|--", re.DOTALL)


def names(text: str) -> frozenset[str]:
    """Return the names in a text."""
    return frozenset(text.split())


def skip_options(words: list[str], valued: frozenset[str]) -> list[str]:
    """Return the words after the options.

    `valued` names the options that take the next word as their value.
    """
    rest = list(words)
    while rest and rest[0].startswith("-") and rest[0] != "-":
        if rest.pop(0) in valued:
            rest = rest[1:]
    return rest


@dataclass(frozen=True)
class Launcher:
    """A command that runs another command."""

    # The options that take the next word as their value.
    valued: frozenset[str] = frozenset()
    # The subcommands that run a command. Others, as in pnpm add, do not.
    subcommands: frozenset[str] = frozenset()
    # How many words come before the command, such as the duration of timeout.
    operands: int = 0
    # Whether other words can come first, as in: mise exec node@24 -- node -e 1
    has_separator: bool = False

    def read(self, words: list[str]) -> list[str]:
        """Return the command that this launcher starts."""
        rest = skip_options(words[1:], self.valued)
        if self.subcommands:
            if not self.subcommands.intersection(rest[:1]):
                return []
            rest = skip_options(rest[1:], self.valued)
        if self.has_separator and "--" in rest:
            rest = rest[rest.index("--") :]
        return list(dropwhile(PREFIX.fullmatch, rest[self.operands :]))


# In other commands, `node` is only a word, as in: grep node -e file
LAUNCHERS = {
    "caffeinate": Launcher(names("-t -w")),
    "command": Launcher(),
    "env": Launcher(names("-C --chdir -u --unset -P")),
    "exec": Launcher(names("-a")),
    "mise": Launcher(
        names("-C --cd -E --env -j --jobs"),
        subcommands=names("exec x"),
        has_separator=True,
    ),
    "nice": Launcher(names("-n --adjustment")),
    "nohup": Launcher(),
    "pnpm": Launcher(names("-C --dir -F --filter"), subcommands=names("exec")),
    "stdbuf": Launcher(names("-i -o -e --input --output --error")),
    "sudo": Launcher(
        names(
            "-C -D -g -h -p -R -r -T -t -U -u --chdir --chroot --close-from"
            " --command-timeout --group --host --other-user --prompt --role"
            " --type --user"
        ),
    ),
    "time": Launcher(names("-f --format -o --output")),
    "timeout": Launcher(names("-k --kill-after -s --signal"), operands=1),
    "xargs": Launcher(
        names("-E -I -J -L -P -R -S -a -d -n -s --arg-file --delimiter")
    ),
}


def find_program(words: list[str]) -> list[str]:
    """Return the program that a command starts in the end, with its words."""
    while words and (launcher := LAUNCHERS.get(Path(words[0]).name)):
        words = launcher.read(words)
    return words
