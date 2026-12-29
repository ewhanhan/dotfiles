"""Find out how a command starts Python, as in: uv run python -c 'print()'.

SYNC(launchers): lint_js/launchers.py in ../lint-js does this for node.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, replace
from itertools import dropwhile
from pathlib import Path

PYTHON = re.compile(r"python[0-9.]*t?")

# What can stand between a launcher and its command, such as: A=1
PREFIX = re.compile(r"\w+=.*|--", re.DOTALL)

type Options = dict[str, str]


@dataclass(frozen=True)
class Launch:
    """A program that a command starts, and what its launchers change."""

    # The program and its arguments.
    program: list[str]
    # The folder that the launcher changes to. It is empty if it is not known.
    folder: str = "."
    # The Python version or interpreter that the launcher picks.
    python: str = ""
    # Whether the launcher adds packages that the project does not have.
    has_extra_packages: bool = False


def split_options(
    words: list[str], valued: set[str]
) -> tuple[Options, list[str]]:
    """Return the options that the words start with, and the other words.

    `valued` names the options that take the next word as their value.
    """
    options: Options = {}
    rest = list(words)
    while rest and rest[0].startswith("-") and rest[0] != "-":
        name, equals, value = rest.pop(0).partition("=")
        if not equals and name in valued and rest:
            value = rest.pop(0)
        options[name] = value
    return options, rest


def pick_option(options: Options, names: set[str], default: str) -> str:
    """Return the value of the first of these options, or else the default."""
    return next((options[name] for name in options if name in names), default)


@dataclass(frozen=True)
class Launcher:
    """A command that runs another command.

    A missing option only matters if its value looks like Python.
    """

    # The subcommands that run a command. Others, as in uv pip, do not.
    subcommands: frozenset[str] = frozenset()
    # How many words come before the command, such as the duration of timeout.
    operands: int = 0
    # Whether other words can come first, as in: mise exec python -- python -c x
    has_separator: bool = False
    # The options with a value, by what they change.
    folder: frozenset[str] = frozenset()
    python: frozenset[str] = frozenset()
    packages: frozenset[str] = frozenset()
    other: frozenset[str] = frozenset()

    def read(self, launch: Launch) -> Launch:
        """Return what this launcher starts."""
        valued = {*self.folder, *self.python, *self.packages, *self.other}
        options, rest = split_options(launch.program[1:], valued)
        if self.subcommands:
            if not self.subcommands.intersection(rest[:1]):
                return replace(launch, program=[])
            more, rest = split_options(rest[1:], valued)
            options |= more
        if self.has_separator and "--" in rest:
            rest = rest[rest.index("--") :]
        return Launch(
            program=list(dropwhile(PREFIX.fullmatch, rest[self.operands :])),
            folder=pick_option(options, {*self.folder}, launch.folder),
            python=pick_option(options, {*self.python}, launch.python),
            has_extra_packages=launch.has_extra_packages
            or not self.packages.isdisjoint(options),
        )


def names(text: str) -> frozenset[str]:
    """Return the names in a text."""
    return frozenset(text.split())


RUN = names("run")

# In other commands, `python` is only a word, as in: grep python -c file
LAUNCHERS = {
    "caffeinate": Launcher(other=names("-t -w")),
    "command": Launcher(),
    "env": Launcher(folder=names("-C --chdir"), other=names("-u --unset -P")),
    "exec": Launcher(other=names("-a")),
    "hatch": Launcher(
        RUN,
        folder=names("-p --project"),
        other=names("-e --env --data-dir --cache-dir --config"),
    ),
    "mise": Launcher(
        names("exec x"),
        has_separator=True,
        folder=names("-C --cd"),
        other=names("-E --env -j --jobs"),
    ),
    "nice": Launcher(other=names("-n --adjustment")),
    "nohup": Launcher(),
    "pdm": Launcher(RUN, folder=names("-p --project")),
    "pipenv": Launcher(RUN, python=names("--python")),
    "poetry": Launcher(RUN, folder=names("-C --directory -P --project")),
    "rye": Launcher(RUN, other=names("--pyproject")),
    "stdbuf": Launcher(other=names("-i -o -e --input --output --error")),
    "sudo": Launcher(
        folder=names("-D --chdir"),
        other=names(
            "-C -g -h -p -R -r -T -t -U -u --close-from --group --host --prompt"
            " --chroot --role --command-timeout --type --other-user --user"
        ),
    ),
    "time": Launcher(other=names("-f --format -o --output")),
    "timeout": Launcher(operands=1, other=names("-k --kill-after -s --signal")),
    "uv": Launcher(
        RUN,
        folder=names("--directory --project"),
        python=names("-p --python"),
        packages=names("-w --with --with-editable --with-requirements"),
        other=names("""
            --allow-insecure-host --cache-dir --color --config-file
            --config-setting --config-settings-package --default-index
            --env-file --exclude-newer --exclude-newer-package --extra
            --extra-index-url --find-links --fork-strategy --group --index
            --index-strategy --index-url --keyring-provider --link-mode
            --no-binary-package --no-build-isolation-package
            --no-build-package --no-editable-package --no-extra --no-group
            --no-sources-package --only-group --package --prerelease
            --prerelease-package --python-platform --refresh-package
            --reinstall-package --resolution --tls-ca-store --upgrade-group
            --upgrade-package -C -P -f -i
        """),
    ),
    "xargs": Launcher(
        other=names("-E -I -J -L -P -R -S -a -d -n -s --arg-file --delimiter")
    ),
}


def read_launch(words: list[str]) -> Launch | None:
    """Return how a command starts Python, or None if it does not."""
    launch = Launch(words)
    while launch.program:
        name = Path(launch.program[0]).name
        if PYTHON.fullmatch(name):
            return launch
        if name not in LAUNCHERS:
            return None
        launch = LAUNCHERS[name].read(launch)
        # uv runs its standard input as Python: uv run - <<'EOF'
        if name == "uv" and launch.program[:1] == ["-"]:
            return replace(launch, program=["python", *launch.program])
    return None
