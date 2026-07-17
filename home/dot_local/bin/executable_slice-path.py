#!/usr/bin/env python3
"""Slice a single-file git diff, keeping only chosen +/- change lines.

Commands:
  slice IN OUT   read a patch file ('-' = stdin), write the sliced patch
                 ('-' = stdout); validated with 'git apply --check' against
                 the working tree unless --no-check is given
  stage PATH     diff PATH's unstaged changes, slice them, validate against
                 the index, and 'git apply --cached' the result; -m commits
  plan FILE      execute a JSON commit plan: per commit entry, slice and
                 stage every listed file (all-or-nothing), then commit

Plan file format (JSON):
  {"commits": [{"message": "extract helper", "files": [
      {"path": "src/api.py",
       "select": [{"prefix": "+def helper", "follow": 50}]}]}]}
A selector needs exactly one of "prefix" (literal text matched at the start
of the change line, +/- sign included, escaped internally) or "regex"
(re.search, same semantics as -s). "follow" defaults to 0; "note" keys are
allowed anywhere for documentation.

A +/- change line is selected when any selector matches it (against the full
line including its +/- prefix; anchor regexes with ^ to pin them to the
prefix). The next "follow" consecutive same-sign change lines are selected
with it; a matching line always opens its own follow window, even when it
was already selected as a follower of an earlier match.

Unselected '-' lines become context; unselected '+' lines are dropped; hunks
left with no selected changes are dropped entirely. Kept '+' lines stay in
hunk order, so a kept addition is emitted after unselected '-' lines of the
same change block and lands below the lines it originally replaced.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from dataclasses import dataclass, field

HUNK_RE = re.compile(r"@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@(.*)")
NO_NEWLINE = "\\"  # prefix of '\ No newline at end of file' markers


class PatchError(Exception):
    """The input diff cannot be parsed or sliced as requested."""


class PlanError(Exception):
    """The plan file is malformed or fails validation."""


@dataclass
class Spec:
    """One selection rule: pattern plus how many following same-sign lines to keep."""

    pattern: re.Pattern[str]
    follow: int


@dataclass
class Hunk:
    old_start: int
    old_count: int
    new_start: int
    new_count: int
    trail: str
    lines: list[str] = field(default_factory=list)


@dataclass
class RebuiltHunk:
    header: str
    lines: list[str]
    delta: int  # net line-count change this hunk applies to the file


@dataclass
class SliceResult:
    text: str  # complete output patch ('' when the input had no header or hunks)
    kept: int
    total: int


@dataclass
class PlanFile:
    path: str
    specs: list[Spec]


@dataclass
class PlanCommit:
    message: str
    files: list[PlanFile]


@dataclass
class Plan:
    commits: list[PlanCommit]


def parse_patch(text: str) -> tuple[list[str], list[Hunk]]:
    """Split a single-file unified diff into header lines and validated hunks."""
    src = text.splitlines()
    header: list[str] = []
    pos = 0
    while pos < len(src) and not src[pos].startswith("@@"):
        header.append(src[pos])
        pos += 1

    hunks: list[Hunk] = []
    while pos < len(src):
        m = HUNK_RE.match(src[pos])
        if not m:
            raise PatchError(f"unsupported hunk header (combined diff?): {src[pos]!r}")
        hunk = Hunk(
            old_start=int(m.group(1)),
            old_count=int(m.group(2) or "1"),
            new_start=int(m.group(3)),
            new_count=int(m.group(4) or "1"),
            trail=m.group(5),
        )
        pos += 1
        old_left, new_left = hunk.old_count, hunk.new_count
        while pos < len(src) and (
            old_left > 0 or new_left > 0 or src[pos].startswith(NO_NEWLINE)
        ):
            line = src[pos]
            if line.startswith("+"):
                new_left -= 1
            elif line.startswith("-"):
                old_left -= 1
            elif not line.startswith(NO_NEWLINE):  # context; '' tolerated
                old_left -= 1
                new_left -= 1
            if old_left < 0 or new_left < 0:
                raise PatchError(f"hunk body exceeds its declared counts at: {line!r}")
            hunk.lines.append(line)
            pos += 1
        if old_left > 0 or new_left > 0:
            raise PatchError("truncated hunk body (patch cut short?)")
        hunks.append(hunk)
        if pos < len(src) and not src[pos].startswith("@@"):
            raise PatchError(
                f"unexpected content after hunk (multi-file patch?): {src[pos]!r}"
            )
    return header, hunks


def select_changes(lines: list[str], specs: list[Spec]) -> list[bool]:
    """Mark +/- lines matching any spec, plus each match's follow window."""
    selected = [False] * len(lines)
    for idx, line in enumerate(lines):
        if not line or line[0] not in "+-":
            continue
        for spec in specs:
            if spec.pattern.search(line):
                selected[idx] = True
                sign = line[0]
                pos, left = idx + 1, spec.follow
                while left > 0 and pos < len(lines) and lines[pos].startswith(sign):
                    selected[pos] = True
                    pos += 1
                    left -= 1
                break
    return selected


def rebuild_hunk(hunk: Hunk, selected: list[bool], delta: int) -> RebuiltHunk | None:
    """Rebuild one hunk keeping only selected changes; None when nothing is kept.

    delta is the net line-count change applied by earlier kept hunks; it
    positions this hunk on the new-file side.
    """
    out: list[str] = []
    old_cnt = new_cnt = kept_add = kept_del = 0
    old_ends_without_newline = False  # a dropped EOF '-' became no-newline context
    idx = 0
    while idx < len(hunk.lines):
        line = hunk.lines[idx]
        if line.startswith(NO_NEWLINE):
            raise PatchError(f'"\\ No newline" marker with no owning line: {line!r}')
        has_marker = idx + 1 < len(hunk.lines) and hunk.lines[idx + 1].startswith(
            NO_NEWLINE
        )
        if line.startswith("+"):
            if selected[idx]:
                if old_ends_without_newline:
                    raise PatchError(
                        "cannot keep an addition after dropping the change "
                        "to a final line that has no trailing newline"
                    )
                out.append(line)
                new_cnt += 1
                kept_add += 1
                if has_marker:
                    out.append(hunk.lines[idx + 1])
            # a dropped '+' takes its marker with it
        elif line.startswith("-"):
            old_cnt += 1
            if selected[idx]:
                out.append(line)
                kept_del += 1
            else:
                out.append(" " + line[1:])
                new_cnt += 1
                if has_marker:
                    old_ends_without_newline = True
            if has_marker:
                out.append(hunk.lines[idx + 1])
        else:  # context line
            out.append(line)
            old_cnt += 1
            new_cnt += 1
            if has_marker:
                out.append(hunk.lines[idx + 1])
        idx += 2 if has_marker else 1
    if kept_add == 0 and kept_del == 0:
        return None
    new_start = hunk.old_start + delta
    if old_cnt == 0:  # pure insertion: the old start names the line before it
        new_start += 1
    elif new_cnt == 0:  # pure deletion: the new start names the line before it
        new_start -= 1
    header = f"@@ -{hunk.old_start},{old_cnt} +{new_start},{new_cnt} @@{hunk.trail}"
    return RebuiltHunk(header, out, new_cnt - old_cnt)


def slice_text(text: str, specs: list[Spec]) -> SliceResult:
    """Pure core: full patch text in, sliced patch text out."""
    header, hunks = parse_patch(text)
    kept: list[RebuiltHunk] = []
    delta = 0
    for hunk in hunks:
        rebuilt = rebuild_hunk(hunk, select_changes(hunk.lines, specs), delta)
        if rebuilt is not None:
            kept.append(rebuilt)
            delta += rebuilt.delta
    parts: list[str] = []
    if header:
        parts.append("\n".join(header))
    for rebuilt in kept:
        parts.append(rebuilt.header)
        parts.append("\n".join(rebuilt.lines))
    return SliceResult("\n".join(parts) + "\n" if parts else "", len(kept), len(hunks))


def _require_object(
    value: object, where: str, required: set[str], optional: set[str]
) -> dict[str, object]:
    if not isinstance(value, dict):
        raise PlanError(f"{where}: expected an object")
    missing = required - value.keys()
    if missing:
        raise PlanError(f"{where}: missing key(s): {', '.join(sorted(missing))}")
    unknown = value.keys() - required - optional
    if unknown:
        raise PlanError(f"{where}: unknown key(s): {', '.join(sorted(unknown))}")
    return value


def _require_list(value: object, where: str) -> list[object]:
    if not isinstance(value, list) or not value:
        raise PlanError(f"{where}: expected a non-empty array")
    return value


def _require_str(value: object, where: str) -> str:
    if not isinstance(value, str) or not value:
        raise PlanError(f"{where}: expected a non-empty string")
    return value


def _require_follow(value: object, where: str) -> int:
    if isinstance(value, bool) or not isinstance(value, int) or value < 0:
        raise PlanError(f'{where}: "follow" must be a non-negative integer')
    return value


def _load_selector(value: object, where: str) -> Spec:
    sel = _require_object(
        value, where, required=set(), optional={"prefix", "regex", "follow", "note"}
    )
    if ("prefix" in sel) == ("regex" in sel):
        raise PlanError(f'{where}: exactly one of "prefix" or "regex" is required')
    follow = _require_follow(sel.get("follow", 0), where)
    if "prefix" in sel:
        prefix = _require_str(sel["prefix"], f"{where}.prefix")
        return Spec(re.compile("^" + re.escape(prefix)), follow)
    regex = _require_str(sel["regex"], f"{where}.regex")
    try:
        return Spec(re.compile(regex), follow)
    except re.error as exc:
        raise PlanError(f"{where}.regex: invalid regex: {exc}") from exc


def load_plan(path: str) -> Plan:
    """Parse and validate a JSON commit plan into a typed Plan."""
    try:
        data: object = json.loads(read_text(path))
    except json.JSONDecodeError as exc:
        raise PlanError(f"{path}: invalid JSON: {exc}") from exc
    top = _require_object(data, path, required={"commits"}, optional={"note"})
    commits: list[PlanCommit] = []
    for ci, cval in enumerate(_require_list(top["commits"], f'{path}: "commits"')):
        cwhere = f"commits[{ci}]"
        cobj = _require_object(
            cval, cwhere, required={"message", "files"}, optional={"note"}
        )
        message = _require_str(cobj["message"], f"{cwhere}.message")
        files: list[PlanFile] = []
        seen: set[str] = set()
        for fi, fval in enumerate(_require_list(cobj["files"], f"{cwhere}.files")):
            fwhere = f"{cwhere}.files[{fi}]"
            fobj = _require_object(
                fval, fwhere, required={"path", "select"}, optional={"note"}
            )
            fpath = _require_str(fobj["path"], f"{fwhere}.path")
            if fpath in seen:
                raise PlanError(
                    f"{fwhere}.path: duplicate path {fpath!r} within one commit"
                )
            seen.add(fpath)
            specs = [
                _load_selector(s, f"{fwhere}.select[{si}]")
                for si, s in enumerate(
                    _require_list(fobj["select"], f"{fwhere}.select")
                )
            ]
            files.append(PlanFile(fpath, specs))
        commits.append(PlanCommit(message, files))
    return Plan(commits)


def read_text(path: str) -> str:
    if path == "-":
        return sys.stdin.buffer.read().decode("utf-8", "surrogateescape")
    try:
        with open(path, encoding="utf-8", errors="surrogateescape") as f:
            return f.read()
    except OSError as exc:
        sys.exit(f"cannot read {path}: {exc}")


def write_text(path: str, text: str) -> None:
    if path == "-":
        sys.stdout.buffer.write(text.encode("utf-8", "surrogateescape"))
        sys.stdout.buffer.flush()
        return
    try:
        with open(path, "w", encoding="utf-8", errors="surrogateescape") as f:
            f.write(text)
    except OSError as exc:
        sys.exit(f"cannot write {path}: {exc}")


def run_git(
    args: list[str], input_text: str | None = None
) -> subprocess.CompletedProcess[str]:
    try:
        return subprocess.run(
            ["git", *args],
            input=input_text,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="surrogateescape",
        )
    except OSError as exc:
        sys.exit(f"cannot run 'git {args[0]}': {exc}")


def validate_patch(text: str, against_index: bool, label: str = "the slice") -> None:
    """Exit loudly if git rejects the sliced patch."""
    args = ["apply", "--check", "--unidiff-zero", "-"]
    if against_index:
        args.insert(1, "--cached")
    result = run_git(args, input_text=text)
    if result.returncode != 0:
        target = "index" if against_index else "working tree"
        sys.exit(
            f"git apply --check rejected {label} against the {target}:\n"
            + result.stderr.strip()
        )


def diff_file(path: str, context: str) -> str:
    """Unstaged diff of one file; exits on git failure."""
    diff = run_git(["diff", "--", path])
    if diff.returncode != 0:
        sys.exit(f"{context}: git diff failed for {path}:\n{diff.stderr.strip()}")
    return diff.stdout


def cmd_slice(args: argparse.Namespace, specs: list[Spec]) -> None:
    result = slice_text(read_text(args.in_patch), specs)
    check = result.kept > 0 and not args.no_check
    if check and args.out_patch == "-":
        validate_patch(result.text, against_index=False)  # before a pipe consumes it
    write_text(args.out_patch, result.text)
    if check and args.out_patch != "-":
        validate_patch(result.text, against_index=False)  # file kept for debugging
    print(f"kept {result.kept} of {result.total} hunks", file=sys.stderr)


def cmd_stage(args: argparse.Namespace, specs: list[Spec]) -> None:
    diff = diff_file(args.path, "stage")
    if not diff:
        sys.exit(f"no unstaged changes in {args.path}")
    result = slice_text(diff, specs)
    if args.dry_run:
        write_text("-", result.text)
        print(
            f"would stage {result.kept} of {result.total} hunks from {args.path}",
            file=sys.stderr,
        )
        return
    if not result.kept:
        sys.exit(f"no change lines in {args.path} matched; nothing staged")
    if args.message is not None:
        staged = run_git(["diff", "--cached", "--quiet"])
        if staged.returncode != 0:
            sys.exit(
                "the index already has staged changes; commit or unstage them "
                "first, or omit -m and commit yourself"
            )
    validate_patch(result.text, against_index=True)
    applied = run_git(
        ["apply", "--cached", "--unidiff-zero", "-"], input_text=result.text
    )
    if applied.returncode != 0:
        sys.exit(f"git apply --cached failed:\n{applied.stderr.strip()}")
    print(
        f"staged {result.kept} of {result.total} hunks from {args.path}",
        file=sys.stderr,
    )
    if args.message is not None:
        committed = run_git(["commit", "-m", args.message])
        if committed.returncode != 0:
            sys.exit(f"git commit failed:\n{committed.stderr.strip()}")
        print(committed.stdout.strip(), file=sys.stderr)


def cmd_plan(args: argparse.Namespace) -> None:
    plan = load_plan(args.plan_file)
    total = len(plan.commits)
    if args.dry_run:
        for num, commit in enumerate(plan.commits, 1):
            print(f"# commit {num}/{total}: {commit.message}", file=sys.stderr)
            for pf in commit.files:
                diff = diff_file(pf.path, f"plan commit {num}/{total}")
                if not diff:
                    print(f"#   {pf.path}: no unstaged changes", file=sys.stderr)
                    continue
                try:
                    result = slice_text(diff, pf.specs)
                except PatchError as exc:
                    raise PatchError(f"{pf.path}: {exc}") from exc
                write_text("-", result.text)
                print(
                    f"#   {pf.path}: would keep {result.kept} of {result.total} hunks",
                    file=sys.stderr,
                )
        if total > 1:
            print(
                "# note: previews beyond the first commit use the current worktree "
                "state; the real diffs shrink as earlier commits land",
                file=sys.stderr,
            )
        return
    for num, commit in enumerate(plan.commits, 1):
        where = f"plan commit {num}/{total} ({commit.message!r})"
        if run_git(["diff", "--cached", "--quiet"]).returncode != 0:
            sys.exit(
                f"{where}: the index already has staged changes; "
                "commit or unstage them first"
            )
        slices: list[tuple[str, SliceResult]] = []
        for pf in commit.files:
            diff = diff_file(pf.path, where)
            if not diff:
                sys.exit(f"{where}: no unstaged changes in {pf.path}")
            try:
                result = slice_text(diff, pf.specs)
            except PatchError as exc:
                raise PatchError(f"{where}: {pf.path}: {exc}") from exc
            if not result.kept:
                sys.exit(f"{where}: no change lines in {pf.path} matched")
            validate_patch(
                result.text, against_index=True, label=f"the slice of {pf.path}"
            )
            slices.append((pf.path, result))
        for path, result in slices:
            applied = run_git(
                ["apply", "--cached", "--unidiff-zero", "-"], input_text=result.text
            )
            if applied.returncode != 0:
                run_git(["reset", "-q"])
                sys.exit(
                    f"{where}: git apply --cached failed for {path}; "
                    f"index rolled back:\n{applied.stderr.strip()}"
                )
        committed = run_git(["commit", "-m", commit.message])
        if committed.returncode != 0:
            run_git(["reset", "-q"])
            sys.exit(
                f"{where}: git commit failed; index rolled back:\n"
                + committed.stderr.strip()
            )
        summary = committed.stdout.strip().splitlines()
        print(
            f"[{num}/{total}] {summary[0] if summary else commit.message}",
            file=sys.stderr,
        )
    print(f"plan complete: {total} commit(s)", file=sys.stderr)


def build_parser() -> argparse.ArgumentParser:
    common = argparse.ArgumentParser(add_help=False)
    common.add_argument(
        "-s",
        "--select",
        nargs=2,
        action="append",
        default=[],
        metavar=("REGEX", "COUNT"),
        help="keep change lines matching REGEX plus the next COUNT consecutive "
        "same-sign change lines; repeatable",
    )
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    sub = parser.add_subparsers(dest="command", required=True, metavar="COMMAND")
    p = sub.add_parser(
        "slice", parents=[common], help="slice a patch file into a new patch file"
    )
    p.add_argument("in_patch", help="input patch, '-' for stdin")
    p.add_argument("out_patch", help="output patch, '-' for stdout")
    p.add_argument(
        "--no-check",
        action="store_true",
        help="skip validating the output with 'git apply --check'",
    )
    p = sub.add_parser(
        "stage",
        parents=[common],
        help="stage a slice of a file's unstaged changes into the index",
    )
    p.add_argument("path", help="file whose unstaged changes to slice")
    p.add_argument(
        "-m",
        "--message",
        help="commit the staged slice with this message (requires a clean index)",
    )
    p.add_argument(
        "--dry-run",
        action="store_true",
        help="print the sliced patch instead of staging it",
    )
    p = sub.add_parser(
        "plan", help="execute a JSON commit plan (format in module docstring)"
    )
    p.add_argument("plan_file", help="JSON plan file, '-' for stdin")
    p.add_argument(
        "--dry-run",
        action="store_true",
        help="print the sliced patches instead of staging and committing",
    )
    return parser


def compile_specs(
    parser: argparse.ArgumentParser, pairs: list[list[str]]
) -> list[Spec]:
    specs: list[Spec] = []
    for regex, count in pairs:
        try:
            pattern = re.compile(regex)
        except re.error as exc:
            parser.error(f"invalid REGEX {regex!r}: {exc}")
        try:
            follow = int(count)
        except ValueError:
            parser.error(f"COUNT must be an integer, got {count!r}")
        if follow < 0:
            parser.error(f"COUNT must be >= 0, got {follow}")
        specs.append(Spec(pattern, follow))
    return specs


def main(argv: list[str] | None = None) -> None:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        if args.command == "plan":
            cmd_plan(args)
        else:
            specs = compile_specs(parser, args.select)
            if args.command == "slice":
                cmd_slice(args, specs)
            else:
                cmd_stage(args, specs)
    except (PatchError, PlanError) as exc:
        sys.exit(str(exc))


if __name__ == "__main__":
    main()
