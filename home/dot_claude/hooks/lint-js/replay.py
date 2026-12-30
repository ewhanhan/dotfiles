"""Show what the hook would have found in Claude's past work.

Run it before and after a change to the rules. It only reads: it takes a random
sample of the commands or file changes in Claude Code's transcripts, and runs
none.

Usage, with the environment of the hook:

    uv sync --script lint-js.py
    "$(uv python find --script lint-js.py)" replay.py [--show RULE ...]
    "$(uv python find --script lint-js.py)" replay.py --files [--show RULE ...]

The first one is about inline.jsonc, and the second one about files.jsonc.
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
from lint_js.events import get_field
from lint_js.files import is_code_file, lint_change
from lint_js.linter import Finding, lint_snippets

if TYPE_CHECKING:
    from collections.abc import Callable, Iterable, Iterator

TRANSCRIPTS = Path.home() / ".claude" / "projects"

SECONDS_PER_DAY = 86_400

# How much of an example to print.
EXAMPLE_BYTES = 160

BATCH_SIZE = 200

# A file, and its text before and after a batch of tool calls.
type Change = tuple[Path, str | None, str]

# A command or the text of a file, with its problems.
type Result = tuple[str, list[Finding]]


def parse_options() -> argparse.Namespace:
    """Return the options from the command line."""
    parser = argparse.ArgumentParser(description=__doc__.partition("\n")[0])
    parser.add_argument(
        "--files", action="store_true", help="replay file changes, not commands"
    )
    parser.add_argument("--count", type=int, default=500, metavar="N")
    parser.add_argument("--days", type=int, default=14, metavar="N")
    parser.add_argument("--seed", type=int, default=0, metavar="N")
    parser.add_argument(
        "--show", nargs="+", default=[], metavar="RULE", help="print findings"
    )
    return parser.parse_args()


# === TRANSCRIPTS ===


def find_transcripts(days: int) -> list[Path]:
    """Return the transcripts that changed in the last days."""
    oldest = time.time() - days * SECONDS_PER_DAY
    paths = TRANSCRIPTS.rglob("*.jsonl")
    return sorted(path for path in paths if path.stat().st_mtime >= oldest)


def read_blocks(line: str) -> tuple[str, list[dict[str, Any]]]:
    """Return the ID and the content of the message in a transcript line."""
    message = json.loads(line).get("message") or {}
    content: Any = message.get("content") or []
    blocks = [block for block in content if isinstance(block, dict)]
    return message.get("id", ""), blocks


def read_commands(lines: Iterable[str]) -> set[str]:
    """Return the Bash commands in a transcript that may have JavaScript."""
    return {
        block["input"]["command"]
        for line in lines
        if '"name":"Bash"' in line and MAY_HAVE_CODE.search(line)
        for block in read_blocks(line)[1]
        if block.get("name") == "Bash" and "command" in block["input"]
    }


def read_change(result: dict[str, Any]) -> Change | None:
    """Return the change in the result of Edit or Write, if it is known.

    Transcripts leave out the original text of a file over 10 kB, although the
    hook gets it. So changes of large files are missing here.
    """
    path = Path(result["filePath"])
    original = result["originalFile"]
    before = original if isinstance(original, str) else None
    is_known = before is not None or result.get("type") == "create"
    if not is_known or not is_code_file(path):
        return None
    if "content" in result:
        return path, before, get_field(result, "content", str)
    old = get_field(result, "oldString", str)
    new = get_field(result, "newString", str)
    count = -1 if result["replaceAll"] else 1
    return path, before, (before or "").replace(old, new, count)


def read_changes(lines: Iterable[str]) -> set[Change]:
    """Return what each batch of tool calls did to each file."""
    batches: dict[str, str] = {}
    changes: dict[tuple[str, str], Change] = {}
    for line in lines:
        if '"type":"tool_use"' in line and '"file_path"' in line:
            batch, blocks = read_blocks(line)
            batches |= {block["id"]: batch for block in blocks if "id" in block}
        elif '"structuredPatch"' in line and '"originalFile"' in line:
            result = json.loads(line)["toolUseResult"]
            if change := read_change(result):
                call = read_blocks(line)[1][0]["tool_use_id"]
                key = (batches.get(call, call), result["filePath"])
                path, _, after = change
                # The first change has the text from before the batch.
                before = changes.get(key, change)[1]
                changes[key] = (path, before, after)
    return set(changes.values())


def find_items[T](
    paths: Iterable[Path], read: Callable[[Iterable[str]], set[T]]
) -> Iterator[T]:
    """Return the different items that a function finds in the transcripts.

    Yields:
        One item at a time.
    """
    seen: set[T] = set()
    for path in paths:
        with path.open(encoding="utf-8", errors="replace") as file:
            found = read(file)
        yield from sorted(found - seen, key=str)
        seen |= found


# === PROBLEMS ===


def replay_command(command: str) -> Result | None:
    """Return a command with its problems, or None if it has no JavaScript."""
    snippets = find_snippets(command)
    return (command, lint_snippets(snippets)) if snippets else None


def replay_change(change: Change) -> Result:
    """Return the new text of a file with the problems that a change added."""
    return change[-1], lint_change(*change).findings


def replay_sample[T](
    items: Iterable[T], replay: Callable[[T], Result | None], count: int
) -> list[Result]:
    """Return the results for this many items, or for all there are."""
    results: list[Result] = []
    with ThreadPoolExecutor() as pool:
        for batch in batched(items, BATCH_SIZE):
            results += filter(None, pool.map(replay, batch))
            if len(results) >= count:
                break
    return results[:count]


def print_summary(results: list[Result], outcome: str) -> None:
    """Print the share of items with problems, and the rules that found them."""
    groups = [findings for _, findings in results if findings]
    share = len(groups) / max(len(results), 1)
    print(f"{len(groups)} of {len(results)} {outcome} ({share:.1%})\n")
    rules = Counter(
        rule for findings in groups for rule in {f.rule for f in findings}
    )
    for rule, count in rules.most_common():
        print(f"{count:5}  {rule}")


def print_examples(results: list[Result], rule: str) -> None:
    """Print each problem of a rule with the code around it."""
    print(f"\n=== {rule} ===")
    for text, findings in results:
        source = text.encode()
        for found in findings:
            if found.rule == rule:
                start = max(found.offset - EXAMPLE_BYTES // 2, 0)
                code = source[start : start + EXAMPLE_BYTES]
                print(f"{found.message}\n    {code.decode(errors='ignore')}")


def main() -> None:
    """Lint a sample of past work, and print the result."""
    options = parse_options()
    paths = find_transcripts(options.days)
    random.Random(options.seed).shuffle(paths)  # ruff: ignore[suspicious-non-cryptographic-random-usage]
    if options.files:
        changes = find_items(paths, read_changes)
        results = replay_sample(changes, replay_change, options.count)
        print_summary(results, "file changes reported")
    else:
        commands = find_items(paths, read_commands)
        results = replay_sample(commands, replay_command, options.count)
        print_summary(results, "commands denied")
    for rule in options.show:
        print_examples(results, rule)


if __name__ == "__main__":
    main()
