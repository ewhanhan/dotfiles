#!/usr/bin/env python3
"""Claude Code hook: lint the shell code Claude runs and writes.

PreToolUse (Bash)  Check the command. Deny it when it has findings. Skip it when
                   Claude uses zsh, which ShellCheck does not support.
PostToolBatch      Check the scripts that Edit and Write changed. Report only:
                   blocking here would stop Claude before it could fix them.

Linting is a help, not a guard, so a missing or broken ShellCheck never stops
Claude. The hook then does nothing, and the SessionStart hook in settings.json
tells Claude once that linting is off. Failures exit 1, because exit 2 from a
hook blocks Claude.

Usage: lint-shell.py <hook-input.json
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from collections import Counter
from dataclasses import dataclass
from itertools import accumulate
from pathlib import Path
from typing import Any, Literal, TypedDict, TypeVar

T = TypeVar("T")

Severity = Literal["error", "warning", "note"]
Shell = Literal["bash", "zsh"]

# Claude Code replaces hook text over 10,000 characters with a short preview.
# The gap leaves room for the header and hints.
MAX_FINDINGS_CHARS = 8000

# Most severe first.
SEVERITIES: tuple[Severity, ...] = ("error", "warning", "note")

SYMBOLS: dict[Severity, str] = {
    "error": "\N{MULTIPLICATION SIGN}",
    "warning": "\N{WARNING SIGN}",
    "note": "\N{INFORMATION SOURCE}",
}

# The levels of ShellCheck.
SEVERITY_OF_LEVEL: dict[str, Severity] = {
    "error": "error",
    "warning": "warning",
    "info": "note",
    "style": "note",
}

# The results must not depend on personal settings, so --norc skips
# .shellcheckrc and run_shellcheck clears SHELLCHECK_OPTS.
COMMAND_ARGS = (
    "--norc",
    "--shell=bash",
    "--severity=warning",
    # A denied command costs Claude a retry, so leave out the checks that mostly
    # flag harmless one-liners.
    "--exclude=SC2010",  # ls | grep
    "--exclude=SC2034",  # unused variable
    "--exclude=SC2038",  # find | xargs
    "--exclude=SC2155",  # export x=$(...)
    "--exclude=SC2164",  # cd without || exit
    # These misread valid commands.
    "--exclude=SC1010",  # `do` as an argument, as in: rex do
    "--exclude=SC2120",  # helper called without arguments
    "--exclude=SC2284",  # echo ===
)

COMMON_FILE_ARGS = (
    "--norc",
    # Follow `source` from the folder of the script.
    "--external-sources",
    "--source-path=SCRIPTDIR",
    "--enable=add-default-case",
    "--enable=avoid-negated-conditions",
    "--enable=avoid-nullary-conditions",
    "--enable=deprecate-which",
    "--enable=quote-safe-variables",
    "--enable=require-double-brackets",
    "--enable=require-double-equals",
    "--enable=require-variable-braces",
    "--enable=useless-use-of-cat",
)

SCRIPT_ARGS = (
    *COMMON_FILE_ARGS,
    "--enable=check-unassigned-uppercase",  # Not for Bats, which sets its own.
)

BATS_ARGS = (
    *COMMON_FILE_ARGS,
    "--exclude=SC2016",  # Tests pass single-quoted code to other shells.
    # Each test runs in a subshell, so changing PATH in one is deliberate.
    "--exclude=SC2030",
    "--exclude=SC2031",
)

# What a shell prints for the probe in shell_name.
SHELLS: dict[str, Shell] = {"bash": "bash", "zsh": "zsh"}

SHELL_SHEBANG = re.compile(r"#!.*[/\s](sh|bash|dash|ksh|bats)(\s|$)")


class HookError(Exception):
    """The hook cannot do its job."""


@dataclass(frozen=True)
class CommandRequest:
    """PreToolUse: a command that Claude is about to run."""

    command: str


@dataclass(frozen=True)
class EditBatch:
    """PostToolBatch: the files that Claude just changed, each of them once."""

    paths: tuple[Path, ...]


@dataclass(frozen=True)
class Finding:
    """One problem that a linter found.

    The rule includes its tool, for example: shellcheck(SC2086).
    """

    path: str
    line: int
    column: int
    severity: Severity
    message: str
    rule: str


# Claude Code defines the keys of the replies:
# https://code.claude.com/docs/en/hooks#json-output


class DenialOutput(TypedDict):
    """The part of a denial that Claude Code acts on."""

    hookEventName: Literal["PreToolUse"]
    permissionDecision: Literal["deny"]
    permissionDecisionReason: str


class Denial(TypedDict):
    """The reply that stops a command."""

    hookSpecificOutput: DenialOutput


class ReportOutput(TypedDict):
    """The part of a report that Claude reads."""

    hookEventName: Literal["PostToolBatch"]
    additionalContext: str


class Report(TypedDict):
    """The reply that lists the problems in edited scripts."""

    systemMessage: str
    hookSpecificOutput: ReportOutput


@dataclass(frozen=True)
class LineCheck:
    """A check that reports each line its pattern matches.

    The group named `problem` starts at the column to report.

    The patterns skip text after a `#`, but they cannot tell code from a quoted
    string.
    """

    pattern: re.Pattern[str]
    message: str
    rule: str


# ShellCheck does not check the Bash version.
BASH4_CHECKS = (
    LineCheck(
        re.compile(r"^[^#]*\b(?P<problem>mapfile|readarray)\b"),
        "#!/bin/bash is Bash 3.2 on macOS, which does not support mapfile or "
        "readarray. Use a while read loop.",
        "lint-shell(bash4)",
    ),
    # An associative array, a global and a name reference.
    LineCheck(
        re.compile(
            r"^[^#]*\b(?P<problem>declare|local|typeset)( +-[A-Za-z]+)*"
            r" +-[A-Za-z]*[Agn]"
        ),
        "#!/bin/bash is Bash 3.2 on macOS, which does not support declare -A, "
        "-g or -n. Use a case statement or a plain variable.",
        "lint-shell(bash4)",
    ),
    # Matches: ${name,,}, ${1^}, ${name[0]^^}, ${name@Q}
    LineCheck(
        re.compile(
            r"^[^#]*(?P<problem>\$\{)([A-Za-z_][A-Za-z0-9_]*|[0-9]+)"
            r"(\[[^]]*\])?(,|\^|@[A-Za-z]\})"
        ),
        "#!/bin/bash is Bash 3.2 on macOS, which does not support ${x,,}, "
        "${x^^} or ${x@Q}. Use tr or printf %q.",
        "lint-shell(bash4)",
    ),
)

# A sed command up to one of its later words. The words end with the command or
# at a comment.
SED_WORDS = (
    r"^[^#]*\bsed"
    r"( +(?!#)('[^']*'|\"([^\"\\]|\\.)*\"|[^\s;|&'\"])+)* +"
)

SED_CHECKS = (
    # macOS sed requires a suffix after -i, and GNU sed accepts only an attached
    # one. Option letters after -i become the suffix, so -ie leaves a backup.
    # Matches: sed -i s/a/b/ f, sed -Ei '' s/a/b/ f, sed -ie s/a/b/ f,
    #          sed 's/a/b/' -i f
    # Allows:  sed -i.bak s/a/b/ f, sed s/a/b/ f | grep -i x
    LineCheck(
        re.compile(
            rf"{SED_WORDS}(?P<problem>-[A-Za-z]*i(''|\"\"|[Eenr]+)?)"
            r"([\s;|&)]|$)"
        ),
        "Use `sed -i.bak ... file && rm file.bak`. Without an attached suffix, "
        "-i does not work on both macOS and Linux.",
        "lint-shell(sed-i)",
    ),
    # Scripts run `sed --version` or `sed --help` to find out which sed it is.
    LineCheck(
        re.compile(rf"{SED_WORDS}(?P<problem>--(?!(version|help)\b)[a-z])"),
        "macOS sed has no long options. Use the short form, such as -n, -E, -e "
        "or -i.bak.",
        "lint-shell(sed-long-option)",
    ),
)


# === HOOK INPUT ===

# Only these functions know the format of the hook input.


def get_field(parent: object, name: str, kind: type[T]) -> T:
    """Return a field of a JSON object.

    A missing field is an error, because an empty value would look like clean
    code.

    Raises:
        HookError: The field is missing or has another type.
    """
    value = parent.get(name) if isinstance(parent, dict) else None
    if not isinstance(value, kind):
        message = f"no valid {name} in the hook input"
        raise HookError(message)
    return value


def parse_edited_paths(calls: list[Any]) -> tuple[Path, ...]:
    """Return each path that Edit or Write changed, once."""
    paths: set[Path] = set()
    for call in calls:
        if get_field(call, "tool_name", str) in {"Edit", "Write"}:
            tool_input = get_field(call, "tool_input", dict)
            paths.add(Path(get_field(tool_input, "file_path", str)))
    return tuple(sorted(paths))


def parse_event(text: bytes) -> CommandRequest | EditBatch:
    """Return the event that the hook input describes.

    Raises:
        HookError: The input is not a JSON object, or the hook does not handle
            the event.
    """
    try:
        event = json.loads(text)
    except ValueError as error:
        message = f"the hook input is not JSON: {error}"
        raise HookError(message) from error
    if not isinstance(event, dict):
        message = "the hook input is not a JSON object"
        raise HookError(message)
    name = get_field(event, "hook_event_name", str)
    if name == "PreToolUse":
        tool_input = get_field(event, "tool_input", dict)
        return CommandRequest(get_field(tool_input, "command", str))
    if name == "PostToolBatch":
        return EditBatch(
            parse_edited_paths(get_field(event, "tool_calls", list))
        )
    message = f"the hook does not handle the event: {name}"
    raise HookError(message)


# === LINTERS ===


def shellcheck_works() -> bool:
    """Return whether ShellCheck is installed and runs."""
    try:
        result = subprocess.run(
            ["shellcheck", "--version"],
            # The hook reads its input later, so the child must not take it.
            stdin=subprocess.DEVNULL,
            capture_output=True,
            check=False,
        )
    except OSError:
        return False
    return result.returncode == 0


def run_shellcheck(
    args: tuple[str, ...], target: str, code: str = ""
) -> list[Finding]:
    """Return the findings for a file, or for the code when the target is `-`.

    ShellCheck exits 1 when it has findings. Any other failure is an error,
    because its missing output would look like clean code.

    Raises:
        HookError: ShellCheck failed.
    """
    # stderr is not captured, so that ShellCheck's own error is shown too.
    result = subprocess.run(
        ["shellcheck", "--format=json1", *args, target],
        input=code,
        stdout=subprocess.PIPE,
        encoding="utf-8",
        errors="replace",
        env=os.environ | {"SHELLCHECK_OPTS": ""},
        check=False,
    )
    if result.returncode not in {0, 1}:
        message = f"ShellCheck failed with status {result.returncode}"
        raise HookError(message)
    return [
        Finding(
            path=comment["file"],
            line=comment["line"],
            column=comment["column"],
            severity=SEVERITY_OF_LEVEL.get(comment["level"], "note"),
            message=comment["message"],
            rule=f"shellcheck(SC{comment['code']})",
        )
        for comment in json.loads(result.stdout)["comments"]
    ]


def check_syntax(path: Path) -> list[Finding]:
    """Return the first syntax error that /bin/bash finds.

    On macOS that is Bash 3.2, which rejects syntax that ShellCheck accepts.
    """
    result = subprocess.run(
        ["/bin/bash", "-n", str(path)],
        stdin=subprocess.DEVNULL,
        capture_output=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    # Later lines only quote the code.
    match = re.match(
        rf"{re.escape(str(path))}: line (\d+): (.*)", result.stderr
    )
    if match is None:
        return []
    # Bash names only the line.
    return [
        Finding(str(path), int(match[1]), 1, "error", match[2], "bash(syntax)")
    ]


def check_lines(
    path: Path, lines: list[str], checks: tuple[LineCheck, ...]
) -> list[Finding]:
    """Return a finding for each line that matches a check."""
    return [
        Finding(
            path=str(path),
            line=number,
            column=match.start("problem") + 1,
            severity="warning",
            message=check.message,
            rule=check.rule,
        )
        for check in checks
        for number, line in enumerate(lines, start=1)
        if (match := check.pattern.search(line))
    ]


def lint_command(command: str) -> list[Finding]:
    """Return the findings for a command that Claude is about to run."""
    # Without the line break, ShellCheck reports a syntax error for a command
    # that ends with a backslash, which Bash accepts.
    return run_shellcheck(COMMAND_ARGS, "-", f"{command}\n")


def lint_file(path: Path) -> list[Finding]:
    """Return the findings for a script that Claude edited."""
    # Tests hold code samples in strings, which the patterns would match.
    if path.suffix == ".bats":
        return run_shellcheck(BATS_ARGS, str(path))

    # splitlines and text mode also split at other characters, such as a form
    # feed, and then the line numbers would not match those of ShellCheck.
    lines = path.read_bytes().decode("utf-8", "replace").split("\n")
    findings = run_shellcheck(SCRIPT_ARGS, str(path))
    # /bin/bash is Bash 3.2 on macOS. Scripts with another shebang may run in a
    # newer Bash.
    if lines[0].startswith("#!/bin/bash"):
        findings += check_syntax(path)
        findings += check_lines(path, lines, BASH4_CHECKS)
    return findings + check_lines(path, lines, SED_CHECKS)


# === WHAT TO LINT ===


def shell_name(path: str) -> Shell | None:
    """Return which shell this is, or None if it does not work.

    Ask the shell, because a file name can mislead.
    """
    # Each shell sets only its own version variable, so this prints its name.
    probe = r'printf "%s\n" "${BASH_VERSION:+bash}${ZSH_VERSION:+zsh}"'
    try:
        # -f skips zsh's startup files.
        result = subprocess.run(
            [path, "-fc", probe],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            # Bash runs the file in BASH_ENV first, and any output of that file
            # would hide the name.
            env=os.environ | {"BASH_ENV": ""},
            # Claude Code stops the whole hook after 10 seconds, so a shell that
            # hangs must leave time to try the next one.
            timeout=2,
            encoding="utf-8",
            errors="replace",
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    return SHELLS.get(result.stdout.strip())


def claude_uses_bash() -> bool:
    """Return whether Claude runs its commands in Bash.

    Hook input does not name the shell, so this repeats how Claude Code picks
    one: CLAUDE_CODE_SHELL, then SHELL, then zsh before bash.
    """
    for variable in ("CLAUDE_CODE_SHELL", "SHELL"):
        path = os.environ.get(variable, "")
        file_name = Path(path).name
        # Claude Code skips /bin/sh, even on macOS, where it is Bash.
        if "bash" not in file_name and "zsh" not in file_name:
            continue
        name = shell_name(path)
        if name is not None:
            return name == "bash"
    return shutil.which("zsh") is None


def is_shell_script(path: Path) -> bool:
    """Return whether a file is a script that ShellCheck can parse.

    Templates are skipped because ShellCheck cannot parse Go template syntax.
    """
    if path.suffix in {".tmpl", ".zsh"}:
        return False
    if path.suffix in {".sh", ".bash", ".bats"}:
        return True
    with path.open(encoding="utf-8", errors="replace") as file:
        return SHELL_SHEBANG.match(file.readline()) is not None


# === REPLIES ===


def format_count(count: int, noun: str) -> str:
    """Return a count with its noun, for example: 2 errors."""
    return f"{count} {noun}" if count == 1 else f"{count} {noun}s"


def format_tally(findings: list[Finding]) -> str:
    """Return the count of each severity.

    The symbols explain those of the findings, which do not name a severity.
    """
    counts = Counter(finding.severity for finding in findings)
    return ", ".join(
        f"{SYMBOLS[name]} {format_count(counts[name], name)}"
        for name in SEVERITIES
        if counts[name]
    )


def format_finding(finding: Finding, source: str) -> str:
    """Return the finding as text, with its source and position at the end."""
    symbol = SYMBOLS[finding.severity]
    position = f"{finding.line}:{finding.column}"
    return f" {symbol} {finding.rule}: {finding.message} [{source}{position}]"


def build_message(title: str, lines: list[str], hint: str | None) -> str:
    """Return the title, findings and hints, with blank lines between them.

    Findings past the length limit are left out whole, because part of a finding
    is misleading.
    """
    # Each finding also takes a line break.
    ends = accumulate(len(line) + 1 for line in lines)
    shown = lines[: sum(end <= MAX_FINDINGS_CHARS for end in ends)]
    hidden = len(lines) - len(shown)
    hints: list[str] = []
    if hidden > 0:
        hints.append(f"hint: {format_count(hidden, 'more problem')} not shown.")
    if hint is not None:
        hints.append(hint)
    sections = [title, "\n".join(shown), "\n".join(hints)]
    return "\n\n".join(section for section in sections if section)


def build_denial(findings: list[Finding]) -> Denial:
    """Return the reply that stops a command."""
    # The SC1000 checks report syntax errors. Disabling one would let a broken
    # command run.
    has_syntax_error = any(
        finding.severity == "error"
        and finding.rule.startswith("shellcheck(SC1")
        for finding in findings
    )
    hint = (
        None
        if has_syntax_error
        else "hint: If a check is wrong here, put `# shellcheck disable=CODE` "
        "on the line above."
    )
    counts = format_tally(findings)
    title = f"Shell lint stopped this command before it ran: {counts}."
    lines = [format_finding(finding, "line ") for finding in findings]
    return {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": build_message(title, lines, hint),
        }
    }


def build_report(findings: list[Finding], project: Path) -> Report:
    """Return the full text for Claude and a count for the user."""
    # The length limit then drops the least important findings.
    findings = sorted(
        findings, key=lambda found: SEVERITIES.index(found.severity)
    )
    counts = format_tally(findings)
    files = len({finding.path for finding in findings})
    title = (
        f"Shell lint found {format_count(len(findings), 'problem')} in "
        f"{format_count(files, 'edited script')}: {counts}."
    )
    lines = [
        format_finding(found, f"{found.path.removeprefix(f'{project}/')}:")
        for found in findings
    ]
    hint = (
        "hint: Fix what your edit introduced. Leave older problems unless the "
        "task covers them."
    )
    return {
        "systemMessage": (
            f"Shell lint: {counts} in {format_count(files, 'script')}"
        ),
        "hookSpecificOutput": {
            "hookEventName": "PostToolBatch",
            "additionalContext": build_message(title, lines, hint),
        },
    }


# === MAIN ===


def project_dir() -> Path:
    """Return the project that Claude Code runs in.

    Raises:
        HookError: Claude Code did not set the variable.
    """
    path = os.environ.get("CLAUDE_PROJECT_DIR", "")
    if not path:
        message = "CLAUDE_PROJECT_DIR is not set"
        raise HookError(message)
    return Path(path)


def handle_command(event: CommandRequest) -> Denial | None:
    """Return the reply to PreToolUse.

    None lets the normal permissions apply.
    """
    if not claude_uses_bash():
        return None
    findings = lint_command(event.command)
    return build_denial(findings) if findings else None


def handle_edits(event: EditBatch, project: Path) -> Report | None:
    """Return the reply to PostToolBatch, or None when there are no findings.

    Files outside the project, such as temporary scripts, are skipped.
    """
    findings = [
        finding
        for path in event.paths
        if path.is_relative_to(project)
        and path.is_file()
        and is_shell_script(path)
        for finding in lint_file(path)
    ]
    return build_report(findings, project) if findings else None


def main() -> None:
    """Read the hook input and print the reply, if there is one."""
    if not shellcheck_works():
        return
    event = parse_event(sys.stdin.buffer.read())
    if isinstance(event, CommandRequest):
        reply = handle_command(event)
    else:
        reply = handle_edits(event, project_dir())
    if reply is not None:
        print(json.dumps(reply))


if __name__ == "__main__":
    try:
        main()
    except HookError as error:
        sys.exit(f"lint-shell.py: {error}")
