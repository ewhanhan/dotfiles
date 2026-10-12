#!/usr/bin/env python3
# pyright: strict
r"""Stage or commit chosen lines of a file's unstaged changes.

Commands:
  show PATH            print PATH's unstaged diff with hunk numbers (for a
                       plan's "hunk") and working-file line numbers (--lines)
  stage PATH SEL...    stage the selected change lines of PATH on top of
                       whatever is staged already; -m MSG also commits them
                       (the index must hold no other staged changes);
                       --dry-run prints the change instead
  plan FILE            run a JSON commit plan (format below); --dry-run
                       prints every commit's exact diff; --abandon discards
                       the plan's progress record
  slice IN OUT SEL...  cut a patch file down to the selected change lines
                       ('-' = stdin/stdout), then check the result with
                       'git apply --check' against the index (the default),
                       the working tree, or not at all:
                       --check index|worktree|none

Selectors (SEL, repeatable; a change line is taken when any selector takes it):
  --add TEXT    added lines that start with TEXT, either at the very start of
                the line or right after its indentation
  --del TEXT    deleted lines that start with TEXT, the same way
  --regex RE    change lines matching RE (re.search over the line with its
                +/- sign, so '^\+' means any added line)
  --lines A-B   change lines at working-file lines A..B as numbered by 'show';
                a deleted line has the number of the line it sat above, so a
                range over a replaced line takes its - and + lines together
  --hunk N      every change line in hunk N (or N,M,...) as numbered by 'show';
                plan and slice only, since each stage renumbers the hunks left
                (give stage the range in the hunk's 'show' header as --lines)
  --all         every change line, plus mode changes and empty-file adds or
                deletes
  --follow N    after each line the selector before it matched, also take the
                next N change lines of the same sign (after --add/--del/--regex)
  --block       widen the selector before it to whole runs of adjacent change
                lines, e.g. both sides of a replaced line (after
                --add/--del/--regex)
A value that starts with '-' needs the '=' form: --del=-x, --regex=-x.
A selector that matches nothing is an error.

Deleted lines left unselected stay in the staged file and added lines left
unselected stay out of it, so taking only the + side of a replaced line
stages the new line below the old one. Adding lines after a last line that
has no newline gives that line one, so when the diff holds that fix as a -/+
pair, the selection takes the pair too and reports it as implied.

Plan file (JSON):
  {"commits": [{"message": "refactor: extract helper", "files": [
      {"path": "src/api.py", "select": [{"add": "def helper", "follow": 50}]}]}]}
A selector object has exactly one of "add", "del", "regex", "lines" ("A-B"),
"hunk" (N or [N, ...]) or "all" (true); "follow" and "block" go with add, del
and regex; "note" keys are allowed anywhere. Paths are relative to the current
directory. Every selector is resolved against the diff as it stands when the
plan starts, so 'show' numbers hold for every commit; a change line (implied
ones included) or a file's mode change taken by two commits is an error. The
index must hold no staged changes. A file's mode change goes with the first
commit that takes any of its lines.

Recovery: before committing anything, a plan run records what each commit
should contain, and the files it worked that out from (under .git/slice-path/).
If a hook fails, the index goes back to how it was and the commits so far
stay. Rerunning the same plan works out from history where it stopped and
carries on; rerunning it right after it finished does nothing. It is planned
afresh instead once other commits follow, or once its files change before any
of its commits land or after all of them have; files that change in between
are an error. --abandon discards the record, e.g. to re-plan what's left, and
unstages what a killed run left staged.

Exit codes: 0 done (or nothing left to do), 2 usage, 3 nothing selected,
4 invalid input or a file that can't be sliced, 5 git or hook failure,
6 state conflict (staged changes in the way, history or files that no longer
match a plan's record, or another run holding the lock).
"""

from __future__ import annotations

import argparse
from collections.abc import Callable, Container, Generator, Mapping, Sequence, Set
import contextlib
import dataclasses
import enum
import hashlib
import json
import os
import re
import shlex
import stat
import subprocess
import sys
import time
from typing import TYPE_CHECKING, Any, NewType, NoReturn, cast

if TYPE_CHECKING:
    from typing import TypeAlias

HUNK_RE = re.compile(
    r"@@ -(?P<old_start>\d+)(?:,(?P<old_count>\d+))?"
    r" \+(?P<new_start>\d+)(?:,(?P<new_count>\d+))? @@(?P<section>.*)"
)
NO_NEWLINE = "\\"  # prefix of '\ No newline at end of file' markers
NO_NEWLINE_MARKER = "\\ No newline at end of file"
# Pin every diff setting a user's config could change, so parsing and 'show'
# numbering never depend on it.
DIFF_FLAGS = (
    "--no-color",
    "--no-ext-diff",
    "--no-textconv",
    "--no-relative",
    "--no-renames",
    "--src-prefix=a/",
    "--dst-prefix=b/",
    "-U3",
    "--inter-hunk-context=0",
)
RECORD_VERSION = 2
RECORD_MAX_AGE = 14 * 24 * 60 * 60  # seconds; git's default prune age for loose objects
HISTORY_LOOKBACK = 100  # commits searched for the base of a plan's record
STALE_LOCK_GRACE = 10.0  # seconds an unreadable lock file is presumed mid-write

RepoPath = NewType("RepoPath", str)  # relative to the repository root, '/'-separated
_LineId: TypeAlias = tuple[int, int]  # (hunk index, line index within the hunk)


# === ERRORS ===


def assert_never(value: NoReturn) -> NoReturn:
    """Fails on a case that exhaustive type checking says can't happen.

    Args:
        value: The value that no case handled.

    Raises:
        AssertionError: Always; reaching this is a bug.
    """
    raise AssertionError(f"unhandled case: {value!r}")


class Exit(enum.IntEnum):
    """A process exit code; the module docstring lists them for callers.

    Attributes:
        OK: Done, or nothing left to do.
        USAGE: The command line is wrong.
        NOTHING_SELECTED: A selector matched nothing, or a file has no changes.
        INVALID: Invalid input, or a file that can't be sliced.
        GIT: Git or a hook failed.
        CONFLICT: State is in the way: staged changes, history or files that
            no longer match a plan's record, or another run holding the lock.
    """

    OK = 0
    USAGE = 2
    NOTHING_SELECTED = 3
    INVALID = 4
    GIT = 5
    CONFLICT = 6


class Error(Exception):
    """A failure the user can act on, as opposed to a bug in this script.

    Attributes:
        code: The exit code that reports it.
        message: What went wrong, as the user sees it.
    """

    def __init__(self, code: Exit, message: str) -> None:
        super().__init__(message)
        self.code = code
        self.message = message


# === DIFF MODEL ===


class Kind(enum.Enum):
    """What a line of a hunk does; the value is its sign in a unified diff.

    Attributes:
        CTX: A context line, kept as it is.
        ADD: An added line.
        DEL: A deleted line.
    """

    CTX = " "
    ADD = "+"
    DEL = "-"


@dataclasses.dataclass(frozen=True)
class Line:
    r"""One line of a hunk.

    Attributes:
        kind: Whether the line is context, added or deleted.
        text: The line without its sign or newline; CRLF files keep their "\r".
        eol: False when a "\ No newline at end of file" marker follows.
        pos: The line's number in the working file; a deleted line gets the
            number of the line it sat above.
    """

    kind: Kind
    text: str
    eol: bool
    pos: int


@dataclasses.dataclass(frozen=True)
class Hunk:
    """One hunk of a unified diff.

    Attributes:
        old_start: The old-side start line in the hunk header.
        section: Whatever follows the closing "@@" of the header.
        lines: The hunk's lines, in order.
    """

    old_start: int
    section: str
    lines: tuple[Line, ...]

    @property
    def old_count(self) -> int:
        """The number of lines the hunk has on the old side."""
        return sum(1 for line in self.lines if line.kind is not Kind.ADD)

    @property
    def first_old(self) -> int:
        """Old-side line the hunk starts at.

        For a pure insertion, the line after it.
        """
        return self.old_start if self.old_count else self.old_start + 1


class Change(enum.Enum):
    """What a diff does to its file as a whole.

    Attributes:
        MODIFIED: The file exists before and after.
        ADDED: The diff creates the file.
        DELETED: The diff deletes the file.
    """

    MODIFIED = "modified"
    ADDED = "added"
    DELETED = "deleted"


@dataclasses.dataclass(frozen=True)
class Patch:
    """One file's unified diff.

    Attributes:
        header: The lines before the first hunk, as given.
        hunks: The diff's hunks, in order.
    """

    header: tuple[str, ...]
    hunks: tuple[Hunk, ...]

    @property
    def change(self) -> Change:
        """What the diff does to the file as a whole."""
        for line in self.header:
            if line.startswith("new file mode ") or line == "--- /dev/null":
                return Change.ADDED
            if line.startswith("deleted file mode ") or line == "+++ /dev/null":
                return Change.DELETED
        return Change.MODIFIED

    @property
    def new_mode(self) -> str | None:
        """The file's mode after the diff, or None when the diff sets none."""
        for line in self.header:
            for prefix in ("new mode ", "new file mode "):
                if line.startswith(prefix):
                    return line.removeprefix(prefix).strip()
        return None

    @property
    def binary(self) -> bool:
        """Whether the diff is of a binary file."""
        return any(
            line.startswith("Binary files ") or line == "GIT binary patch"
            for line in self.header
        )

    @property
    def file_level(self) -> bool:
        """Whether the diff changes the file's mode or existence."""
        return self.new_mode is not None or self.change is not Change.MODIFIED

    def changes(self) -> list[tuple[_LineId, Line]]:
        """Returns every change line with its id, in diff order."""
        out: list[tuple[_LineId, Line]] = []
        for h, hunk in enumerate(self.hunks):
            for i, line in enumerate(hunk.lines):
                if line.kind is not Kind.CTX:
                    out.append(((h, i), line))
        return out

    def line(self, line_id: _LineId) -> Line:
        """Returns the line with id `line_id`."""
        return self.hunks[line_id[0]].lines[line_id[1]]


def parse_patch(text: str) -> Patch:
    """Parses a single-file unified diff.

    Only a newline character ends a line, so a carriage return or form feed
    stays part of the line it's in.

    Args:
        text: The diff.

    Returns:
        The parsed diff.

    Raises:
        Error: The text is not one file's unified diff.
    """
    src = text.split("\n")
    if src and src[-1] == "":
        src.pop()
    pos = 0
    while pos < len(src) and not src[pos].startswith("@@"):
        pos += 1
    header = tuple(src[:pos])
    if sum(1 for line in header if line.startswith("diff --git ")) > 1:
        raise Error(Exit.INVALID, "multi-file patch: give one file at a time")
    hunks: list[Hunk] = []
    while pos < len(src):
        hunk, pos = _parse_hunk(src, pos)
        hunks.append(hunk)
        if pos < len(src) and not src[pos].startswith("@@"):
            raise Error(
                Exit.INVALID,
                f"unexpected content after hunk (multi-file patch?): {src[pos]!r}",
            )
    return Patch(header, tuple(hunks))


def _parse_hunk(src: Sequence[str], pos: int) -> tuple[Hunk, int]:
    """Parses the hunk whose header line is src[pos].

    Args:
        src: The diff's lines.
        pos: The index of the hunk's header line.

    Returns:
        A tuple (hunk, end): the hunk, and the index of the line after it.

    Raises:
        Error: The header or a body line is malformed, or the body is cut short.
    """
    fields = HUNK_RE.match(src[pos])
    if fields is None:
        raise Error(
            Exit.INVALID, f"unsupported hunk header (combined diff?): {src[pos]!r}"
        )
    counts = fields.groupdict(default="1")  # a unified diff omits a count of 1
    old_left, new_left = int(counts["old_count"]), int(counts["new_count"])
    new_start = int(fields.group("new_start"))
    next_pos = new_start if new_left else new_start + 1
    pos += 1
    lines: list[Line] = []
    while pos < len(src) and (
        old_left > 0 or new_left > 0 or src[pos].startswith(NO_NEWLINE)
    ):
        raw = src[pos]
        pos += 1
        if raw.startswith(NO_NEWLINE):
            if not lines:
                raise Error(
                    Exit.INVALID,
                    f'"\\ No newline" marker with no line before it: {raw!r}',
                )
            lines[-1] = dataclasses.replace(lines[-1], eol=False)
            continue
        sign, body = raw[:1], raw[1:]
        if sign == "+":
            kind, line_pos = Kind.ADD, next_pos
            new_left -= 1
            next_pos += 1
        elif sign == "-":
            kind, line_pos = Kind.DEL, next_pos
            old_left -= 1
        elif sign in (" ", ""):  # '' is a blank line under diff.suppressBlankEmpty
            kind, line_pos = Kind.CTX, next_pos
            old_left -= 1
            new_left -= 1
            next_pos += 1
        else:
            raise Error(Exit.INVALID, f"malformed hunk line: {raw!r}")
        if old_left < 0 or new_left < 0:
            raise Error(
                Exit.INVALID, f"hunk body exceeds its declared counts at: {raw!r}"
            )
        lines.append(Line(kind, body, True, line_pos))
    if old_left > 0 or new_left > 0:
        raise Error(Exit.INVALID, "truncated hunk body (patch cut short?)")
    hunk = Hunk(int(fields.group("old_start")), fields.group("section"), tuple(lines))
    return hunk, pos


# === SELECTORS ===


@dataclasses.dataclass(frozen=True)
class AddSelector:
    """A selector for added lines that start with some text.

    Attributes:
        text: The text the line starts with, before or after its indentation.
        follow: How many change lines of the same sign to take after each match.
        block: Whether to widen each match to its whole run of change lines.
    """

    text: str
    follow: int = 0
    block: bool = False


@dataclasses.dataclass(frozen=True)
class DelSelector:
    """A selector for deleted lines that start with some text.

    Attributes:
        text: The text the line starts with, before or after its indentation.
        follow: How many change lines of the same sign to take after each match.
        block: Whether to widen each match to its whole run of change lines.
    """

    text: str
    follow: int = 0
    block: bool = False


@dataclasses.dataclass(frozen=True)
class RegexSelector:
    """A selector for change lines that match a regex.

    Attributes:
        pattern: The regex, searched for in the line with its +/- sign.
        follow: How many change lines of the same sign to take after each match.
        block: Whether to widen each match to its whole run of change lines.
    """

    pattern: re.Pattern[str]
    follow: int = 0
    block: bool = False


@dataclasses.dataclass(frozen=True)
class LinesSelector:
    """A selector for change lines in a range of working-file line numbers.

    Attributes:
        first: The first line number of the range, as 'show' prints them.
        last: The last line number of the range, included.
    """

    first: int
    last: int


@dataclasses.dataclass(frozen=True)
class HunkSelector:
    """A selector for every change line in some hunks.

    Attributes:
        numbers: The hunks' numbers, from 1, as 'show' prints them.
    """

    numbers: tuple[int, ...]


@dataclasses.dataclass(frozen=True)
class AllSelector:
    """A selector for every change line and the file-level change."""


# A string, since Python 3.9 can't evaluate X | Y at runtime.
_Selector: TypeAlias = "AddSelector | DelSelector | RegexSelector | LinesSelector | HunkSelector | AllSelector"


@dataclasses.dataclass(frozen=True)
class Rule:
    """A selector together with how the user wrote it.

    Attributes:
        selector: What the rule selects.
        origin: How the user wrote it, for messages.
    """

    selector: _Selector
    origin: str


def _text(value: object, where: str) -> str:
    if not isinstance(value, str) or not value:
        raise Error(Exit.INVALID, f"{where}: expected non-empty text")
    return value


def _count(value: object, where: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int) or value < 0:
        raise Error(Exit.INVALID, f"{where}: expected a non-negative integer")
    return value


def _build_add(value: object, where: str) -> _Selector:
    return AddSelector(_text(value, where))


def _build_del(value: object, where: str) -> _Selector:
    return DelSelector(_text(value, where))


def _build_regex(value: object, where: str) -> _Selector:
    source = _text(value, where)
    try:
        return RegexSelector(re.compile(source))
    except re.error as exc:
        raise Error(Exit.INVALID, f"{where}: invalid regex {source!r}: {exc}") from exc


def _build_lines(value: object, where: str) -> _Selector:
    """Returns a LinesSelector for a line number or a range like "10-25".

    Args:
        value: A line number, or text such as "10-25" or "10".
        where: Where the value came from, for messages.

    Raises:
        Error: The value is neither, or the range is empty or starts below 1.
    """
    bounds = None
    if isinstance(value, str):
        bounds = re.fullmatch(r"\s*(\d+)\s*(?:-\s*(\d+)\s*)?", value)
    if isinstance(value, int) and not isinstance(value, bool):
        first = last = value
    elif bounds is not None:
        first = int(bounds.group(1))
        last = first if bounds.group(2) is None else int(bounds.group(2))
    else:
        raise Error(Exit.INVALID, f'{where}: expected a line range like "10-25"')
    if first < 1 or last < first:
        raise Error(Exit.INVALID, f"{where}: a line range needs 1 <= A <= B")
    return LinesSelector(first, last)


def _build_hunk(value: object, where: str) -> _Selector:
    """Returns a HunkSelector for hunk numbers, or text like "1,3".

    Args:
        value: A hunk number, a list of them, or text such as "1,3".
        where: Where the value came from, for messages.

    Raises:
        Error: There is no hunk number, or one isn't a positive integer.
    """
    if isinstance(value, list):
        items = cast(list[object], value)
    elif isinstance(value, str):
        items = [
            int(part) if part.strip().isdigit() else part for part in value.split(",")
        ]
    else:
        items = [value]
    numbers = tuple(_count(item, where) for item in items)
    if not numbers:
        raise Error(Exit.INVALID, f"{where}: expected at least one hunk number")
    if 0 in numbers:
        raise Error(Exit.INVALID, f"{where}: hunk numbers start at 1")
    return HunkSelector(numbers)


def _build_all(value: object, where: str) -> _Selector:
    if value is not True:
        raise Error(Exit.INVALID, f'{where}: "all" takes the value true')
    return AllSelector()


@dataclasses.dataclass(frozen=True)
class SelectorKind:
    """One kind of selector: its JSON key and CLI flag, and how to build it.

    Attributes:
        key: The selector's key in a plan file; with "--", its CLI flag.
        metavar: The CLI flag's value name, or None for a flag that takes no
            value.
        help: The CLI flag's help text.
        modifiable: Whether follow and block go with it.
        build: Builds the selector from its value; the second argument names
            the value in error messages.
        needs_snapshot: Whether it names lines by their place in one diff,
            which holds only where every selector reads that same diff: a
            plan, or a patch file. Each stage renumbers the hunks left.
    """

    key: str
    metavar: str | None
    help: str
    modifiable: bool
    build: Callable[[object, str], _Selector]
    needs_snapshot: bool = False


SELECTOR_KINDS: tuple[SelectorKind, ...] = (
    SelectorKind("add", "TEXT", "added lines starting with TEXT", True, _build_add),
    SelectorKind("del", "TEXT", "deleted lines starting with TEXT", True, _build_del),
    SelectorKind(
        "regex",
        "RE",
        "change lines matching RE (+/- sign included)",
        True,
        _build_regex,
    ),
    SelectorKind(
        "lines", "A-B", "change lines at working-file lines A..B", False, _build_lines
    ),
    SelectorKind(
        "hunk",
        "N",
        "every change line in hunk N (or N,M)",
        False,
        _build_hunk,
        needs_snapshot=True,
    ),
    SelectorKind("all", None, "every change, mode changes included", False, _build_all),
)
KINDS_BY_KEY = {kind.key: kind for kind in SELECTOR_KINDS}
MODIFIERS = ("follow", "block")


def parse_selector(value: object, where: str, origin: str) -> Rule:
    """Parses a selector object, the shape plan files and the CLI share.

    Args:
        value: The selector object, decoded from JSON or built from CLI flags.
        where: Where the object came from, for error messages.
        origin: How the user wrote the selector, kept for later messages.

    Returns:
        The rule the object describes.

    Raises:
        Error: The object is not a valid selector.
    """
    if not isinstance(value, dict):
        raise Error(Exit.INVALID, f"{where}: expected a selector object")
    obj = cast(dict[str, object], value)
    present = [key for key in KINDS_BY_KEY if key in obj]
    if len(present) != 1:
        raise Error(
            Exit.INVALID, f"{where}: needs exactly one of {', '.join(KINDS_BY_KEY)}"
        )
    unknown = sorted(set(obj) - set(KINDS_BY_KEY) - set(MODIFIERS) - {"note"})
    if unknown:
        raise Error(
            Exit.INVALID, f"{where}: unknown key(s): {', '.join(map(repr, unknown))}"
        )
    kind = KINDS_BY_KEY[present[0]]
    selector = kind.build(obj[kind.key], f"{where}.{kind.key}")
    if any(key in obj for key in MODIFIERS):
        if not isinstance(selector, (AddSelector, DelSelector, RegexSelector)):
            raise Error(
                Exit.INVALID,
                f"{where}: follow and block only go with add, del or regex",
            )
        block = obj.get("block", False)
        if not isinstance(block, bool):
            raise Error(Exit.INVALID, f"{where}.block: expected true or false")
        follow = _count(obj.get("follow", 0), f"{where}.follow")
        selector = dataclasses.replace(selector, follow=follow, block=block)
    return Rule(selector, origin)


def selector_spec(selector: _Selector) -> dict[str, object]:
    """Returns the canonical selector object, the inverse of parse_selector."""
    if isinstance(selector, AddSelector):
        return {
            "add": selector.text,
            "follow": selector.follow,
            "block": selector.block,
        }
    if isinstance(selector, DelSelector):
        return {
            "del": selector.text,
            "follow": selector.follow,
            "block": selector.block,
        }
    if isinstance(selector, RegexSelector):
        return {
            "regex": selector.pattern.pattern,
            "follow": selector.follow,
            "block": selector.block,
        }
    if isinstance(selector, LinesSelector):
        return {"lines": f"{selector.first}-{selector.last}"}
    if isinstance(selector, HunkSelector):
        return {"hunk": list(selector.numbers)}
    # Kept so assert_never below fails type checking when a selector is added.
    if isinstance(selector, AllSelector):  # pyright: ignore[reportUnnecessaryIsInstance]
        return {"all": True}
    assert_never(selector)


def starts_with(text: str, prefix: str) -> bool:
    """Returns whether `text` starts with `prefix`, indentation aside."""
    return text.startswith(prefix) or text.lstrip(" \t").startswith(prefix)


def _widen(
    patch: Patch,
    hits: Set[_LineId],
    follow: int,
    block: bool,
) -> frozenset[_LineId]:
    """Adds each hit's follow window and, with block, its run of change lines.

    Args:
        patch: The diff the hits are in.
        hits: The change lines the selector matched.
        follow: How many change lines of the same sign to add after each hit.
        block: Whether to then add each line's whole run of adjacent change
            lines.

    Returns:
        The hits and the lines they widen to.
    """
    out = set(hits)
    for h, i in hits:
        lines = patch.hunks[h].lines
        j, left = i + 1, follow
        while left > 0 and j < len(lines) and lines[j].kind is lines[i].kind:
            out.add((h, j))
            j += 1
            left -= 1
    if block:
        for h, i in list(out):
            lines = patch.hunks[h].lines
            lo, hi = i, i
            while lo > 0 and lines[lo - 1].kind is not Kind.CTX:
                lo -= 1
            while hi + 1 < len(lines) and lines[hi + 1].kind is not Kind.CTX:
                hi += 1
            out.update((h, j) for j in range(lo, hi + 1))
    return frozenset(out)


def match_rule(patch: Patch, rule: Rule, label: str) -> frozenset[_LineId]:
    """Returns the change lines of a diff that a rule selects.

    Args:
        patch: The diff to select from.
        rule: The rule to apply.
        label: The diff's name, for messages.

    Returns:
        The selected change lines; empty when the rule matches nothing.

    Raises:
        Error: The rule names a hunk the diff doesn't have.
    """
    selector = rule.selector
    changes = patch.changes()
    if isinstance(selector, AddSelector):
        hits = {
            line_id
            for line_id, line in changes
            if line.kind is Kind.ADD and starts_with(line.text, selector.text)
        }
        return _widen(patch, hits, selector.follow, selector.block)
    if isinstance(selector, DelSelector):
        hits = {
            line_id
            for line_id, line in changes
            if line.kind is Kind.DEL and starts_with(line.text, selector.text)
        }
        return _widen(patch, hits, selector.follow, selector.block)
    if isinstance(selector, RegexSelector):
        hits = {
            line_id
            for line_id, line in changes
            if selector.pattern.search(line.kind.value + line.text)
        }
        return _widen(patch, hits, selector.follow, selector.block)
    if isinstance(selector, LinesSelector):
        return frozenset(
            line_id
            for line_id, line in changes
            if selector.first <= line.pos <= selector.last
        )
    if isinstance(selector, HunkSelector):
        missing = [n for n in selector.numbers if n > len(patch.hunks)]
        if missing:
            raise Error(
                Exit.INVALID,
                f"{rule.origin}: {label!r} has {len(patch.hunks)} hunk(s), "
                f"so there is no hunk {missing[0]}",
            )
        wanted = {n - 1 for n in selector.numbers}
        return frozenset(line_id for line_id, _ in changes if line_id[0] in wanted)
    # Kept so assert_never below fails type checking when a selector is added.
    if isinstance(selector, AllSelector):  # pyright: ignore[reportUnnecessaryIsInstance]
        return frozenset(line_id for line_id, _ in changes)
    assert_never(selector)


@dataclasses.dataclass(frozen=True)
class Selection:
    """What a step's selectors pick from a diff.

    Attributes:
        lines: The change lines the selectors named.
        file_change: Whether an --all took the diff's mode change or file
            add/delete.
    """

    lines: frozenset[_LineId]
    file_change: bool


def select(
    patch: Patch,
    rules: Sequence[Rule],
    label: str,
) -> tuple[Selection, list[Rule]]:
    """Applies rules to a diff.

    Args:
        patch: The diff to select from.
        rules: The rules to apply.
        label: The diff's name, for messages.

    Returns:
        A tuple (selection, unmatched): what the rules select together, and the
        rules that matched nothing.

    Raises:
        Error: A rule names a hunk the diff doesn't have.
    """
    chosen: set[_LineId] = set()
    unmatched: list[Rule] = []
    whole = False
    for rule in rules:
        hits = match_rule(patch, rule, label)
        takes_file = isinstance(rule.selector, AllSelector) and patch.file_level
        if not hits and not takes_file:
            unmatched.append(rule)
        chosen |= hits
        whole = whole or takes_file
    return Selection(frozenset(chosen), whole), unmatched


def implied_lines(patch: Patch, taken: Set[_LineId]) -> frozenset[_LineId]:
    """Returns the change lines that taking `taken` also takes.

    No rule names these. Only the old last line can lack a newline. If it
    stays and lines are added after it, it has to gain one; when the diff
    holds exactly that as a -x/+x pair, the pair goes with the lines that
    need it, so every change a commit makes is one of its claimed lines.

    Args:
        patch: The diff.
        taken: The change lines taken so far.
    """
    for h, hunk in enumerate(patch.hunks):
        for i, line in enumerate(hunk.lines):
            if line.kind is not Kind.DEL or line.eol or (h, i) in taken:
                continue
            after = [(h, j) for j in range(i + 1, len(hunk.lines))]  # all additions
            if not any(line_id in taken for line_id in after):
                return frozenset()
            fix = next(
                (
                    line_id
                    for line_id in after
                    if patch.line(line_id).eol and patch.line(line_id).text == line.text
                ),
                None,
            )
            return frozenset() if fix is None else frozenset({(h, i), fix}) - taken
    return frozenset()


class Why(enum.Enum):
    """Why a commit takes a change.

    Attributes:
        NAMED: One of the commit's selectors matched it.
        IMPLIED: Lines the commit adds after the file's old last line need that
            line's newline fix.
        CARRIED: The file's mode change or add/delete, which goes with the first
            commit that takes any of the file's lines.
    """

    NAMED = "named"
    IMPLIED = "implied"
    CARRIED = "carried"


@dataclasses.dataclass(frozen=True)
class Claim:
    """One commit's hold on one change in a file's diff.

    Attributes:
        commit: The commit's index in its plan, from 0.
        why: Why the commit takes the change.
    """

    commit: int
    why: Why


@dataclasses.dataclass(frozen=True)
class Claims:
    """A file's changes divided among commits, each change taken at most once.

    Attributes:
        lines: The claim on each change line that some commit takes.
        file_change: The claim on the diff's mode change or file add/delete, or
            None when the diff has none or no commit takes it.
    """

    lines: Mapping[_LineId, Claim]
    file_change: Claim | None

    def taken(self, commit: int) -> frozenset[_LineId]:
        """Returns the change lines `commit` and earlier commits take."""
        return frozenset(
            line_id for line_id, claim in self.lines.items() if claim.commit <= commit
        )

    def file_taken(self, commit: int) -> bool:
        """Returns whether `commit` or an earlier one takes the file change."""
        return self.file_change is not None and self.file_change.commit <= commit

    def implied(self) -> int:
        """Returns how many change lines are taken because others need them."""
        return sum(1 for claim in self.lines.values() if claim.why is Why.IMPLIED)


FILE_CHANGE_NAMES = {
    Change.MODIFIED: "mode change",
    Change.ADDED: "creation",
    Change.DELETED: "deletion",
}


def divide(label: str, patch: Patch, picks: Sequence[tuple[int, Selection]]) -> Claims:
    """Divides a file's changes among the commits that select from it.

    Each commit takes the change lines its selection names, the newline fix
    those imply, and, if no earlier commit took anything, the file-level change.

    Args:
        label: The file's name, for messages.
        patch: The file's diff.
        picks: Each commit's selection from the diff, as (commit index,
            selection) pairs in commit order.

    Returns:
        Which commit takes each change, and why.

    Raises:
        Error: Two commits take the same change line, or the same file-level
            change.
    """
    lines: dict[_LineId, Claim] = {}
    file_change: Claim | None = None
    for commit, selection in picks:
        for line_id in sorted(selection.lines):
            earlier = lines.get(line_id)
            if earlier is not None:
                raise _taken_twice(label, patch.line(line_id), earlier, commit)
            lines[line_id] = Claim(commit, Why.NAMED)
        for line_id in implied_lines(patch, frozenset(lines)):
            lines[line_id] = Claim(commit, Why.IMPLIED)
        if not patch.file_level:
            continue
        if selection.file_change:
            if file_change is not None and file_change.commit != commit:
                raise Error(
                    Exit.INVALID,
                    f"{label!r}: its {FILE_CHANGE_NAMES[patch.change]} is taken by "
                    f"commit {file_change.commit + 1} and commit {commit + 1}",
                )
            file_change = Claim(commit, Why.NAMED)
        elif selection.lines and file_change is None:
            file_change = Claim(commit, Why.CARRIED)
    return Claims(lines, file_change)


def _taken_twice(label: str, line: Line, earlier: Claim, commit: int) -> Error:
    """Returns the error for a change line that two commits take."""
    why = ""
    if earlier.why is Why.IMPLIED:
        why = (
            f"; commit {earlier.commit + 1} takes it implicitly, because the lines it "
            "adds after the file's old last line need that line to end with a newline"
        )
    return Error(
        Exit.INVALID,
        f"{label!r} line {line.pos} ({line.kind.value + line.text!r}) is taken by commit "
        f"{earlier.commit + 1} and commit {commit + 1}{why}",
    )


def implied_note(count: int) -> str:
    """Returns the note that reports `count` implied lines, or "" for none."""
    return f" ({count} implied: the old last line needs a newline)" if count else ""


def unmatched_message(label: str, rules: Sequence[Rule]) -> str:
    """Returns a message naming each rule that matched nothing in `label`."""
    return "\n".join(f"{rule.origin} matched nothing in {label!r}" for rule in rules)


# === CONTENT ===


def split_text(text: str) -> list[tuple[str, bool]]:
    """Returns file content as (line, ends-with-newline) pairs."""
    if not text:
        return []
    parts = text.split("\n")
    if parts[-1] == "":
        return [(part, True) for part in parts[:-1]]
    return [(part, True) for part in parts[:-1]] + [(parts[-1], False)]


def build_content(base: str, patch: Patch, chosen: Set[_LineId], label: str) -> str:
    """Applies some change lines of a diff to the content it was made from.

    Args:
        base: The content the diff was made from.
        patch: The diff.
        chosen: The change lines to apply; the rest are left out.
        label: The file's name, for messages.

    Returns:
        The content with the chosen changes applied.

    Raises:
        Error: The diff doesn't match `base`.
    """
    old = split_text(base)
    out: list[tuple[str, bool]] = []
    at = 0
    for h, hunk in enumerate(patch.hunks):
        start = hunk.first_old - 1
        if start < at or start > len(old):
            raise _mismatch(label, start + 1)
        out.extend(old[at:start])
        at = start
        for i, line in enumerate(hunk.lines):
            if line.kind is Kind.ADD:
                if (h, i) in chosen:
                    out.append((line.text, line.eol))
                continue
            if at >= len(old) or old[at] != (line.text, line.eol):
                raise _mismatch(label, at + 1)
            if not (line.kind is Kind.DEL and (h, i) in chosen):
                out.append(old[at])
            at += 1
    out.extend(old[at:])
    last = len(out) - 1
    # A line that lost its place at the end of the file gets its newline back.
    return "".join(
        text + ("\n" if eol or n < last else "") for n, (text, eol) in enumerate(out)
    )


def _mismatch(label: str, line_no: int) -> Error:
    return Error(
        Exit.CONFLICT,
        f"the diff of {label!r} disagrees with the content it applies to at line "
        f"{line_no}; if the index or HEAD changed while this ran, rerun",
    )


# === PATCH OUTPUT (slice) ===


def render_slice(patch: Patch, taken: Set[_LineId]) -> tuple[str, int]:
    """Cuts a diff down to some of its change lines.

    Args:
        patch: The diff.
        taken: The change lines to keep. Deleted lines left out become context;
            added lines left out are dropped.

    Returns:
        A tuple (text, kept): the cut-down diff, and how many hunks it kept.

    Raises:
        Error: Part of a file deletion is kept, but the header names no usable
            path for the file that remains.
    """
    header = patch.header
    if patch.change is Change.DELETED and not all(
        line_id in taken for line_id, line in patch.changes() if line.kind is Kind.DEL
    ):
        header = _modification_header(header)
    out = list(header)
    delta = kept = 0
    for h, hunk in enumerate(patch.hunks):
        body: list[tuple[str, str, bool]] = []
        changed = False
        for i, line in enumerate(hunk.lines):
            picked = (h, i) in taken
            if line.kind is Kind.CTX:
                body.append((" ", line.text, line.eol))
            elif line.kind is Kind.DEL:
                body.append(("-" if picked else " ", line.text, line.eol))
                changed = changed or picked
            elif picked:
                body.append(("+", line.text, line.eol))
                changed = True
        if not changed:
            continue
        body = _newline_before_more(body)
        old_count = sum(1 for sign, _, _ in body if sign != "+")
        new_count = sum(1 for sign, _, _ in body if sign != "-")
        old_start = hunk.first_old - (0 if old_count else 1)
        new_start = hunk.first_old + delta - (0 if new_count else 1)
        out.append(
            f"@@ -{old_start},{old_count} +{new_start},{new_count} @@{hunk.section}"
        )
        for sign, text, eol in body:
            out.append(sign + text)
            if not eol:
                out.append(NO_NEWLINE_MARKER)
        delta += new_count - old_count
        kept += 1
    return "\n".join(out) + "\n", kept


def _newline_before_more(
    body: Sequence[tuple[str, str, bool]],
) -> list[tuple[str, str, bool]]:
    """Returns `body` with a -/+ pair where a kept last line needs a newline.

    An unselected deletion of the final, newline-less line becomes context; if
    added lines follow it, it needs a newline, which takes a -/+ pair to say.

    Args:
        body: A hunk body as (sign, text, ends-with-newline) triples.
    """
    for index, (sign, text, eol) in enumerate(body):
        following = index + 1
        if (
            sign == " "
            and not eol
            and any(later != "-" for later, _, _ in body[following:])
        ):
            return [
                *body[:index],
                ("-", text, False),
                ("+", text, True),
                *body[following:],
            ]
    return list(body)


def _modification_header(header: Sequence[str]) -> tuple[str, ...]:
    """Returns a file deletion's header as a modification's header.

    A slice that keeps part of a deleted file modifies the file instead.

    Args:
        header: The deletion's header lines.

    Raises:
        Error: The header names no usable path for the file.
    """
    old = next((line[4:] for line in header if line.startswith("--- ")), None)
    git_line = next((line for line in header if line.startswith("diff --git ")), None)
    new: str | None = None
    if old is not None and git_line is not None:
        rest = git_line.removeprefix("diff --git ")
        if rest.startswith(old + " "):
            new = rest.removeprefix(old + " ")
    if old is not None and new is None and not old.startswith('"') and "/" in old:
        new = "b/" + old.split("/", 1)[1]
    if new is None:
        raise Error(
            Exit.INVALID,
            "can't keep part of this file deletion: its header has no usable paths",
        )
    kept = [
        line for line in header if not line.startswith(("deleted file mode ", "index "))
    ]
    return tuple(f"+++ {new}" if line == "+++ /dev/null" else line for line in kept)


# === GIT BOUNDARY ===


def decode(data: bytes) -> str:
    """Decodes bytes as UTF-8, keeping undecodable bytes for encode."""
    return data.decode("utf-8", "surrogateescape")


def encode(text: str) -> bytes:
    """Encodes text from decode back into the bytes it came from."""
    return text.encode("utf-8", "surrogateescape")


def run_git(
    args: Sequence[str],
    *,
    cwd: str | None = None,
    stdin: bytes | None = None,
) -> subprocess.CompletedProcess[bytes]:
    """Runs git and captures its output.

    Args:
        args: The git arguments.
        cwd: The directory to run git in; the current directory if None.
        stdin: Bytes to feed git on standard input.

    Returns:
        The finished process, whatever its exit code.

    Raises:
        Error: Git can't be started.
    """
    try:
        return subprocess.run(
            ["git", *args], cwd=cwd, input=stdin, capture_output=True, check=False
        )
    except OSError as exc:
        raise Error(Exit.GIT, f"cannot run git: {exc}") from exc


def _git_label(args: Sequence[str]) -> str:
    """Returns the git subcommand in `args`, skipping -c options."""
    skip = False
    for arg in args:
        if skip:
            skip = False
        elif arg == "-c":
            skip = True
        elif not arg.startswith("-"):
            return arg
    return "git"


class BaseSource(enum.Enum):
    """Where the entry that a file's diff starts from comes from.

    Attributes:
        INDEX: The index, for stage: slices pile up on whatever is staged.
        HEAD: The last commit, for plans: each commit is computed from the last.
    """

    INDEX = "index"
    HEAD = "HEAD"


@dataclasses.dataclass(frozen=True)
class Staged:
    """An index or tree entry of a file.

    Attributes:
        mode: The file's mode, such as "100644".
        blob: The id of the file's content.
    """

    mode: str
    blob: str


# A string, like _Selector. None: the path is absent.
_Entry: TypeAlias = "Staged | None"


@dataclasses.dataclass(frozen=True)
class FileDiff:
    """A file's diff with the entry and content it starts from.

    Attributes:
        path: The file.
        patch: The file's diff.
        base: The entry the diff starts from; None when the file is absent.
        base_text: The content of `base`; empty when the file is absent.
    """

    path: RepoPath
    patch: Patch
    base: _Entry
    base_text: str


class Refusal(enum.Enum):
    """A reason a path can't be sliced.

    Each value is (exit code, message template).

    Attributes:
        CLEAN: The file has no unstaged changes.
        MISSING: The path is in neither the working tree nor the index.
        NOT_A_FILE: The path is a directory.
        IGNORED: The file is untracked and ignored.
        BINARY: The file is binary.
        SUBMODULE: The path is a submodule.
        UNMERGED: The file has unresolved merge conflicts.
    """

    CLEAN = (Exit.NOTHING_SELECTED, "no unstaged changes in {path!r}")
    MISSING = (Exit.INVALID, "{path!r} is in neither the working tree nor the index")
    NOT_A_FILE = (Exit.INVALID, "{path!r} is a directory; name a single file")
    IGNORED = (
        Exit.INVALID,
        "{path!r} is ignored; 'git add -f' it first if it belongs in the repo",
    )
    BINARY = (
        Exit.INVALID,
        "{path!r} is a binary file; stage it whole with 'git add', then make its "
        "commit with 'stage' (no -m) and 'git commit': a plan or -m needs nothing "
        "else staged",
    )
    SUBMODULE = (
        Exit.INVALID,
        "{path!r} is a submodule; stage it with 'git add', then make its commit "
        "with 'stage' (no -m) and 'git commit': a plan or -m needs nothing else "
        "staged",
    )
    UNMERGED = (Exit.CONFLICT, "{path!r} has unresolved merge conflicts")

    def fail(self, path: str) -> Error:
        """Returns the error that reports this refusal for `path`."""
        code, template = self.value
        return Error(code, template.format(path=path))


@dataclasses.dataclass(frozen=True)
class Repo:
    """The git repository this command runs in.

    Attributes:
        top: The work tree's root directory.
        prefix: The current directory relative to `top`: "" or "dir/".
        state_dir: Where plan records and the lock live.
        zero_oid: The all-zeros object id, in the repository's hash format.
    """

    top: str
    prefix: str
    state_dir: str
    zero_oid: str

    @classmethod
    def discover(cls) -> Repo:
        """Returns the repository the current directory is in.

        Raises:
            Error: git rev-parse fails, as it does outside a git work tree.
        """
        result = run_git(
            [
                "rev-parse",
                "--show-toplevel",
                "--show-prefix",
                "--git-path",
                "slice-path",
                "--show-object-format",
            ]
        )
        if result.returncode != 0:
            raise Error(
                Exit.GIT, f"git rev-parse failed:\n{decode(result.stderr).strip()}"
            )
        top, prefix, state, object_format = decode(result.stdout).split("\n")[:4]
        return cls(
            top=top,
            prefix=prefix,
            state_dir=os.path.abspath(state),
            zero_oid="0" * (64 if object_format == "sha256" else 40),
        )

    def git(
        self,
        *args: str,
        stdin: bytes | None = None,
        ok: Container[int] = (0,),
    ) -> subprocess.CompletedProcess[bytes]:
        """Runs git at the top of the work tree.

        Args:
            *args: The git arguments.
            stdin: Bytes to feed git on standard input.
            ok: The exit codes that count as success.

        Returns:
            The finished process.

        Raises:
            Error: Git can't be started, or exits with a code not in `ok`.
        """
        result = run_git(args, cwd=self.top, stdin=stdin)
        if result.returncode not in ok:
            raise Error(
                Exit.GIT,
                f"git {_git_label(args)} failed:\n{decode(result.stderr).strip()}",
            )
        return result

    def repo_path(self, user: str) -> RepoPath:
        """Returns a path the user gave as a RepoPath.

        Args:
            user: The path as given: absolute, or relative to the current
                directory.

        Raises:
            Error: The path is outside the repository.
        """
        if os.path.isabs(user):
            user = os.path.normpath(user)
            parent = os.path.realpath(os.path.dirname(user))
            full = os.path.join(parent, os.path.basename(user))
            relative = os.path.relpath(full, os.path.realpath(self.top))
        else:
            relative = os.path.normpath(os.path.join(self.prefix, user))
        relative = relative.replace(os.sep, "/")
        if relative in (".", "..") or relative.startswith("../"):
            raise Error(Exit.INVALID, f"{user!r} is not a file inside the repository")
        return RepoPath(relative)

    def head(self) -> str | None:
        """Returns the commit HEAD points to, or None on an unborn branch."""
        result = self.git("rev-parse", "--verify", "-q", "HEAD^{commit}", ok=(0, 1))
        return decode(result.stdout).strip() or None

    def first_parents(self, limit: int) -> list[str]:
        """Returns up to `limit` first-parent commits from HEAD, HEAD first."""
        head = self.head()
        if head is None:
            return []
        out = self.git(
            "rev-list", "--first-parent", f"--max-count={limit}", head
        ).stdout
        return decode(out).split()

    def index_entries(self, paths: Sequence[RepoPath]) -> dict[RepoPath, _Entry]:
        """Returns each path's index entry; None for a path the index lacks.

        Args:
            paths: The paths to look up.

        Raises:
            Error: A path has unresolved merge conflicts.
        """
        entries: dict[RepoPath, _Entry] = {path: None for path in paths}
        out = self.git(
            "--literal-pathspecs", "ls-files", "-s", "-z", "--", *paths
        ).stdout
        for record in decode(out).split("\0"):
            if not record:
                continue
            meta, name = record.split("\t", 1)
            mode, blob, stage = meta.split(" ")
            path = RepoPath(name)
            if path not in entries:
                continue
            if stage != "0":
                raise Refusal.UNMERGED.fail(path)
            entries[path] = Staged(mode, blob)
        return entries

    def tree_entries(
        self,
        commit: str | None,
        paths: Sequence[RepoPath],
    ) -> dict[RepoPath, _Entry]:
        """Returns each path's entry in a commit's tree; None if it lacks one.

        Args:
            commit: The commit, or None for an unborn branch's HEAD, which has
                no paths.
            paths: The paths to look up.
        """
        entries: dict[RepoPath, _Entry] = {path: None for path in paths}
        if commit is None:
            return entries
        out = self.git(
            "--literal-pathspecs", "ls-tree", "-r", "-z", commit, "--", *paths
        ).stdout
        for record in decode(out).split("\0"):
            if not record:
                continue
            meta, name = record.split("\t", 1)
            mode, _, blob = meta.split(" ")
            if RepoPath(name) in entries:
                entries[RepoPath(name)] = Staged(mode, blob)
        return entries

    def staged_paths(self) -> list[RepoPath]:
        """Returns the paths whose index entry differs from HEAD's.

        Intent-to-add entries don't count.
        """
        out = self.git("diff", "--cached", "--name-only", "--no-renames", "-z").stdout
        return [RepoPath(name) for name in decode(out).split("\0") if name]

    def read_blob(self, blob: str) -> str:
        """Returns a blob's content."""
        return decode(self.git("cat-file", "blob", blob).stdout)

    def write_blob(self, text: str) -> str:
        """Stores `text` as a blob, unfiltered, and returns its id."""
        out = self.git(
            "hash-object", "-w", "--no-filters", "--stdin", stdin=encode(text)
        ).stdout
        return decode(out).strip()

    def install(self, entries: Mapping[RepoPath, _Entry]) -> None:
        """Sets index entries to exactly these, in one update.

        Repeating it changes nothing.

        Args:
            entries: Each path's new entry; None removes the path from the
                index.
        """
        records = [
            f"0 {self.zero_oid}\t{path}\0"
            if entry is None
            else f"{entry.mode} {entry.blob}\t{path}\0"
            for path, entry in entries.items()
        ]
        self.git("update-index", "-z", "--index-info", stdin=encode("".join(records)))

    def commit(self, message: str) -> subprocess.CompletedProcess[bytes]:
        """Commits the index and returns git's process, failed or not."""
        return self.git("commit", "-m", message, ok=range(256))

    def read_diff(self, path: RepoPath, source: BaseSource) -> FileDiff:
        """Returns a file's unstaged diff and the content it starts from.

        The diff always runs from the index to the working tree; an untracked
        file diffs against nothing, so it slices without 'git add -N'.

        Args:
            path: The file.
            source: Where the starting entry comes from. HEAD is right only
                while the index matches it, as a plan requires.

        Raises:
            Error: The path can't be sliced (see Refusal), or git fails.
        """
        index = self.index_entries([path])[path]
        full = os.path.join(self.top, path)
        if index is not None and index.mode == "160000":
            raise Refusal.SUBMODULE.fail(path)
        if os.path.isdir(full) and not os.path.islink(full):
            raise Refusal.NOT_A_FILE.fail(path)
        pinned = ("-c", "diff.suppressBlankEmpty=false")
        if index is None:
            if not os.path.lexists(full):
                raise Refusal.MISSING.fail(path)
            if self.git("check-ignore", "-q", "--", path, ok=(0, 1)).returncode == 0:
                raise Refusal.IGNORED.fail(path)
            raw = self.git(
                *pinned,
                "diff",
                "--no-index",
                *DIFF_FLAGS,
                "--",
                "/dev/null",
                path,
                ok=(0, 1),
            ).stdout
        else:
            raw = self.git(
                *pinned, "--literal-pathspecs", "diff", *DIFF_FLAGS, "--", path
            ).stdout
        if not raw:
            raise Refusal.CLEAN.fail(path)
        patch = parse_patch(decode(raw))
        if patch.binary:
            raise Refusal.BINARY.fail(path)
        if source is BaseSource.INDEX:
            base = index
        else:
            base = self.tree_entries(self.head(), [path])[path]
        return FileDiff(
            path, patch, base, "" if base is None else self.read_blob(base.blob)
        )

    def show_change(self, path: RepoPath, before: _Entry, after: _Entry) -> str:
        """Returns a diff between two entries of one path, labelled with it."""
        empty = self.write_blob("")
        old = empty if before is None else before.blob
        new = empty if after is None else after.blob
        out = decode(
            self.git(
                "diff", "--no-color", "--no-ext-diff", "--no-textconv", "-U3", old, new
            ).stdout
        )
        lines = [f"diff --git a/{path} b/{path}"]
        if before is not None and after is not None and before.mode != after.mode:
            lines += [f"old mode {before.mode}", f"new mode {after.mode}"]
        elif before is None and after is not None:
            lines.append(f"new file mode {after.mode}")
        elif before is not None and after is None:
            lines.append(f"deleted file mode {before.mode}")
        lines += [
            "--- /dev/null" if before is None else f"--- a/{path}",
            "+++ /dev/null" if after is None else f"+++ b/{path}",
        ]
        start = out.find("\n@@") + 1  # 0 when the diff has no hunks
        hunks = out[start:] if start > 0 else ""
        return "\n".join([*lines, hunks])


def entry_after(
    repo: Repo,
    diff: FileDiff,
    chosen: Set[_LineId],
    file_taken: bool,
) -> _Entry:
    """Returns a file's index entry once some of its changes are applied.

    Args:
        repo: The repository, which stores the new content.
        diff: The file's diff and starting content.
        chosen: The change lines to apply.
        file_taken: Whether to apply the diff's mode change or file add/delete
            too.

    Returns:
        The new entry; None when the file ends up deleted.

    Raises:
        Error: The diff doesn't match its starting content.
    """
    if not chosen and not file_taken:
        return diff.base
    patch = diff.patch
    if patch.change is Change.DELETED and all(
        line_id in chosen for line_id, line in patch.changes() if line.kind is Kind.DEL
    ):
        return None
    content = build_content(diff.base_text, patch, chosen, diff.path)
    if file_taken and patch.new_mode is not None:
        mode = patch.new_mode
    elif diff.base is not None:
        mode = diff.base.mode
    else:
        mode = "100644"
    return Staged(mode, repo.write_blob(content))


# === LOCK AND RECORDS ===


@contextlib.contextmanager
def repo_lock(repo: Repo) -> Generator[None, None, None]:
    """Holds the repository's slice-path lock while the block runs.

    One run at a time per repository; a lock whose owner died is taken over.

    Args:
        repo: The repository to lock.

    Returns:
        A context manager that holds the lock for its block.

    Raises:
        Error: Another live run holds the lock.
    """
    path = os.path.join(repo.state_dir, "lock")
    os.makedirs(repo.state_dir, exist_ok=True)
    for _ in range(3):
        try:
            fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o644)
        except FileExistsError:
            owner = _live_lock_owner(path)
            if owner is not None:
                raise Error(
                    Exit.CONFLICT,
                    f"another slice-path run ({owner}) is working in this repository; "
                    f"wait for it, or delete {path!r} if it is gone",
                ) from None
            with contextlib.suppress(FileNotFoundError):
                os.unlink(path)
            continue
        with os.fdopen(fd, "w") as handle:
            handle.write(str(os.getpid()))
        try:
            yield
        finally:
            with contextlib.suppress(FileNotFoundError):
                os.unlink(path)
        return
    raise Error(Exit.CONFLICT, f"could not take the lock {path!r}")


def _live_lock_owner(path: str) -> str | None:
    """Returns who holds the lock file at `path`, or None if nobody alive does.

    A lock that holds no pid yet counts as held for STALE_LOCK_GRACE seconds,
    since its owner may be writing it.

    Args:
        path: The lock file.
    """
    try:
        with open(path) as handle:
            content = handle.read().strip()
        age = time.time() - os.path.getmtime(path)
    except OSError:
        return None  # gone already: try again
    if not content.isdigit():
        return "starting up" if age < STALE_LOCK_GRACE else None
    try:
        os.kill(int(content), 0)
    except ProcessLookupError:
        return None
    except PermissionError:
        pass
    return f"pid {content}"


@dataclasses.dataclass(frozen=True)
class PlannedCommit:
    """What one commit of a plan should contain.

    Attributes:
        message: The commit message.
        entries: Every plan path's entry after this commit.
    """

    message: str
    entries: dict[RepoPath, _Entry]


@dataclasses.dataclass(frozen=True)
class Record:
    """What a plan's commits should contain, fixed when the plan starts.

    Attributes:
        base: HEAD when the plan started; None on an unborn branch.
        start: Every plan path's entry at `base`.
        worktree: Every plan path's working-tree fingerprint when the plan
            started (see worktree_fingerprints); the commits were worked out
            from that content, so the record holds only while it matches.
        commits: The plan's commits, in order.
    """

    base: str | None
    start: dict[RepoPath, _Entry]
    worktree: dict[RepoPath, str | None]
    commits: tuple[PlannedCommit, ...]

    @property
    def paths(self) -> list[RepoPath]:
        """The plan's paths."""
        return list(self.start)

    def state(self, done: int) -> dict[RepoPath, _Entry]:
        """Returns every plan path's entry after the first `done` commits."""
        return self.start if done == 0 else self.commits[done - 1].entries


def worktree_fingerprints(
    repo: Repo,
    paths: Sequence[RepoPath],
) -> dict[RepoPath, str | None]:
    """Returns a fingerprint of each path's working-tree content and kind.

    It hashes the raw bytes, so even a change that git's filters would undo
    counts as one; a plan then starts over, which is the safe side.

    Args:
        repo: The repository.
        paths: The paths.

    Returns:
        Each path's fingerprint; None for a path that doesn't exist.

    Raises:
        Error: A file can't be read.
    """
    prints: dict[RepoPath, str | None] = {}
    for path in paths:
        full = os.path.join(repo.top, path)
        try:
            info = os.lstat(full)
            if stat.S_ISLNK(info.st_mode):
                data = b"link " + os.fsencode(os.readlink(full))
            elif stat.S_ISREG(info.st_mode):
                with open(full, "rb") as handle:
                    executable = info.st_mode & stat.S_IXUSR
                    data = (b"exec " if executable else b"file ") + handle.read()
            else:
                data = b"other"  # a directory, say, which no plan slices
        except (FileNotFoundError, NotADirectoryError):
            prints[path] = None
            continue
        except OSError as exc:
            raise Error(Exit.INVALID, f"cannot read {path!r}: {exc}") from exc
        prints[path] = hashlib.sha256(data).hexdigest()
    return prints


def _object(
    value: object,
    where: str,
    required: Set[str],
    optional: Set[str],
) -> dict[str, object]:
    """Returns `value` as a JSON object, checked against its allowed keys.

    Args:
        value: The decoded JSON value.
        where: Where the value came from, for messages.
        required: The keys it must have.
        optional: The other keys it may have.

    Raises:
        Error: It isn't an object, lacks a required key, or has another key.
    """
    if not isinstance(value, dict):
        raise Error(Exit.INVALID, f"{where}: expected an object")
    obj = cast(dict[str, object], value)
    missing = sorted(set(required) - set(obj))
    if missing:
        raise Error(Exit.INVALID, f"{where}: missing key(s): {', '.join(missing)}")
    unknown = sorted(set(obj) - set(required) - set(optional))
    if unknown:
        raise Error(
            Exit.INVALID, f"{where}: unknown key(s): {', '.join(map(repr, unknown))}"
        )
    return obj


def _array(value: object, where: str) -> list[object]:
    if not isinstance(value, list) or not value:
        raise Error(Exit.INVALID, f"{where}: expected a non-empty array")
    return cast(list[object], value)


def _entry_json(entry: _Entry) -> dict[str, str] | None:
    return None if entry is None else {"mode": entry.mode, "blob": entry.blob}


def _entries_from_json(value: object, where: str) -> dict[RepoPath, _Entry]:
    """Returns the entries a record stores as {path: {"mode", "blob"} or null}.

    Args:
        value: The decoded JSON value.
        where: Where the value came from, for messages.

    Raises:
        Error: The value isn't in that shape.
    """
    if not isinstance(value, dict):
        raise Error(Exit.INVALID, f"{where}: expected an object")
    entries: dict[RepoPath, _Entry] = {}
    for path, raw in cast(dict[str, object], value).items():
        if raw is None:
            entries[RepoPath(path)] = None
        else:
            obj = _object(raw, f"{where}.{path}", {"mode", "blob"}, set())
            entries[RepoPath(path)] = Staged(
                _text(obj["mode"], where), _text(obj["blob"], where)
            )
    return entries


def save_record(path: str, record: Record) -> None:
    """Writes a plan record to `path` atomically, replacing any earlier one."""
    data = {
        "version": RECORD_VERSION,
        "base": record.base,
        "start": {
            file_path: _entry_json(entry) for file_path, entry in record.start.items()
        },
        "worktree": dict(record.worktree),
        "commits": [
            {
                "message": commit.message,
                "entries": {
                    file_path: _entry_json(entry)
                    for file_path, entry in commit.entries.items()
                },
            }
            for commit in record.commits
        ],
    }
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = f"{path}.{os.getpid()}.tmp"
    with open(tmp, "w", encoding="ascii") as handle:
        json.dump(data, handle, indent=1)
    os.replace(tmp, path)


def load_record(path: str) -> Record | None:
    """Reads the plan record at `path`.

    Args:
        path: The record file.

    Returns:
        The record, or None if there is none.

    Raises:
        Error: The record exists but can't be read or doesn't hold together;
            --abandon discards it.
    """
    try:
        with open(path, encoding="ascii") as handle:
            data: object = json.load(handle)
    except FileNotFoundError:
        return None
    except (OSError, ValueError) as exc:
        raise _bad_record(path, str(exc)) from exc
    try:
        return _parse_record(data)
    except Error as exc:
        raise _bad_record(path, exc.message) from exc


def _parse_record(data: object) -> Record:
    """Parses a plan record from its decoded JSON.

    Args:
        data: The record file's content, decoded from JSON.

    Returns:
        The record.

    Raises:
        Error: The content is not a well-formed record.
    """
    if not isinstance(data, dict):
        raise Error(Exit.INVALID, "record: expected an object")
    fields = cast(dict[str, object], data)
    version = fields.get("version")
    if version != RECORD_VERSION:  # before the keys, which another version changes
        raise Error(
            Exit.INVALID, f"version: expected {RECORD_VERSION}, got {version!r}"
        )
    keys = {"version", "base", "start", "worktree", "commits"}
    top = _object(fields, "record", keys, set())
    base = top["base"]
    if not (base is None or isinstance(base, str)):
        raise Error(Exit.INVALID, f"base: expected a commit id or null, got {base!r}")
    commits: list[PlannedCommit] = []
    for n, raw in enumerate(_array(top["commits"], "commits")):
        obj = _object(raw, f"commits[{n}]", {"message", "entries"}, set())
        commits.append(
            PlannedCommit(
                _text(obj["message"], "message"),
                _entries_from_json(obj["entries"], f"commits[{n}]"),
            )
        )
    start = _entries_from_json(top["start"], "start")
    worktree = _fingerprints_from_json(top["worktree"], "worktree")
    # Each part must list start's paths: reconcile, execute and preview look
    # each one up.
    if worktree.keys() != start.keys():
        raise Error(Exit.INVALID, "worktree doesn't list the same paths as start")
    for n, commit in enumerate(commits):
        if commit.entries.keys() != start.keys():
            raise Error(
                Exit.INVALID, f"commits[{n}] doesn't list the same paths as start"
            )
    return Record(base, start, worktree, tuple(commits))


def _fingerprints_from_json(value: object, where: str) -> dict[RepoPath, str | None]:
    """Returns the fingerprints a record stores as {path: text or null}.

    Args:
        value: The decoded JSON value.
        where: Where the value came from, for messages.

    Raises:
        Error: The value isn't in that shape.
    """
    if not isinstance(value, dict):
        raise Error(Exit.INVALID, f"{where}: expected an object")
    return {
        RepoPath(path): None if raw is None else _text(raw, f"{where}.{path}")
        for path, raw in cast(dict[str, object], value).items()
    }


def _bad_record(path: str, why: str) -> Error:
    return Error(
        Exit.CONFLICT,
        f"can't read the plan record {path!r} ({why}); rerun with --abandon",
    )


def prune_records(state_dir: str) -> None:
    """Deletes plan records older than RECORD_MAX_AGE.

    By then git may have pruned the blobs they name.

    Args:
        state_dir: The directory that holds the records.
    """
    try:
        names = os.listdir(state_dir)
    except FileNotFoundError:
        return
    cutoff = time.time() - RECORD_MAX_AGE
    for name in names:
        full = os.path.join(state_dir, name)
        try:
            if name.endswith(".json") and os.path.getmtime(full) < cutoff:
                os.unlink(full)
        except OSError:
            pass


# === PLANS ===


@dataclasses.dataclass(frozen=True)
class FileStep:
    """One file's part of a planned commit.

    Attributes:
        path: The file.
        rules: The rules that pick its changes.
    """

    path: RepoPath
    rules: tuple[Rule, ...]


@dataclasses.dataclass(frozen=True)
class CommitSpec:
    """One commit of a plan file, before its selectors are resolved.

    Attributes:
        message: The commit message.
        steps: What the commit takes from each file.
    """

    message: str
    steps: tuple[FileStep, ...]


@dataclasses.dataclass(frozen=True)
class Plan:
    """A plan file: commits to make, in order.

    Attributes:
        commits: The commits.
    """

    commits: tuple[CommitSpec, ...]

    def key(self) -> str:
        """Returns an id for the plan's content, ignoring notes and formatting.

        Selectors count by meaning, not spelling: {"add": "x"} and
        {"add": "x", "follow": 0} give the same id. Their order still counts.
        The record format's version counts too, so a record an older version
        wrote is never looked up; pruning deletes it.
        """
        canonical = [
            {
                "message": commit.message,
                "files": [
                    {
                        "path": step.path,
                        "select": [selector_spec(rule.selector) for rule in step.rules],
                    }
                    for step in commit.steps
                ],
            }
            for commit in self.commits
        ]
        text = json.dumps(
            {"version": RECORD_VERSION, "commits": canonical}, sort_keys=True
        )
        return hashlib.sha256(text.encode("ascii")).hexdigest()


def load_plan(repo: Repo, source: str) -> Plan:
    """Reads and checks a plan file.

    Args:
        repo: The repository, which resolves the plan's paths.
        source: The plan file, or "-" for standard input.

    Returns:
        The plan.

    Raises:
        Error: The file can't be read or isn't a valid plan.
    """
    try:
        data: object = json.loads(read_input(source))
    except ValueError as exc:
        raise Error(Exit.INVALID, f"{source!r}: invalid JSON: {exc}") from exc
    top = _object(data, repr(source), {"commits"}, {"note"})
    commits = _array(top["commits"], f'{source!r}: "commits"')
    return Plan(
        tuple(
            _parse_commit(repo, value, f"commits[{n}]")
            for n, value in enumerate(commits)
        )
    )


def _parse_commit(repo: Repo, value: object, where: str) -> CommitSpec:
    """Parses one commit of a plan file.

    Args:
        repo: The repository, which resolves the commit's paths.
        value: The commit's JSON object.
        where: Where the commit sits in the plan, for messages.

    Returns:
        The commit.

    Raises:
        Error: The commit isn't valid, or it lists a file twice.
    """
    fields = _object(value, where, {"message", "files"}, {"note"})
    message = _text(fields["message"], f"{where}.message")
    steps: list[FileStep] = []
    seen: set[RepoPath] = set()
    for n, step_value in enumerate(_array(fields["files"], f"{where}.files")):
        step_where = f"{where}.files[{n}]"
        step = _parse_file_step(repo, step_value, step_where)
        if step.path in seen:
            raise Error(
                Exit.INVALID,
                f"{step_where}.path: {step.path!r} is listed twice in this commit",
            )
        seen.add(step.path)
        steps.append(step)
    return CommitSpec(message, tuple(steps))


def _parse_file_step(repo: Repo, value: object, where: str) -> FileStep:
    """Parses one file's part of a plan commit.

    Args:
        repo: The repository, which resolves the file's path.
        value: The file's JSON object.
        where: Where the file sits in the plan, for messages.

    Returns:
        The file step.

    Raises:
        Error: The file's path or a selector isn't valid.
    """
    fields = _object(value, where, {"path", "select"}, {"note"})
    path = repo.repo_path(_text(fields["path"], f"{where}.path"))
    rules: list[Rule] = []
    for n, raw in enumerate(_array(fields["select"], f"{where}.select")):
        rule_where = f"{where}.select[{n}]"
        rules.append(parse_selector(raw, rule_where, f"{rule_where} {json.dumps(raw)}"))
    return FileStep(path, tuple(rules))


def compute_record(repo: Repo, plan: Plan) -> tuple[Record, dict[RepoPath, int]]:
    """Works out what each commit of a plan should contain.

    Every selector is resolved against the diffs as they stand now, so 'show'
    numbers hold for every commit.

    Args:
        repo: The repository, which stores each commit's new content.
        plan: The plan.

    Returns:
        A tuple (record, left): the plan's record, and how many change lines no
        commit takes, per path.

    Raises:
        Error: A file can't be sliced, a selector matches nothing, or two
            commits take the same change.
    """
    paths: list[RepoPath] = []
    for commit in plan.commits:
        for step in commit.steps:
            if step.path not in paths:
                paths.append(step.path)
    # Before the diffs: a file that changes in between then leaves a record that
    # looks stale, not one that looks current.
    worktree = worktree_fingerprints(repo, paths)
    diffs = {path: repo.read_diff(path, BaseSource.HEAD) for path in paths}
    picks: dict[RepoPath, list[tuple[int, Selection]]] = {path: [] for path in paths}
    total = len(plan.commits)
    for index, commit in enumerate(plan.commits):
        for step in commit.steps:
            patch = diffs[step.path].patch
            selection, unmatched = select(patch, step.rules, step.path)
            if unmatched:
                raise Error(
                    Exit.NOTHING_SELECTED,
                    f"commit {index + 1}/{total} ({commit.message!r}): "
                    + unmatched_message(step.path, unmatched),
                )
            picks[step.path].append((index, selection))
    claims = {path: divide(path, diffs[path].patch, picks[path]) for path in paths}
    commits: list[PlannedCommit] = []
    entries = {path: diffs[path].base for path in paths}
    for index, commit in enumerate(plan.commits):
        before, entries = entries, dict(entries)
        for step in commit.steps:
            path = step.path
            entries[path] = entry_after(
                repo,
                diffs[path],
                claims[path].taken(index),
                claims[path].file_taken(index),
            )
        # Every commit claims a change no earlier commit has, so it changes
        # something; nothing below depends on this.
        assert entries != before, f"commit {index + 1}/{total} would change nothing"
        commits.append(PlannedCommit(commit.message, entries))
    left = {
        path: len(diffs[path].patch.changes()) - len(claims[path].lines)
        for path in paths
    }
    start = {path: diffs[path].base for path in paths}
    return Record(repo.head(), start, worktree, tuple(commits)), left


def commits_landed(repo: Repo, record: Record) -> int | None:
    """Returns how many of a record's commits sit directly under HEAD.

    It reads history itself, so a crash between steps can't leave stale
    bookkeeping behind. None means the record is stale: its plan finished and
    other commits followed, or its base left recent history. The caller then
    plans afresh, so the same command run later in a new situation does new
    work instead of nothing.

    Args:
        repo: The repository.
        record: The plan's record.

    Raises:
        Error: Some of the record's commits landed, and then HEAD moved or
            they were rewritten.
    """
    total = len(record.commits)
    limit = total + 1 + HISTORY_LOOKBACK
    chain = repo.first_parents(limit)  # HEAD first
    if record.base is None:
        below = len(chain) if len(chain) < limit else -1  # just under the root commit
    else:
        below = chain.index(record.base) if record.base in chain else -1
    if below < 0:
        return None
    done = 0
    while (
        done < total
        and below - done - 1 >= 0
        and repo.tree_entries(chain[below - done - 1], record.paths)
        == record.state(done + 1)
    ):
        done += 1
    if done == below:
        return done
    if done == total:
        return None
    raise Error(
        Exit.CONFLICT,
        f"history no longer matches this plan's record: {done} of its {total} commit(s) "
        "landed and then HEAD moved or commits were rewritten; rerun with --abandon "
        "to discard the record and re-plan",
    )


@dataclasses.dataclass(frozen=True)
class Resume:
    """A plan's record still holds: carry on after the commits that landed.

    Attributes:
        record: The record.
        done: How many of its commits have landed.
    """

    record: Record
    done: int


@dataclasses.dataclass(frozen=True)
class Stale:
    """A plan's record no longer holds: discard it and plan afresh.

    Attributes:
        record: The record.
        why: Why it no longer holds, for the note that reports it.
    """

    record: Record
    why: str


def reconcile(repo: Repo, path: str) -> Resume | Stale | None:
    """Returns where a plan stands, judging its record by history and files.

    A record holds while HEAD sits on its base or on some of its commits, and
    the working tree is the one it was planned from. A tree that changed
    before any commit landed, or after all of them did, makes the record stale,
    so a fixed file is planned afresh and a finished plan's command does new
    work. Between those, landed commits already used some of the plan's
    selectors, so it isn't clear what the rest should now take.

    Args:
        repo: The repository.
        path: The record file.

    Returns:
        Resume to carry on, Stale to plan afresh, or None when there is no
        record.

    Raises:
        Error: The record can't be read, history no longer matches it, or the
            working tree changed after some but not all of its commits landed.
    """
    record = load_record(path)
    if record is None:
        return None
    done = commits_landed(repo, record)
    if done is None:
        return Stale(record, "history has moved on since")
    if worktree_fingerprints(repo, record.paths) == record.worktree:
        return Resume(record, done)
    total = len(record.commits)
    if done in (0, total):
        return Stale(record, "the working tree has changed since")
    raise Error(
        Exit.CONFLICT,
        f"the working tree changed after {done} of this plan's {total} commit(s) "
        "landed, so its record no longer fits; rerun with --abandon and plan "
        "what's left afresh",
    )


def left_staged(repo: Repo, record: Record) -> list[RepoPath]:
    """Returns the paths a killed run of a plan left staged, if any.

    A run killed between staging a commit and committing it leaves that
    commit's entries in the index. They count only when the index holds
    exactly one of the record's states, so changes staged by hand don't.

    Args:
        repo: The repository.
        record: The plan's record.
    """
    staged = repo.staged_paths()
    if not staged or not set(staged) <= set(record.paths):
        return []
    index = repo.index_entries(record.paths)
    commits = range(1, len(record.commits) + 1)
    return staged if any(index == record.state(n) for n in commits) else []


def retire(repo: Repo, path: str, record: Record | None) -> None:
    """Deletes a plan's record, first unstaging what a killed run left staged.

    Args:
        repo: The repository.
        path: The record file.
        record: The record, or None when it can't be read.
    """
    leftover = [] if record is None else left_staged(repo, record)
    if leftover:
        repo.install(repo.tree_entries(repo.head(), leftover))
        say(
            f"note: unstaged {', '.join(map(repr, leftover))}, which an "
            "interrupted run left staged"
        )
    with contextlib.suppress(FileNotFoundError):
        os.unlink(path)


def execute(repo: Repo, record: Record, done: int) -> None:
    """Makes a plan's commits after the first `done`.

    Each commit installs its entries in the index and commits them; if the
    commit fails, the index goes back to how it was. An index that holds
    exactly a commit's entries already, as a run killed before committing
    leaves it, is committed as it is.

    Args:
        repo: The repository.
        record: The plan's record.
        done: How many of its commits have landed already.

    Raises:
        Error: The index holds other staged changes, a commit fails, or a hook
            changes what a commit contains.
    """
    total = len(record.commits)
    if done == total:
        say(f"plan already complete: {total} commit(s)")
        return
    if done:
        say(f"resuming at commit {done + 1}/{total}")
    for index in range(done, total):
        message = record.commits[index].message
        where = f"commit {index + 1}/{total} ({message!r})"
        before, after = record.state(index), record.state(index + 1)
        changed = {
            path: after[path] for path in record.paths if before[path] != after[path]
        }
        staged = set(repo.staged_paths())
        if not staged:
            repo.install(changed)
        elif staged != set(changed) or repo.index_entries(list(changed)) != changed:
            raise Error(
                Exit.CONFLICT,
                f"{where}: the index holds staged changes that aren't this commit's "
                f"({', '.join(map(repr, sorted(staged)))}); commit or unstage them, then rerun",
            )
        result = repo.commit(message)
        if result.returncode != 0:
            repo.install({path: before[path] for path in changed})
            raise Error(
                Exit.GIT,
                f"{where} failed, so the index is back as it was; {index} of {total} commit(s) "
                f"landed:\n{decode(result.stderr).strip() or decode(result.stdout).strip()}\n"
                "Fix the cause and rerun to retry. If the fix edits the plan's files, "
                "the rerun plans afresh, or once commits have landed, asks you to "
                "--abandon and re-plan the rest.",
            )
        if repo.tree_entries(repo.head(), list(changed)) != changed:
            raise Error(
                Exit.CONFLICT,
                f"{where} landed with content the plan didn't expect (did a hook change "
                "files?); rerun with --abandon and re-plan what's left",
            )
        summary = decode(result.stdout).strip().splitlines()
        say(f"[{index + 1}/{total}] {summary[0] if summary else message}")
    say(f"plan complete: {total} commit(s)")


def preview(
    repo: Repo,
    record: Record,
    first: int,
    left: Mapping[RepoPath, int],
) -> None:
    """Prints each commit's diff from commit `first` on, then the leftovers.

    Args:
        repo: The repository.
        record: The plan's record.
        first: The index of the first commit to show.
        left: How many change lines no commit takes, per path.
    """
    total = len(record.commits)
    parts: list[str] = []
    for index in range(first, total):
        before, after = record.state(index), record.state(index + 1)
        parts.append(f"# commit {index + 1}/{total}: {record.commits[index].message}\n")
        for path in record.paths:
            if before[path] != after[path]:
                parts.append(repo.show_change(path, before[path], after[path]))
    leftovers = [
        f"{path!r} ({count} change line(s))" for path, count in left.items() if count
    ]
    if leftovers:
        parts.append(f"# left unstaged: {', '.join(leftovers)}\n")
    emit("".join(parts))


def require_clean_index(repo: Repo, advice: str) -> None:
    """Fails unless the index matches HEAD.

    Args:
        repo: The repository.
        advice: What to tell the user when the index holds staged changes.

    Raises:
        Error: The index holds staged changes; the message ends with `advice`.
    """
    staged = repo.staged_paths()
    if staged:
        raise Error(
            Exit.CONFLICT,
            f"the index already has staged changes ({', '.join(map(repr, staged))}); {advice}",
        )


def run_plan(
    repo: Repo,
    plan: Plan,
    *,
    dry_run: bool,
    abandon: bool,
    advice: str,
) -> None:
    """Runs, previews or abandons a plan, resuming where its record stopped.

    Args:
        repo: The repository.
        plan: The plan.
        dry_run: Whether to print each commit's diff instead of committing.
        abandon: Whether to discard the plan's record instead.
        advice: What to tell the user when staged changes are in the way.

    Raises:
        Error: The plan can't start, or a commit fails.
    """
    record_path = os.path.join(repo.state_dir, f"{plan.key()}.json")
    if abandon:
        with repo_lock(repo):
            if not os.path.exists(record_path):
                say("this plan has no record")
                return
            try:
                readable = load_record(record_path)
            except Error:
                readable = None  # nothing to unstage by; just delete it
            retire(repo, record_path, readable)
            say("discarded this plan's record")
        return
    if dry_run:
        outcome = reconcile(repo, record_path)
        if isinstance(outcome, Resume):
            done = outcome.done
            say(f"# {done} of {len(outcome.record.commits)} commit(s) already landed")
            preview(repo, outcome.record, done, {})
        else:
            require_clean_index(repo, advice)
            record, left = compute_record(repo, plan)
            preview(repo, record, 0, left)
        return
    with repo_lock(repo):
        prune_records(repo.state_dir)
        outcome = reconcile(repo, record_path)
        left: dict[RepoPath, int] = {}
        if isinstance(outcome, Resume):
            record, done = outcome.record, outcome.done
        else:
            if outcome is not None:
                retire(repo, record_path, outcome.record)
                say(f"note: discarded an old record of this plan; {outcome.why}")
            require_clean_index(repo, advice)
            record, left = compute_record(repo, plan)
            save_record(record_path, record)
            done = 0
        execute(repo, record, done)
        leftovers = [
            f"{path!r} ({count} change line(s))"
            for path, count in left.items()
            if count
        ]
        if leftovers:
            say(f"left unstaged: {', '.join(leftovers)}")


# === COMMANDS ===


def say(message: str) -> None:
    """Prints a message for the user on standard error."""
    print(message, file=sys.stderr)


def emit(text: str) -> None:
    """Writes text to standard output, byte for byte."""
    sys.stdout.buffer.write(encode(text))
    sys.stdout.buffer.flush()


def read_input(path: str) -> str:
    """Returns the content of a file, or of standard input for "-".

    Args:
        path: The file, or "-" for standard input.

    Raises:
        Error: The file can't be read.
    """
    if path == "-":
        return decode(sys.stdin.buffer.read())
    try:
        with open(path, "rb") as handle:
            return decode(handle.read())
    except OSError as exc:
        raise Error(Exit.INVALID, f"cannot read {path!r}: {exc}") from exc


def write_output(path: str, text: str) -> None:
    """Writes text to a file, or to standard output for "-".

    Args:
        path: The file, or "-" for standard output.
        text: What to write.

    Raises:
        Error: The file can't be written.
    """
    if path == "-":
        emit(text)
        return
    try:
        with open(path, "wb") as handle:
            handle.write(encode(text))
    except OSError as exc:
        raise Error(Exit.INVALID, f"cannot write {path!r}: {exc}") from exc


def cmd_show(repo: Repo, path: RepoPath) -> None:
    """Prints a file's unstaged diff with hunk and working-file line numbers.

    Args:
        repo: The repository.
        path: The file.

    Raises:
        Error: The file can't be sliced.
    """
    diff = repo.read_diff(path, BaseSource.INDEX)
    patch = diff.patch
    out = [
        (
            f"{path}: {patch.change.value}, {len(patch.hunks)} hunk(s), "
            f"{len(patch.changes())} change line(s)"
        )
    ]
    new_mode, base = patch.new_mode, diff.base
    if new_mode is not None and base is not None and new_mode != base.mode:
        out.append(f"mode {base.mode} -> {new_mode} (goes with the first slice)")
    for n, hunk in enumerate(patch.hunks, 1):
        positions = [line.pos for line in hunk.lines]
        out.append(
            f"[hunk {n}] lines {min(positions)}-{max(positions)} @@{hunk.section}"
        )
        for line in hunk.lines:
            note = "" if line.eol else "  (no newline at end of file)"
            out.append(
                f"{line.pos:>6} {line.kind.value} {line.text.replace(chr(13), '^M')}{note}"
            )
    emit("\n".join(out) + "\n")


def cmd_stage(
    repo: Repo,
    path: RepoPath,
    rules: Sequence[Rule],
    message: str | None,
    dry_run: bool,
) -> None:
    """Stages a file's selected change lines, and commits them given a message.

    With a message, it runs as a one-commit plan, so a failed commit resumes.

    Args:
        repo: The repository.
        path: The file.
        rules: The selectors.
        message: The commit message, or None to stage only.
        dry_run: Whether to print the change instead.

    Raises:
        Error: The file can't be sliced, a selector matches nothing, or the
            index or the commit is in the way.
    """
    if message is not None:
        plan = Plan((CommitSpec(message, (FileStep(path, tuple(rules)),)),))
        advice = "commit or unstage them first, or stage without -m"
        run_plan(repo, plan, dry_run=dry_run, abandon=False, advice=advice)
        return
    if dry_run:
        _stage(repo, path, rules, dry_run=True)
        return
    with repo_lock(repo):
        _stage(repo, path, rules, dry_run=False)


def _stage(repo: Repo, path: RepoPath, rules: Sequence[Rule], *, dry_run: bool) -> None:
    """Stages the selected change lines of a file on top of what is staged.

    Args:
        repo: The repository.
        path: The file.
        rules: The selectors.
        dry_run: Whether to print the change instead.

    Raises:
        Error: The file can't be sliced, a selector matches nothing, or the
            index entry changed while this ran.
    """
    diff = repo.read_diff(path, BaseSource.INDEX)
    selection, unmatched = select(diff.patch, rules, path)
    if unmatched:
        raise Error(Exit.NOTHING_SELECTED, _unmatched_in_stage(repo, path, unmatched))
    claims = divide(path, diff.patch, [(0, selection)])
    taken = claims.taken(0)
    entry = entry_after(repo, diff, taken, claims.file_taken(0))
    total = len(diff.patch.changes())
    counts = f"{len(taken)} of {total} change line(s) from {path!r}" + implied_note(
        claims.implied()
    )
    base = diff.base
    if base is not None and entry is not None and base.mode != entry.mode:
        # The first slice carries the mode change, which no line selector names.
        counts += f" (and its mode, {base.mode} -> {entry.mode})"
    if dry_run:
        emit(repo.show_change(path, diff.base, entry))
        say(f"would stage {counts}")
        return
    if repo.index_entries([path])[path] != diff.base:
        raise Error(
            Exit.CONFLICT, f"the index entry for {path!r} changed while this ran; rerun"
        )
    repo.install({path: entry})
    say(f"staged {counts}")


def _unmatched_in_stage(repo: Repo, path: RepoPath, rules: Sequence[Rule]) -> str:
    """Returns the unmatched-rule message, noting matches already staged."""
    message = unmatched_message(path, rules)
    staged = repo.git(
        "--literal-pathspecs", "diff", "--cached", *DIFF_FLAGS, "--", path
    ).stdout
    if staged:
        try:
            patch = parse_patch(decode(staged))
            if any(match_rule(patch, rule, path) for rule in rules):
                # ':/' makes the path relative to the top, so it works from any
                # directory the user runs it in.
                message += f"\n(lines it matches are already staged; see: git diff --cached -- {shlex.quote(':/' + path)})"
        except Error:
            pass
    return message


def cmd_slice(source: str, target: str, check: str, rules: Sequence[Rule]) -> None:
    """Cuts a patch file down to the selected change lines.

    Args:
        source: The patch file, or "-" for standard input.
        target: The output file, or "-" for standard output.
        check: What 'git apply --check' checks the result against: "index",
            "worktree" or "none".
        rules: The selectors.

    Raises:
        Error: The patch can't be sliced, a selector matches nothing, or git
            rejects the result.
    """
    patch = parse_patch(read_input(source))
    label = "<stdin>" if source == "-" else source
    if patch.binary:
        raise Error(Exit.INVALID, f"{label!r} is a binary patch, which can't be sliced")
    selection, unmatched = select(patch, rules, label)
    if unmatched:
        raise Error(Exit.NOTHING_SELECTED, unmatched_message(label, unmatched))
    claims = divide(label, patch, [(0, selection)])
    taken = claims.taken(0)
    text, kept = render_slice(patch, taken)
    zero = zero_context(patch)
    if check != "none" and target == "-":
        validate_slice(text, check, zero)  # before a pipe consumes it
    write_output(target, text)
    if check != "none" and target != "-":
        validate_slice(text, check, zero)  # the file stays for debugging
    say(
        f"kept {len(taken)} of {len(patch.changes())} change line(s) "
        f"({kept} of {len(patch.hunks)} hunk(s))" + implied_note(claims.implied())
    )


def zero_context(patch: Patch) -> bool:
    """Returns whether to check a slice of `patch` as a diff made with -U0.

    A -U0 diff has no context lines, so a diff without a single one counts,
    even one whose only hunk starts at line 1. Made with context, such a diff
    is a whole-file rewrite, and checking it as -U0 only stops git requiring
    its hunk to start and end the file. A diff with some context counts when a
    hunk lacks it where a diff made with context can't: at the hunk's start
    past line 1, or at its end in any hunk but the last.

    Args:
        patch: The diff the slice comes from.
    """
    has_context = any(
        any(line.kind is Kind.CTX for line in hunk.lines) for hunk in patch.hunks
    )
    if not has_context:
        return True
    last = len(patch.hunks) - 1
    for n, hunk in enumerate(patch.hunks):
        if hunk.lines and hunk.lines[0].kind is not Kind.CTX and hunk.first_old > 1:
            return True
        if hunk.lines and hunk.lines[-1].kind is not Kind.CTX and n < last:
            return True
    return False


def validate_slice(text: str, target: str, zero_context: bool) -> None:
    """Checks that git would apply a slice.

    Runs from the repository root, because 'git apply' skips paths outside the
    current directory and still succeeds. --unidiff-zero, which also stops git
    requiring a hunk without trailing context to match at the end of the file,
    is only for -U0 diffs.

    Args:
        text: The slice.
        target: What to check against: "index" or "worktree".
        zero_context: Whether the slice comes from a diff made with -U0.

    Raises:
        Error: Git rejects the slice.
    """
    args = ["apply", "--check", "--whitespace=nowarn", "-"]
    if zero_context:
        args.insert(2, "--unidiff-zero")
    if target == "index":
        args.insert(2, "--cached")
    top = run_git(["rev-parse", "--show-toplevel"])
    cwd = decode(top.stdout).strip() if top.returncode == 0 else None
    result = run_git(args, cwd=cwd, stdin=encode(text))
    if result.returncode != 0:
        where = "index" if target == "index" else "working tree"
        raise Error(
            Exit.GIT,
            f"git apply --check rejected the slice against the {where}:\n"
            + decode(result.stderr).strip(),
        )


# === COMMAND LINE ===


class RawSelector:
    """A selector as typed on the command line, before parse_selector checks it.

    Attributes:
        spec: The selector object, with any modifiers that follow it.
        origin: How the user typed it, for messages.
    """

    def __init__(self, key: str, value: object, origin: str) -> None:
        self.spec: dict[str, object] = {key: value}
        self.origin = origin


def _raw_selectors(namespace: argparse.Namespace) -> list[RawSelector]:
    """Returns the selectors argparse has collected so far, in order."""
    found: list[RawSelector] | None = namespace.selectors
    return [] if found is None else found


class SelectorAction(argparse.Action):
    """An argparse action that collects selector flags in command-line order."""

    def __call__(
        self,
        parser: argparse.ArgumentParser,
        namespace: argparse.Namespace,
        values: str | Sequence[Any] | None,
        option_string: str | None = None,
    ) -> None:
        """Adds the flag's selector to the namespace's list of selectors."""
        del parser  # Unused.
        raws = _raw_selectors(namespace)
        key = cast(str, self.const)
        flag = f"--{key}" if option_string is None else option_string
        if isinstance(values, str):
            raws.append(RawSelector(key, values, f"{flag} {shlex.quote(values)}"))
        else:
            raws.append(RawSelector(key, True, flag))
        namespace.selectors = raws


class ModifierAction(argparse.Action):
    """An argparse action for the --follow and --block modifiers.

    Each one modifies the selector flag before it.
    """

    def __call__(
        self,
        parser: argparse.ArgumentParser,
        namespace: argparse.Namespace,
        values: str | Sequence[Any] | None,
        option_string: str | None = None,
    ) -> None:
        """Adds the modifier to the last selector; with none, a usage error."""
        raws = _raw_selectors(namespace)
        flag = f"--{self.dest}" if option_string is None else option_string
        if not raws:
            parser.error(f"{flag} must come after the selector it modifies")
        last = raws[-1]
        if self.nargs == 0:
            last.spec[self.dest] = True
            last.origin += f" {flag}"
        else:
            last.spec[self.dest] = values
            last.origin += f" {flag} {values}"


class SnapshotOnlyAction(argparse.Action):
    """An argparse action that refuses a selector which needs one fixed diff."""

    def __call__(
        self,
        parser: argparse.ArgumentParser,
        namespace: argparse.Namespace,
        values: str | Sequence[Any] | None,
        option_string: str | None = None,
    ) -> None:
        """Fails with a usage error that names what to give instead."""
        del namespace, values  # Unused.
        parser.error(
            f"{option_string} counts the hunks of one diff, and each stage "
            "renumbers the hunks left; give the range in show's hunk header "
            "to --lines, or use a plan"
        )


def add_selector_options(parser: argparse.ArgumentParser, *, snapshot: bool) -> None:
    """Adds the selector flags and their modifiers to a subcommand's parser.

    Args:
        parser: The subcommand's parser.
        snapshot: Whether the subcommand reads every selector against one diff
            that doesn't change, as slice does. Without one, a selector that
            needs it is a usage error.
    """
    parser.set_defaults(snapshot=snapshot)
    group = parser.add_argument_group(
        "selectors (repeatable; see the description above)"
    )
    for kind in SELECTOR_KINDS:
        takes_value: dict[str, Any] = (
            {"nargs": 0} if kind.metavar is None else {"metavar": kind.metavar}
        )
        if kind.needs_snapshot and not snapshot:
            group.add_argument(
                f"--{kind.key}",
                action=SnapshotOnlyAction,
                help=argparse.SUPPRESS,
                **takes_value,
            )
            continue
        group.add_argument(
            f"--{kind.key}",
            action=SelectorAction,
            const=kind.key,
            dest="selectors",
            help=kind.help,
            **takes_value,
        )
    group.add_argument(
        "--follow",
        action=ModifierAction,
        dest="follow",
        type=int,
        metavar="N",
        default=argparse.SUPPRESS,
        help="also take the next N same-sign change lines",
    )
    group.add_argument(
        "--block",
        action=ModifierAction,
        dest="block",
        nargs=0,
        default=argparse.SUPPRESS,
        help="widen to whole runs of adjacent change lines",
    )


def build_parser() -> argparse.ArgumentParser:
    """Returns the command-line parser."""
    parser = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
        allow_abbrev=False,
    )
    sub = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")
    show = sub.add_parser(
        "show",
        help="print a file's diff with hunk and line numbers",
        allow_abbrev=False,
    )
    show.add_argument("path", help="file whose unstaged changes to show")
    stage = sub.add_parser(
        "stage", help="stage (or commit) selected lines of a file", allow_abbrev=False
    )
    stage.add_argument("path", help="file whose unstaged changes to slice")
    stage.add_argument(
        "-m", "--message", help="also commit the slice with this message"
    )
    stage.add_argument(
        "--dry-run", action="store_true", help="print the change instead of staging it"
    )
    add_selector_options(stage, snapshot=False)
    plan = sub.add_parser("plan", help="run a JSON commit plan", allow_abbrev=False)
    plan.add_argument("plan_file", help="JSON plan file, '-' for stdin")
    plan.add_argument(
        "--dry-run", action="store_true", help="print every commit's diff instead"
    )
    plan.add_argument(
        "--abandon", action="store_true", help="discard the plan's progress record"
    )
    slice_ = sub.add_parser(
        "slice", help="cut a patch file down to selected lines", allow_abbrev=False
    )
    slice_.add_argument("in_patch", help="input patch, '-' for stdin")
    slice_.add_argument("out_patch", help="output patch, '-' for stdout")
    slice_.add_argument(
        "--check",
        choices=("index", "worktree", "none"),
        default="index",
        help="what 'git apply --check' validates the slice against (default: index)",
    )
    add_selector_options(slice_, snapshot=True)
    return parser


def cli_rules(
    parser: argparse.ArgumentParser,
    namespace: argparse.Namespace,
) -> tuple[Rule, ...]:
    """Returns the rules that the command line's selector flags describe.

    A missing or invalid selector is a usage error, which exits through
    parser.error.

    Args:
        parser: The command-line parser, for usage errors.
        namespace: The parsed command line.
    """
    raws = _raw_selectors(namespace)
    if not raws:
        snapshot: bool = namespace.snapshot
        flags = [
            f"--{kind.key}"
            for kind in SELECTOR_KINDS
            if snapshot or not kind.needs_snapshot
        ]
        parser.error(
            f"give at least one selector: {', '.join(flags[:-1])} or {flags[-1]}"
        )
    try:
        return tuple(parse_selector(raw.spec, raw.origin, raw.origin) for raw in raws)
    except Error as exc:
        parser.error(exc.message)


def _dispatch(parser: argparse.ArgumentParser, args: argparse.Namespace) -> None:
    """Runs the command that `args` names.

    Args:
        parser: The parser that produced `args`, for usage errors.
        args: The parsed command line.

    Raises:
        Error: The command fails in a way the user can fix.
    """
    command = cast(str, args.command)
    if command == "slice":
        cmd_slice(args.in_patch, args.out_patch, args.check, cli_rules(parser, args))
        return
    rules = cli_rules(parser, args) if command == "stage" else ()
    repo = Repo.discover()
    if command == "show":
        cmd_show(repo, repo.repo_path(args.path))
    elif command == "stage":
        cmd_stage(repo, repo.repo_path(args.path), rules, args.message, args.dry_run)
    else:
        advice = "commit or unstage them before running a plan"
        run_plan(
            repo,
            load_plan(repo, args.plan_file),
            dry_run=args.dry_run,
            abandon=args.abandon,
            advice=advice,
        )


def main(argv: Sequence[str] | None = None) -> None:
    """Runs the command line; a failure the user can fix exits with its code.

    Args:
        argv: The arguments; sys.argv[1:] if None.
    """
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        _dispatch(parser, args)
    except Error as exc:
        say(exc.message)
        sys.exit(int(exc.code))


if __name__ == "__main__":
    main()
