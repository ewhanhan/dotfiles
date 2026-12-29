"""Show which of Claude's past commands the hook would deny.

Run it before and after a change to inline.jsonc. It only reads: it takes a
random sample of the commands in Claude Code's transcripts and runs none.

Usage, with the environment of the hook:

    uv sync --script lint-js.py
    "$(uv python find --script lint-js.py)" replay.py [--show RULE ...]
"""

from __future__ import annotations

import argparse
import json
import random
import time
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from itertools import batched
from pathlib import Path
from typing import TYPE_CHECKING, Any

from lint_js.commands import MAY_HAVE_CODE, find_snippets
from lint_js.linter import Finding, lint

if TYPE_CHECKING:
    from collections.abc import Iterable, Iterator

TRANSCRIPTS = Path.home() / ".claude" / "projects"

SECONDS_PER_DAY = 86_400

# How much of an example to print.
EXAMPLE_BYTES = 160

BATCH_SIZE = 200

# A command with its problems.
type Result = tuple[str, list[Finding]]


def parse_options() -> argparse.Namespace:
    """Return the options from the command line."""
    parser = argparse.ArgumentParser(description=__doc__.partition("\n")[0])
    parser.add_argument("--commands", type=int, default=500, metavar="N")
    parser.add_argument("--days", type=int, default=14, metavar="N")
    parser.add_argument("--seed", type=int, default=0, metavar="N")
    parser.add_argument(
        "--show", nargs="+", default=[], metavar="RULE", help="print findings"
    )
    return parser.parse_args()


def find_transcripts(days: int) -> list[Path]:
    """Return the transcripts that changed in the last days."""
    oldest = time.time() - days * SECONDS_PER_DAY
    paths = TRANSCRIPTS.rglob("*.jsonl")
    return sorted(path for path in paths if path.stat().st_mtime >= oldest)


def read_commands(line: str) -> list[str]:
    """Return the Bash commands in a line of a transcript."""
    if '"name":"Bash"' not in line or not MAY_HAVE_CODE.search(line):
        return []
    message = json.loads(line).get("message") or {}
    content: Any = message.get("content") or []
    return [
        block["input"]["command"]
        for block in content
        if isinstance(block, dict)
        and block.get("name") == "Bash"
        and "command" in block["input"]
    ]


def find_commands(paths: Iterable[Path]) -> Iterator[str]:
    """Return different commands that may contain JavaScript.

    Yields:
        One command at a time.
    """
    seen: set[str] = set()
    for path in paths:
        with path.open(encoding="utf-8", errors="replace") as file:
            found = {
                command for line in file for command in read_commands(line)
            }
        yield from sorted(found - seen)
        seen |= found


def lint_command(command: str) -> tuple[str, list[Finding]] | None:
    """Return a command with its problems, or None if it has no JavaScript."""
    snippets = find_snippets(command)
    return (command, lint(snippets)) if snippets else None


def lint_sample(paths: Iterable[Path], count: int) -> list[Result]:
    """Return this many commands that contain JavaScript, or all there are."""
    results: list[Result] = []
    with ThreadPoolExecutor() as pool:
        for batch in batched(find_commands(paths), BATCH_SIZE):
            results += filter(None, pool.map(lint_command, batch))
            if len(results) >= count:
                break
    return results[:count]


def print_summary(results: list[Result]) -> None:
    """Print the share of denied commands, and the rules that deny them."""
    denied = [findings for _, findings in results if findings]
    share = len(denied) / max(len(results), 1)
    print(f"{len(denied)} of {len(results)} commands denied ({share:.1%})\n")
    rules = Counter(
        rule for findings in denied for rule in {f.rule for f in findings}
    )
    for rule, count in rules.most_common():
        print(f"{count:5}  {rule}")


def print_examples(results: list[Result], rule: str) -> None:
    """Print each problem of a rule with the code around it."""
    print(f"\n=== {rule} ===")
    for command, findings in results:
        lines = command.encode().split(b"\n")
        for found in findings:
            if found.rule == rule:
                start = max(found.column - EXAMPLE_BYTES // 2, 0)
                line = lines[min(found.line, len(lines)) - 1]
                code = line[start : start + EXAMPLE_BYTES]
                print(f"{found.message}\n    {code.decode(errors='ignore')}")


def main() -> None:
    """Lint a sample of past commands, and print the result."""
    options = parse_options()
    paths = find_transcripts(options.days)
    random.Random(options.seed).shuffle(paths)  # ruff: ignore[suspicious-non-cryptographic-random-usage]
    results = lint_sample(paths, options.commands)
    print_summary(results)
    for rule in options.show:
        print_examples(results, rule)


if __name__ == "__main__":
    main()
