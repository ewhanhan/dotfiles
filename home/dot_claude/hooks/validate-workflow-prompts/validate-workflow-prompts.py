#!/usr/bin/env python3
"""Claude Code hook: check the agent() prompts of a workflow before it runs.

PreToolUse (Workflow)  Deny a script when an agent() prompt lacks a required XML
                       block. Allow one that only lacks recommended blocks, and
                       tell Claude about it.

The Agent hook never sees the agents that a workflow starts, so this call is the
only place to check their prompts. They do not exist yet, so the hook works out
their text from the source of the script. It denies a prompt or a script that it
cannot read, because a guess could hide a missing block.

A workflow that is started by name has no script to check. The hook also skips a
script file that it cannot open, because the workflow cannot open it either.

Usage: validate-workflow-prompts.py <hook-input.json
"""

from __future__ import annotations

import json
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING, Literal, Union

# Only for ty, which then reports when Claude Code changes the reply format. The
# deployed hook has no packages.
if TYPE_CHECKING:
    from collections.abc import Iterator

    from claude_agent_sdk.types import SyncHookJSONOutput

Level = Literal["required", "recommended"]

MIN_CONTENT_CHARS = 10
MAX_PREVIEW_CHARS = 60

SYMBOLS: dict[Level, str] = {
    "required": "\N{BALLOT X}",
    "recommended": "\N{WHITE CIRCLE}",
}


@dataclass(frozen=True)
class Rule:
    """A block that a prompt needs, under any of its tag names.

    The schema option of agent() can stand in for the block if schema_counts is
    set.
    """

    tags: tuple[str, ...]
    level: Level
    description: str
    schema_counts: bool = False


# SYNC(subagent-prompt-contract): validate-agent-prompt.py enforces the same
# rules on the prompts of Agent calls, in other words. It calls a required block
# an "error" and a recommended one a "warning". Only this copy has the field
# schema_counts, because the Agent tool has no schema option.
RULES = (
    Rule(("task",), "required", "the concrete job and context"),
    Rule(
        ("output_contract", "structured_output_contract"),
        "required",
        "an exact specification appropriate to the task",
        schema_counts=True,
    ),
    Rule(
        ("grounding_rules", "citation_rules"),
        "required",
        "required for review, research, or anything that could drift into "
        "unsupported claims",
    ),
    Rule(
        ("default_follow_through_policy",),
        "recommended",
        "what the subagent should do by default instead of asking routine "
        "questions",
    ),
)


# === TOKENS ===

# Not a full JavaScript parser. It only has to tell code from the content of
# strings, templates, comments and regular expressions.
TOKEN = re.compile(
    r"(?P<skipped>\s+|//[^\n]*|/\*.*?\*/)"
    r"""|(?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')"""
    r"|(?P<word>[A-Za-z_$][A-Za-z0-9_$]*)"
    r"|(?P<unterminated>/\*|[\"'])"
    r"|(?P<other>\.?[0-9][A-Za-z0-9_.]*|.)",
    re.DOTALL,
)
TEMPLATE_PART = re.compile(
    r"(?P<text>(?:\\.|\$(?!\{)|[^\\`$])*)(?P<end>`|\$\{)", re.DOTALL
)
REGEX = re.compile(
    r"/(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^/\\\[\n])+/[A-Za-z0-9_$]*", re.DOTALL
)

# A slash after one of these starts a regular expression. After anything else,
# it divides.
BEFORE_REGEX = frozenset("([{,;:=!&|?+-*/%^~<>") | {
    "await",
    "case",
    "delete",
    "do",
    "else",
    "in",
    "instanceof",
    "new",
    "of",
    "return",
    "throw",
    "typeof",
    "void",
    "yield",
}

NESTING = {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}


class UnterminatedError(Exception):
    """A string, template or comment has no end."""

    def __init__(self, *, what: str, offset: int) -> None:
        """Keep what has no end, and where it starts."""
        super().__init__(what, offset)
        self.what = what
        self.offset = offset


@dataclass(frozen=True)
class Token:
    """A piece of the source: punctuation, a number or a regular expression."""

    start: int
    text: str

    @property
    def end(self) -> int:
        """The offset after the text."""
        return self.start + len(self.text)


@dataclass(frozen=True)
class Word(Token):
    """A name or a keyword."""


@dataclass(frozen=True)
class String(Token):
    """A string in single or double quotes."""

    @property
    def content(self) -> str:
        """The source between the quotes, with its escapes."""
        return self.text[1:-1]


@dataclass(frozen=True)
class Interpolation:
    """The code in a template between the braces of ${...}."""

    source: str
    tokens: list[Token]


@dataclass(frozen=True)
class Template(Token):
    """A template literal, as its text and the code between it."""

    parts: tuple[str | Interpolation, ...]


Quoted = Union[String, Template]
LITERALS = (String, Template)
TOKEN_TYPES = {"word": Word, "string": String}
NO_TOKEN = Token(0, "")


def read_tokens(
    source: str, start: int = 0, *, in_template: bool = False
) -> tuple[list[Token], int]:
    """Return the tokens from an offset on, and the offset after them.

    In a template, they end at the brace that closes the interpolation.

    Raises:
        UnterminatedError: The source ends too early.
    """
    tokens: list[Token] = []
    offset = start
    depth = 0
    while (found := TOKEN.match(source, offset)) is not None:
        offset = found.end()
        if found.lastgroup == "skipped":
            continue
        token = read_token(source, found, tokens)
        offset = token.end
        depth += (token.text == "{") - (token.text == "}")
        if in_template and depth < 0:
            return tokens, offset
        tokens.append(token)
    if in_template:
        raise UnterminatedError(what="template", offset=start)
    return tokens, offset


def read_token(source: str, found: re.Match[str], before: list[Token]) -> Token:
    """Return the token that starts at a match.

    Raises:
        UnterminatedError: It is a string or a comment without an end.
    """
    start, end = found.span()
    text = found.group()
    if found.lastgroup == "unterminated":
        what = "comment" if text == "/*" else "string"
        raise UnterminatedError(what=what, offset=start)
    if text == "`":
        return read_template(source, start)
    if text == "/" and (not before or before[-1].text in BEFORE_REGEX):
        regex = REGEX.match(source, start)
        end = end if regex is None else regex.end()
    token_type = TOKEN_TYPES.get(found.lastgroup or "", Token)
    return token_type(start, source[start:end])


def read_template(source: str, start: int) -> Template:
    """Return the template literal that starts at an offset.

    Raises:
        UnterminatedError: The template has no end.
    """
    parts: list[str | Interpolation] = []
    offset = start + 1
    while (found := TEMPLATE_PART.match(source, offset)) is not None:
        parts.append(found["text"])
        offset = found.end()
        if found["end"] == "`":
            return Template(start, source[start:offset], tuple(parts))
        tokens, end = read_tokens(source, offset, in_template=True)
        parts.append(Interpolation(source[offset : end - 1], tokens))
        offset = end
    raise UnterminatedError(what="template", offset=start)


def peek(tokens: list[Token], index: int) -> Token:
    """Return the token at an index, or an empty one outside the list."""
    return tokens[index] if 0 <= index < len(tokens) else NO_TOKEN


def find_closing(tokens: list[Token], opening: int) -> int:
    """Return the index of the bracket that closes the one at an index.

    Without one, return the number of tokens.
    """
    depth = 0
    for index in range(opening, len(tokens)):
        depth += NESTING.get(tokens[index].text, 0)
        if depth == 0:
            return index
    return len(tokens)


def split_list(tokens: list[Token]) -> list[list[Token]]:
    """Return the items between commas that are not inside brackets."""
    items: list[list[Token]] = [[]]
    depth = 0
    for token in tokens:
        depth += NESTING.get(token.text, 0)
        if depth == 0 and token.text == ",":
            items.append([])
        else:
            items[-1].append(token)
    return items


# === CALLS ===


@dataclass(frozen=True)
class Call:
    """A call in the script, with its arguments as tokens and as source."""

    arguments: list[list[Token]]
    sources: list[str]
    source: str


def slice_source(source: str, tokens: list[Token]) -> str:
    """Return the source from the first token to the last."""
    return source[tokens[0].start : tokens[-1].end] if tokens else ""


def find_scopes(tokens: list[Token]) -> Iterator[list[Token]]:
    """Find the code in a list of tokens.

    Yields:
        The list itself, and the tokens of each interpolation inside it.
    """
    yield tokens
    for token in tokens:
        if isinstance(token, Template):
            for part in token.parts:
                if isinstance(part, Interpolation):
                    yield from find_scopes(part.tokens)


def find_calls(source: str, tokens: list[Token], name: str) -> Iterator[Call]:
    """Find the calls of a function.

    Yields:
        Each call, but not the calls of a method with the same name.
    """
    for scope in find_scopes(tokens):
        for index, token in enumerate(scope):
            if (
                token.text == name
                and peek(scope, index - 1).text != "."
                and peek(scope, index + 1).text == "("
            ):
                closing = find_closing(scope, index + 1)
                arguments = split_list(scope[index + 2 : closing])
                yield Call(
                    arguments,
                    [slice_source(source, tokens) for tokens in arguments],
                    slice_source(source, scope[index : closing + 1]),
                )


# === VALUES ===

# The hook follows a name to a const that holds text or an object. It ignores
# scopes, so the last const with a name wins. It does not follow let, because
# the value can change before the call.


@dataclass(frozen=True)
class TextConst:
    """A const that starts with literal text.

    The operands are the literals that a plus sign joins. It is partial if
    something else comes after them.
    """

    operands: list[Quoted]
    is_partial: bool


@dataclass(frozen=True)
class ObjectConst:
    """A const that holds an object literal."""

    tokens: list[Token]


@dataclass(frozen=True)
class Text:
    """The text of an expression, without the parts that are not known yet."""

    known: str
    is_partial: bool


Const = Union[TextConst, ObjectConst]
Consts = dict[str, Const]


def read_value(tokens: list[Token], start: int) -> Const | None:
    """Return the value of a const, or None if it is neither text nor object."""
    if peek(tokens, start).text == "{":
        return ObjectConst(tokens[start : find_closing(tokens, start) + 1])
    operands: list[Quoted] = []
    index = start
    while isinstance(operand := peek(tokens, index), LITERALS):
        operands.append(operand)
        if peek(tokens, index + 1).text != "+":
            return TextConst(operands, is_partial=False)
        index += 2
    return TextConst(operands, is_partial=True) if operands else None


def find_consts(tokens: list[Token]) -> Consts:
    """Return each const that holds text or an object."""
    consts: Consts = {}
    for index, token in enumerate(tokens):
        name = peek(tokens, index + 1)
        if (
            token.text == "const"
            and isinstance(name, Word)
            and peek(tokens, index + 2).text == "="
        ):
            value = read_value(tokens, index + 3)
            if value is not None:
                consts[name.text] = value
    return consts


def read_expression(
    tokens: list[Token], consts: Consts
) -> Iterator[str | None]:
    """Read the literals of an expression and the consts that it names.

    Yields:
        Pieces of text, with None for text that is not known yet.
    """
    for index, token in enumerate(tokens):
        if isinstance(token, LITERALS):
            yield from read_literal(token, consts, frozenset())
        elif (
            isinstance(token, Word)
            and token.text not in {"undefined", "null"}
            and peek(tokens, index - 1).text != "."
        ):
            is_call = peek(tokens, index + 1).text == "("
            name = "" if is_call else token.text
            yield from read_const(name, consts, frozenset())


def read_literal(
    literal: Quoted, consts: Consts, seen: frozenset[str]
) -> Iterator[str | None]:
    """Read a string or a template.

    Yields:
        Pieces of text, with None for text that is not known yet.
    """
    if isinstance(literal, String):
        yield literal.content
        return
    for part in literal.parts:
        if isinstance(part, Interpolation):
            yield from read_const(part.source.strip(), consts, seen)
        else:
            yield part


def read_const(
    name: str, consts: Consts, seen: frozenset[str]
) -> Iterator[str | None]:
    """Read a const. The text of consts that name each other is not known.

    Yields:
        Pieces of text, with None for text that is not known yet.
    """
    value = consts.get(name)
    if not isinstance(value, TextConst) or name in seen:
        yield None
        return
    for operand in value.operands:
        yield from read_literal(operand, consts, seen | {name})
    if value.is_partial:
        yield None


def evaluate(tokens: list[Token], consts: Consts) -> Text:
    """Return what is known about the text of an expression."""
    pieces = list(read_expression(tokens, consts))
    return Text("".join(filter(None, pieces)), None in pieces)


def evaluate_fully(tokens: list[Token], consts: Consts) -> str | None:
    """Return the text of an expression, or None if a part is not known."""
    text = evaluate(tokens, consts)
    return None if text.is_partial or not tokens else text.known


# === OBJECTS ===


def read_entries(tokens: list[Token]) -> list[list[Token]] | None:
    """Return the entries of an object literal, or None for anything else."""
    if (
        peek(tokens, 0).text != "{"
        or find_closing(tokens, 0) != len(tokens) - 1
    ):
        return None
    return [entry for entry in split_list(tokens[1:-1]) if entry]


def get_key(entry: list[Token]) -> str | None:
    """Return the key of a property, or None for any other entry."""
    key = entry[0]
    after = peek(entry, 1).text
    if isinstance(key, Word) and after in {"", ":"}:
        return key.text
    if isinstance(key, String) and after == ":":
        return key.content
    return None


SchemaStatus = Literal["present", "unknown", "absent"]

# The status of an object is the first of these that one of its entries has.
SCHEMA_ORDER: tuple[SchemaStatus, ...] = ("present", "unknown", "absent")


def find_schema(
    options: list[Token], consts: Consts, seen: frozenset[str] = frozenset()
) -> SchemaStatus:
    """Return whether the options of an agent() call set a schema.

    Only a key of the object itself counts, not one inside another option.
    """
    if not options:
        return "absent"
    name = options[0].text
    if len(options) == 1 and isinstance(options[0], Word):
        value = consts.get(name)
        if not isinstance(value, ObjectConst) or name in seen:
            return "unknown"
        return find_schema(value.tokens, consts, seen | {name})
    entries = read_entries(options)
    if entries is None:
        return "unknown"
    found: set[SchemaStatus] = {
        find_entry_schema(entry, consts, seen) for entry in entries
    }
    return next(
        (status for status in SCHEMA_ORDER if status in found), "absent"
    )


def find_entry_schema(
    entry: list[Token], consts: Consts, seen: frozenset[str]
) -> SchemaStatus:
    """Return whether one entry of an object sets a schema."""
    if get_key(entry) == "schema":
        return "present"
    if entry[0].text == ".":  # The first dot of a spread.
        return find_schema(entry[3:], consts, seen)
    return "unknown" if entry[0].text == "[" else "absent"


# === CHECKS ===

LABEL = re.compile(r"\blabel\s*:\s*(['\"`])([^'\"`]*)\1", re.ASCII)

OPAQUE_PROMPT = "✗ prompt is fully dynamic (bare variable or call) — write a template literal at the agent() call site with the required blocks in literal text; per-item data can stay interpolated"  # ruff: ignore[line-too-long]
PARTIAL_PROMPT = "✗ required blocks not found in the statically visible text, and the dynamic parts can't be checked — move the blocks into literal text or a simple string const; per-item data can stay interpolated"  # ruff: ignore[line-too-long]
OPAQUE_OPTIONS = "✗ <output_contract> not found, and the options are too dynamic to tell whether `schema` is set — pass an object literal or a const object with `schema`, or add <output_contract>"  # ruff: ignore[line-too-long]


@dataclass(frozen=True)
class CallResult:
    """What is wrong with an agent() call.

    If the hook cannot tell which blocks are missing, unclear says why.
    """

    label: str
    prompt_source: str
    missing: list[Rule]
    unclear: str | None

    @property
    def is_denied(self) -> bool:
        """Whether the call must not run like this."""
        return self.unclear is not None or any(
            rule.level == "required" for rule in self.missing
        )


@dataclass(frozen=True)
class Verdict:
    """Whether a script can run, and what to tell Claude about it."""

    is_denied: bool = False
    text: str = ""


def has_block(prompt: str, tag: str) -> bool:
    """Return whether a block with this tag has enough content.

    Each block ends at its own first closing tag, so an empty block cannot
    borrow the content of a later one.
    """
    name = re.escape(tag)
    blocks = re.findall(
        rf"<{name}(?:\s[^>]*)?>(.*?)</{name}>", prompt, re.DOTALL
    )
    return any(len(block.strip()) >= MIN_CONTENT_CHARS for block in blocks)


def explain_unclear(
    prompt: Text, missing: list[Rule], schema: SchemaStatus
) -> str | None:
    """Return why the hook cannot tell what is missing, or None if it can."""
    required = [rule for rule in missing if rule.level == "required"]
    if not prompt.known.strip():
        return OPAQUE_PROMPT
    if required and prompt.is_partial:
        return PARTIAL_PROMPT
    if schema == "unknown" and any(rule.schema_counts for rule in required):
        return OPAQUE_OPTIONS
    return None


def check_call(call: Call, number: int, consts: Consts) -> CallResult:
    """Return what is wrong with an agent() call."""
    prompt = evaluate(call.arguments[0], consts)
    schema = find_schema(
        call.arguments[1] if call.arguments[1:] else [], consts
    )
    missing = [
        rule
        for rule in RULES
        if not any(has_block(prompt.known, tag) for tag in rule.tags)
        and not (rule.schema_counts and schema == "present")
    ]
    label = LABEL.search(call.sources[1]) if call.sources[1:] else None
    return CallResult(
        f"#{number}" if label is None else label[2],
        call.sources[0],
        missing,
        explain_unclear(prompt, missing, schema),
    )


def check_calls(source: str, tokens: list[Token], consts: Consts) -> Verdict:
    """Return the verdict on every agent() call of a script."""
    results = [
        check_call(call, number, consts)
        for number, call in enumerate(find_calls(source, tokens, "agent"), 1)
    ]
    denied = [result for result in results if result.is_denied]
    if denied:
        return Verdict(is_denied=True, text=build_denial(denied, len(results)))
    noted = [result for result in results if result.missing]
    return Verdict(text=build_note(noted)) if noted else Verdict()


def check_child(call: Call, consts: Consts, folder: Path) -> Verdict | None:
    """Return the verdict on the script that a workflow() call runs.

    Return None for a saved workflow and for a script that cannot be opened.
    """
    reference = call.arguments[0]
    entries = read_entries(reference)
    if entries is None and evaluate_fully(reference, consts) is not None:
        return None
    path = next(
        (
            evaluate_fully(entry[2:] or entry, consts)
            for entry in entries or []
            if get_key(entry) == "scriptPath"
        ),
        None,
    )
    if path is None:
        return Verdict(is_denied=True, text=build_unknown_child(call.source))
    script = read_script(folder / path)
    return None if script is None else check_script(script)


def check_script(source: str, folder: Path | None = None) -> Verdict:
    """Return the verdict on a script and the scripts that it runs.

    The folder is for paths in the script. Leave it out for a script that
    another one runs, because it cannot run more of them.
    """
    try:
        tokens, _ = read_tokens(source)
    except UnterminatedError as error:
        line = source.count("\n", 0, error.offset) + 1
        return Verdict(is_denied=True, text=build_unreadable(error.what, line))
    consts = find_consts(tokens)
    verdicts = [("agent() calls", check_calls(source, tokens, consts))]
    if folder is not None:
        for call in find_calls(source, tokens, "workflow"):
            verdict = check_child(call, consts, folder)
            if verdict is not None:
                verdicts.append((call.source, verdict))
    return merge(verdicts)


def merge(verdicts: list[tuple[str, Verdict]]) -> Verdict:
    """Return one verdict for several scripts, each with a name.

    One denial denies them all, and hides the notes about the others.
    """
    for is_denied in (True, False):
        texts = [
            f"[{name}] {verdict.text}" if len(verdicts) > 1 else verdict.text
            for name, verdict in verdicts
            if verdict.text and verdict.is_denied == is_denied
        ]
        if texts:
            return Verdict(is_denied, "\n\n".join(texts))
    return Verdict()


# === REPLIES ===

DENIAL_ADVICE = """Workflow subagents inherit nothing from your session, so each agent() prompt must carry the same contract blocks as an Agent dispatch — the required blocks are listed below. Fix the prompts in the script and relaunch.
Notes:
- The `schema` option already satisfies <output_contract>.
- Dynamic ${...} interpolation is allowed — the hook only checks that the
  required blocks appear in statically resolvable text (literal text or
  simple string consts)."""  # ruff: ignore[line-too-long]

VALID_PATTERN_EXAMPLE = r"""
Valid pattern — blocks static, data dynamic:
  const BASE = `<task>Review the file for bugs</task>
<grounding_rules>Cite file:line for every claim</grounding_rules>`
  pipeline(items, it => agent(`${BASE}\nFile: ${it.path}`, {schema: FINDINGS}))"""  # ruff: ignore[line-too-long]

TASK_SPECIFIC_CUE = """
Consider adding based on task type:
  - Coding or debugging: add <completeness_contract>, <verification_loop>, <missing_context_gating>
  - Review or adversarial review: add <dig_deeper_nudge>
  - Research or recommendation tasks: add <research_mode> and <citation_rules>
  - Write-capable tasks: add <action_safety> so the subagent stays narrow and avoids unrelated refactors"""  # ruff: ignore[line-too-long]


def format_preview(prompt_source: str) -> str:
    """Return the start of a prompt on one line, without its opening quote."""
    line = " ".join(prompt_source.split()).lstrip("'\"`+ ")
    if len(line) <= MAX_PREVIEW_CHARS:
        return line
    return f"{line[:MAX_PREVIEW_CHARS]}…"


def format_rule(rule: Rule) -> str:
    """Return the block that a rule asks for as text."""
    tags = " or ".join(f"<{tag}>" for tag in rule.tags)
    return f"{SYMBOLS[rule.level]} {tags} — {rule.description}"


def format_result(result: CallResult) -> str:
    """Return the problems of an agent() call under a heading."""
    preview = format_preview(result.prompt_source)
    problems = (
        [format_rule(rule) for rule in result.missing]
        if result.unclear is None
        else [result.unclear]
    )
    return "\n    ".join([
        f'  agent {result.label} — prompt preview: "{preview}":',
        *problems,
    ])


def build_denial(denied: list[CallResult], total: int) -> str:
    """Return why the script must not run, and how to fix it."""
    is_unclear = any(result.unclear is not None for result in denied)
    return "\n".join([
        (
            f"Workflow blocked: {len(denied)} of {total} agent() prompt(s) "
            "don't meet the subagent prompt contract.\n"
        ),
        f"{DENIAL_ADVICE}\n",
        *map(format_result, denied),
        *([VALID_PATTERN_EXAMPLE] if is_unclear else []),
        TASK_SPECIFIC_CUE,
    ])


def build_note(noted: list[CallResult]) -> str:
    """Return what the prompts of an allowed script could add."""
    return "\n".join([
        "Recommended blocks missing from some workflow agent() prompts:",
        *map(format_result, noted),
    ])


def build_unreadable(what: str, line: int) -> str:
    """Return why a script cannot be checked."""
    return (
        "Workflow blocked: the prompt validator could not read the script past "
        f"line {line} (unterminated {what}), so its agent() prompts can't be "
        "checked.\n\n"
        "If the script is valid JavaScript, the validator misread an "
        "expression near that line, most likely a regex literal containing a "
        "quote. Rewrite it as new RegExp('...') or move it out of the script, "
        "then relaunch."
    )


def build_unknown_child(call_source: str) -> str:
    """Return why the script of a workflow() call cannot be checked."""
    return (
        f"Workflow blocked: {call_source} runs a script the validator can't "
        "locate statically, so its agent() prompts can't be checked. Pass a "
        "saved workflow's name or {scriptPath: '<literal path>'}, then "
        "relaunch."
    )


def reply_to(verdict: Verdict) -> SyncHookJSONOutput:
    """Return the reply that gives Claude Code the verdict."""
    if verdict.is_denied:
        return {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": verdict.text,
            }
        }
    reply: SyncHookJSONOutput = {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "allow",
        }
    }
    if verdict.text:
        reply["hookSpecificOutput"]["additionalContext"] = verdict.text
    return reply


# === INPUT ===


def read_script(path: Path) -> str | None:
    """Return the text of a script file, or None if it cannot be opened."""
    try:
        return path.read_bytes().decode("utf-8-sig", "replace")
    except (OSError, ValueError):  # ValueError: the path has a null character.
        return None


def get_scripts(tool_input: object) -> list[tuple[str, str]]:
    """Return the name and text of each script in the input of the tool.

    With both fields, check both. The tool says that scriptPath wins, but Claude
    Code has been seen to run the other one.
    """
    if not isinstance(tool_input, dict):
        return []
    script = tool_input.get("script")
    path = tool_input.get("scriptPath")
    scripts = {
        "script": script if isinstance(script, str) else None,
        "scriptPath": read_script(Path(path))
        if isinstance(path, str)
        else None,
    }
    return [
        (f"tool_input.{field}", text)
        for field, text in scripts.items()
        if text is not None and text.strip()
    ]


def check(event: object) -> Verdict:
    """Return the verdict on the hook input."""
    if not isinstance(event, dict) or event.get("tool_name") != "Workflow":
        return Verdict()
    cwd = event.get("cwd")
    folder = Path(cwd if isinstance(cwd, str) else "")
    return merge([
        (name, check_script(text, folder))
        for name, text in get_scripts(event.get("tool_input"))
    ])


def main() -> None:
    """Read the hook input and print the reply.

    Input that cannot be read is allowed: a broken check must not stop every
    workflow.
    """
    try:
        text = sys.stdin.buffer.read().decode("utf-8-sig", "replace")
        verdict = check(json.loads(text))
    except (ValueError, RecursionError) as error:
        print(
            "[validate-workflow-prompts] Hook error, allowing by default: "
            f"{error!r}",
            file=sys.stderr,
        )
        verdict = Verdict()
    print(json.dumps(reply_to(verdict)))


if __name__ == "__main__":
    main()
