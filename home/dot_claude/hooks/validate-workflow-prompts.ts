/**
 * PreToolUse hook that validates dynamic-workflow scripts before they run.
 *
 * Self-contained: when Claude launches a Workflow with an inline `script`,
 * this scans every agent() call in that script and enforces the same required
 * XML structural blocks that validate-agent-prompt.py enforces on Agent tool
 * dispatches — so workflow subagents follow the same prompt contract as
 * regular subagents.
 *
 * The RULES below are intentionally a local copy (this file has no imports of
 * its own logic). They are kept in sync with validate-agent-prompt.py via the
 * SYNC(subagent-prompt-contract) tag — grep that id before changing either.
 *
 * WHY THIS EXISTS:
 * Workflow agent() spawns are `workflow-subagent` type and never trigger the
 * PreToolUse/Agent hook, so validate-agent-prompt.py has zero coverage over
 * them (verified empirically: a workflow whose prompts would be DENIED as
 * Agent dispatches ran all agents on attempt 1). The only interception point
 * is the Workflow tool call itself, which carries the full script as
 * `tool_input.script`. This hook gates that call: if any agent() prompt is
 * missing required blocks, it returns permissionDecision "deny" with a
 * per-agent breakdown Claude can fix, then relaunch.
 *
 * SCOPE — authored scripts only:
 * `tool_input.script` (inline) and `tool_input.scriptPath` (a re-run of an
 * edited script) are scanned, and when both are present, both are: the tool
 * schema says `scriptPath` takes precedence, while the CLI has been read to
 * run `script`, and checking every source is right either way. An empty
 * string counts as absent. Runs launched by `name` — saved or bundled
 * workflows such as /deep-research — carry no inspectable script and are
 * allowed unchanged, treated as already vetted.
 *
 * SCHEMA SATISFIES OUTPUT CONTRACT:
 * A call passing the `schema` option has a structured output contract by the
 * workflow API's own mechanism, so `schema` satisfies the <output_contract>
 * requirement even without the XML tag. Only a top-level key of the options
 * counts, in any spelling (`schema:`, quoted, shorthand), through an options
 * const or a spread of one; options too dynamic to read gate the call.
 *
 * STATIC-ANALYSIS LIMITS (fail-safe):
 * The prompts don't exist yet at PreToolUse time, so the hook approximates each
 * prompt string from source; "Prompt resolution" below says exactly what it
 * follows. A prompt it can't resolve at all (bare variable, `agent(build())`),
 * or one whose dynamic part could hold a required block that looks missing, is
 * reported unverifiable and gates the run rather than guessed. The tokenizer
 * tells a regex literal from division by the previous token (the standard
 * expression-position guess, applied the same way everywhere, including inside
 * template `${...}`). If it still hits an unterminated string/template/comment,
 * the script is unreadable: the run is gated like an unverifiable prompt, since
 * a misread could hide later calls.
 *
 * PIPELINE (read main() at the bottom first):
 *   readScripts         — narrow tool_input to every inspectable script source
 *   tokenize            — the one lexical pass; everything below reads tokens
 *   scanAgentCalls      — locate agent() calls (template `${...}` included);
 *                         split prompt tokens from options tokens
 *   collectConsts       — collect string/template/object const bindings
 *   validateCall        — resolve each prompt via resolvePromptText, then check
 *                         RULES (the schema option satisfies <output_contract>)
 *   scanWorkflowRefs    — find workflow({scriptPath}) children; each is
 *                         checked like the parent, one level deep
 *   buildDenyReason / buildRecommendedContext — compose the decision message
 *
 * FAIL-OPEN IS INTENTIONAL:
 * On a hook error (an exception or malformed input) the hook allows and logs
 * to stderr. A broken validator must not block all workflow launches. Do not
 * change this to fail-closed. A script file that can't be read is allowed
 * silently: the run can't load it either. A script the tokenizer can't read
 * is not a hook error: it is a verdict about the script, gated like an
 * unverifiable prompt (above).
 *
 * SOURCE OF TRUTH: chezmoi at
 *   ~/.local/share/chezmoi/home/dot_claude/hooks/validate-workflow-prompts.ts
 * Registration lives in chezmoi data, not settings.json directly:
 *   ~/.local/share/chezmoi/home/.chezmoidata/claude.toml (hooks.PreToolUse, matcher "Workflow")
 *
 * TESTING:
 *   echo '{"tool_name":"Workflow","tool_input":{"script":"agent(`verify this`, {})"}}' | bun ~/.claude/hooks/validate-workflow-prompts.ts
 *   # Expected: permissionDecision "deny", agent #1 — 3 required (✗) + 1 recommended (○) + task-specific cues
 */

import { readFileSync } from 'node:fs';
import { resolve } from 'node:path';
// Hook I/O types come from the SDK, so a format change fails typecheck. To
// refresh them after an SDK release: `bun update @anthropic-ai/claude-agent-sdk`
// then `bun run check`.
import type {
  PreToolUseHookInput,
  SyncHookJSONOutput,
} from '@anthropic-ai/claude-agent-sdk';

// ── Prompt contract ─────────────────────────────────────────────────
// SYNC(subagent-prompt-contract): keep RULES / MIN_TAG_CONTENT_LENGTH aligned
// with validate-agent-prompt.py. The canonical contract text is the
// <subagent_prompting> block in that file's PROMPT_GUIDE.
// The satisfiedBySchemaOption field is workflow-local (the Agent tool has no
// schema option) and is excluded from the alignment diff.

type RuleLevel = 'required' | 'recommended';

type ValidationRule = {
  tags: ReadonlyArray<string>;
  description: string;
  level: RuleLevel;
  /**
  Workflow-local: the `schema` option satisfies this rule (see SYNC note).
  */
  satisfiedBySchemaOption?: true;
};

const MIN_TAG_CONTENT_LENGTH = 10;

const RULES = [
  {
    tags: ['task'],
    level: 'required',
    description: 'the concrete job and context',
  },
  {
    tags: ['output_contract', 'structured_output_contract'],
    level: 'required',
    description: 'an exact specification appropriate to the task',
    satisfiedBySchemaOption: true,
  },
  {
    tags: ['grounding_rules', 'citation_rules'],
    level: 'required',
    description:
      'required for review, research, or anything that could drift into unsupported claims',
  },
  {
    tags: ['default_follow_through_policy'],
    level: 'recommended',
    description:
      'what the subagent should do by default instead of asking routine questions',
  },
] as const satisfies ReadonlyArray<ValidationRule>;

// ── Tokenizer ───────────────────────────────────────────────────────
// The script boundary: raw source becomes tokens exactly once, and every later
// stage reads tokens. String/template/comment/regex handling lives only here,
// so no stage can mistake a literal's contents for code. Deliberately not a
// full JS parser: it knows just enough lexical grammar to keep literals intact.

type TemplatePart =
  | { kind: 'text'; raw: string }
  | { kind: 'expr'; src: string; tokens: ReadonlyArray<Token> };

type Token = { start: number; end: number } & (
  | { kind: 'ident'; text: string }
  | { kind: 'punct'; text: string }
  | { kind: 'string'; body: string }
  | { kind: 'template'; parts: ReadonlyArray<TemplatePart> }
  | { kind: 'regex' }
  | { kind: 'number' }
);

type Unterminated = { what: 'string' | 'template' | 'comment'; line: number };

type TokenizeResult =
  | { ok: true; tokens: ReadonlyArray<Token> }
  | { ok: false; unterminated: Unterminated };

const IDENT_START = /[A-Za-z_$]/;
const IDENT_PART = /[\w$]/;

// A `/` starts a regex literal only in expression position: at the start, or
// after a token that can't end an expression (one of these chars, or one of
// these keywords). Everything else is division.
const REGEX_PRECEDER_CHARS = '([{,;:=!&|?+-*/%^~<>';
const REGEX_PRECEDER_KEYWORDS = new Set([
  'return',
  'throw',
  'typeof',
  'instanceof',
  'in',
  'of',
  'new',
  'delete',
  'void',
  'do',
  'else',
  'yield',
  'await',
  'case',
]);

function canStartRegex(prev: Token | undefined): boolean {
  if (prev === undefined) {
    return true;
  }
  if (prev.kind === 'punct') {
    return REGEX_PRECEDER_CHARS.includes(prev.text);
  }
  return prev.kind === 'ident' && REGEX_PRECEDER_KEYWORDS.has(prev.text);
}

// Internal to tokenize(): thrown where a literal runs off its end, converted
// to a TokenizeResult at the boundary.
class UnterminatedLiteral extends Error {
  constructor(
    readonly what: Unterminated['what'],
    readonly at: number,
  ) {
    super(`unterminated ${what}`);
  }
}

/**
Index just past the identifier whose first char is at `start`.
*/
function scanIdent(src: string, start: number): number {
  let i = start + 1;
  while (i < src.length && IDENT_PART.test(src.charAt(i))) {
    i++;
  }
  return i;
}

/**
Index just past the quoted string opening at `start`. A raw newline ends a
quoted string in JS, so reaching one (or the end) means unterminated.
*/
function endOfString(src: string, start: number, quote: string): number {
  let i = start + 1;
  while (i < src.length) {
    const c = src.charAt(i);
    if (c === '\\') {
      i += 2;
      continue;
    }
    if (c === quote) {
      return i + 1;
    }
    if (c === '\n') {
      break;
    }
    i++;
  }
  throw new UnterminatedLiteral('string', start);
}

/**
Index just past the regex literal opening at `start`, or undefined when the
line ends first: regexes can't span lines, so that `/` was division.
*/
function endOfRegex(src: string, start: number): number | undefined {
  let i = start + 1;
  let isInClass = false;
  while (i < src.length) {
    const c = src.charAt(i);
    if (c === '\\') {
      i += 2;
      continue;
    }
    if (c === '\n') {
      return undefined;
    }
    if (c === '[') {
      isInClass = true;
    } else if (c === ']') {
      isInClass = false;
    } else if (c === '/' && !isInClass) {
      i++;
      while (i < src.length && IDENT_PART.test(src.charAt(i))) {
        i++; // flags
      }
      return i;
    }
    i++;
  }
  return undefined;
}

function lexTemplate(src: string, start: number): Token {
  const parts: Array<TemplatePart> = [];
  let raw = '';
  let i = start + 1;
  while (i < src.length) {
    const c = src.charAt(i);
    if (c === '\\') {
      raw += src.slice(i, i + 2);
      i += 2;
      continue;
    }
    if (c === '`') {
      parts.push({ kind: 'text', raw });
      return { kind: 'template', parts, start, end: i + 1 };
    }
    if (c === '$' && src.charAt(i + 1) === '{') {
      parts.push({ kind: 'text', raw });
      raw = '';
      const expr = lex(src, i + 2, true);
      parts.push({
        kind: 'expr',
        src: src.slice(i + 2, expr.end - 1),
        tokens: expr.tokens,
      });
      i = expr.end;
      continue;
    }
    raw += c;
    i++;
  }
  throw new UnterminatedLiteral('template', start);
}

/**
Tokenize from `start`. As a template `${...}` body (`isTemplateExpr`), stop
just past the `}` that closes it; otherwise run to the end of the source.
*/
function lex(
  src: string,
  start: number,
  isTemplateExpr: boolean,
): { tokens: Array<Token>; end: number } {
  const tokens: Array<Token> = [];
  let braceDepth = 0;
  let i = start;
  while (i < src.length) {
    const c = src.charAt(i);
    const next = src.charAt(i + 1);
    if (/\s/.test(c)) {
      i++;
      continue;
    }
    if (c === '/' && next === '/') {
      const newline = src.indexOf('\n', i);
      i = newline === -1 ? src.length : newline;
      continue;
    }
    if (c === '/' && next === '*') {
      const close = src.indexOf('*/', i + 2);
      if (close === -1) {
        throw new UnterminatedLiteral('comment', i);
      }
      i = close + 2;
      continue;
    }
    if (c === '"' || c === "'") {
      const end = endOfString(src, i, c);
      tokens.push({
        kind: 'string',
        body: src.slice(i + 1, end - 1),
        start: i,
        end,
      });
      i = end;
      continue;
    }
    if (c === '`') {
      const token = lexTemplate(src, i);
      tokens.push(token);
      i = token.end;
      continue;
    }
    if (c === '/' && canStartRegex(tokens.at(-1))) {
      const end = endOfRegex(src, i);
      if (end !== undefined) {
        tokens.push({ kind: 'regex', start: i, end });
        i = end;
        continue;
      }
    }
    if (IDENT_START.test(c)) {
      const end = scanIdent(src, i);
      tokens.push({ kind: 'ident', text: src.slice(i, end), start: i, end });
      i = end;
      continue;
    }
    if (/\d/.test(c) || (c === '.' && /\d/.test(next))) {
      let end = i + 1;
      while (end < src.length && /[\w.]/.test(src.charAt(end))) {
        end++;
      }
      tokens.push({ kind: 'number', start: i, end });
      i = end;
      continue;
    }
    if (isTemplateExpr && c === '}' && braceDepth === 0) {
      return { tokens, end: i + 1 };
    }
    if (c === '{') {
      braceDepth++;
    } else if (c === '}') {
      braceDepth--;
    }
    tokens.push({ kind: 'punct', text: c, start: i, end: i + 1 });
    i++;
  }
  if (isTemplateExpr) {
    throw new UnterminatedLiteral('template', start);
  }
  return { tokens, end: i };
}

function tokenize(src: string): TokenizeResult {
  try {
    return { ok: true, tokens: lex(src, 0, false).tokens };
  } catch (error) {
    if (!(error instanceof UnterminatedLiteral)) {
      throw error;
    }
    const line = src.slice(0, error.at).split('\n').length;
    return { ok: false, unterminated: { what: error.what, line } };
  }
}

// ── Token helpers ───────────────────────────────────────────────────

function isPunct(token: Token | undefined, text: string): boolean {
  return token?.kind === 'punct' && token.text === text;
}

// Excludes member accesses like `x.agent(` or `x.schema`: after a `.`, an
// identifier is a property, not a free reference.
function isMemberAt(tokens: ReadonlyArray<Token>, index: number): boolean {
  return isPunct(tokens[index - 1], '.');
}

const OPENERS = '([{';
const CLOSERS = ')]}';

/**
Index of the bracket that closes the one opening at `open`, or the token count
when the source ends first.
*/
function closingIndex(tokens: ReadonlyArray<Token>, open: number): number {
  let depth = 0;
  for (let k = open; k < tokens.length; k++) {
    const token = tokens[k];
    if (token?.kind !== 'punct') {
      continue;
    }
    if (OPENERS.includes(token.text)) {
      depth++;
    } else if (CLOSERS.includes(token.text)) {
      depth--;
      if (depth === 0) {
        return k;
      }
    }
  }
  return tokens.length;
}

/**
Split an argument list at its top-level commas.
*/
function splitArgs(tokens: ReadonlyArray<Token>): Array<ReadonlyArray<Token>> {
  const args: Array<ReadonlyArray<Token>> = [];
  let depth = 0;
  let from = 0;
  for (const [k, token] of tokens.entries()) {
    if (token.kind !== 'punct') {
      continue;
    }
    if (OPENERS.includes(token.text)) {
      depth++;
    } else if (CLOSERS.includes(token.text)) {
      depth--;
    } else if (depth === 0 && token.text === ',') {
      args.push(tokens.slice(from, k));
      from = k + 1;
    }
  }
  args.push(tokens.slice(from));
  return args;
}

function sourceOf(src: string, tokens: ReadonlyArray<Token>): string {
  const first = tokens[0];
  const last = tokens.at(-1);
  return first && last ? src.slice(first.start, last.end) : '';
}

/**
Every token list in the script: the top level plus each template `${...}` body,
recursively, so calls nested inside template interpolation are seen too.
*/
function tokenLists(tokens: ReadonlyArray<Token>): Array<ReadonlyArray<Token>> {
  const lists: Array<ReadonlyArray<Token>> = [tokens];
  for (const token of tokens) {
    if (token.kind !== 'template') {
      continue;
    }
    for (const part of token.parts) {
      if (part.kind === 'expr') {
        lists.push(...tokenLists(part.tokens));
      }
    }
  }
  return lists;
}

// ── Script scanning ─────────────────────────────────────────────────
// Locates every free `agent(` call, wherever it sits (nested in
// parallel()/pipeline()/.map(), another call's arguments, or a template
// interpolation), and splits its prompt argument from its options.

type AgentCall = {
  promptTokens: ReadonlyArray<Token>;
  promptSrc: string;
  optsTokens: ReadonlyArray<Token>;
  label: string;
};

function extractLabel(optsSrc: string, fallback: string): string {
  const match = /\blabel\s*:\s*(['"`])([^'"`]*)\1/.exec(optsSrc);
  return match?.[2] ?? fallback;
}

type ObjectEntry =
  | { kind: 'property'; key: string; value: ReadonlyArray<Token> }
  | { kind: 'spread'; value: ReadonlyArray<Token> }
  | { kind: 'computed' }
  | { kind: 'other' };

/**
The top-level entries of an object literal spanning all of `tokens`, or
undefined when `tokens` isn't one. A key is an identifier or a quoted string;
shorthand `{name}` is a property whose value is the name itself.
*/
function objectEntries(
  tokens: ReadonlyArray<Token>,
): Array<ObjectEntry> | undefined {
  if (
    !isPunct(tokens[0], '{') ||
    closingIndex(tokens, 0) !== tokens.length - 1
  ) {
    return undefined;
  }
  const entries = splitArgs(tokens.slice(1, -1)).filter(
    entry => entry.length > 0, // trailing comma
  );
  return entries.map((entry): ObjectEntry => {
    const [first, second] = entry;
    if (isPunct(first, '.')) {
      // `...spread`: the three dots are separate punct tokens.
      return { kind: 'spread', value: entry.slice(3) };
    }
    if (isPunct(first, '[')) {
      return { kind: 'computed' };
    }
    const key =
      first?.kind === 'ident' ? first.text
      : first?.kind === 'string' ? first.body
      : undefined;
    if (key === undefined) {
      return { kind: 'other' };
    }
    if (second === undefined && first?.kind === 'ident') {
      return { kind: 'property', key, value: entry };
    }
    return isPunct(second, ':') ?
        { kind: 'property', key, value: entry.slice(2) }
      : { kind: 'other' };
  });
}

type SchemaOption = 'present' | 'absent' | 'unknown';

/**
 * Whether an agent() options argument sets `schema`. Reads only the object's
 * own top-level keys: the documented options (label, phase, schema, model,
 * effort, isolation, agentType) nest nothing but the schema value itself. Every
 * key spelling counts (`schema:`, `'schema':`, `"schema":`, shorthand
 * `{schema}`); an options const, or a spread of one, is followed. Anything
 * else dynamic (a call, an unknown name, a computed key) is 'unknown'.
 */
function schemaOption(
  optsTokens: ReadonlyArray<Token>,
  consts: Map<string, ConstValue>,
  seen: ReadonlySet<string>,
): SchemaOption {
  const [first] = optsTokens;
  if (first === undefined) {
    return 'absent';
  }
  if (optsTokens.length === 1 && first.kind === 'ident') {
    const value = consts.get(first.text);
    return value?.kind === 'object' && !seen.has(first.text) ?
        schemaOption(value.tokens, consts, new Set(seen).add(first.text))
      : 'unknown';
  }
  const entries = objectEntries(optsTokens);
  if (entries === undefined) {
    return 'unknown';
  }
  let result: SchemaOption = 'absent';
  for (const entry of entries) {
    if (entry.kind === 'property' && entry.key === 'schema') {
      return 'present';
    }
    if (entry.kind === 'spread') {
      const spread = schemaOption(entry.value, consts, seen);
      if (spread === 'present') {
        return 'present';
      }
      if (spread === 'unknown') {
        result = 'unknown';
      }
    } else if (entry.kind === 'computed') {
      result = 'unknown';
    }
  }
  return result;
}

function scanAgentCalls(
  src: string,
  tokens: ReadonlyArray<Token>,
): Array<AgentCall> {
  const calls: Array<AgentCall> = [];
  for (const list of tokenLists(tokens)) {
    for (const [k, token] of list.entries()) {
      if (
        token.kind !== 'ident' ||
        token.text !== 'agent' ||
        isMemberAt(list, k) ||
        !isPunct(list[k + 1], '(')
      ) {
        continue;
      }
      const [promptTokens = [], optsTokens = []] = splitArgs(
        list.slice(k + 2, closingIndex(list, k + 1)),
      );
      calls.push({
        promptTokens,
        promptSrc: sourceOf(src, promptTokens),
        optsTokens,
        label: extractLabel(sourceOf(src, optsTokens), `#${calls.length + 1}`),
      });
    }
  }
  return calls;
}

// ── Prompt resolution ───────────────────────────────────────────────
// The prompts don't exist yet at PreToolUse time — the script hasn't run. To
// judge them we approximate what each first-argument expression evaluates to.
// At the agent() call site, a bare `NAME` operand or a `${NAME}` interpolation
// resolves to a simple string/template `const`. Inside a const's initializer,
// only template `${NAME}` is followed (transitively, with a cycle guard); a
// bare `NAME` operand there ends collection, and the rest of that const counts
// as unresolved. Best-effort, not sound: resolution is scope-flat (last
// same-named const wins). Anything unresolved is tracked so a possibly-present
// required block is never reported as confidently missing.

// A collected `const` value. A text const holds the leading literal operands
// of its initializer's `+` chain: a quoted part is used verbatim (its `${...}`
// is not interpolated); a template part has its `${NAME}` expanded against
// other consts during resolution; `hasUnresolved` marks a non-literal operand
// (call, identifier, …) that ended collection, whose text is unknown. An
// object const holds its object literal's tokens, for agent() options.
type ConstPart =
  | { kind: 'string'; body: string }
  | { kind: 'template'; parts: ReadonlyArray<TemplatePart> };
type TextConst = {
  kind: 'text';
  parts: ReadonlyArray<ConstPart>;
  hasUnresolved: boolean;
};
type ObjectConst = { kind: 'object'; tokens: ReadonlyArray<Token> };
type ConstValue = TextConst | ObjectConst;

/**
 * Collect top-level `const NAME = <string|template literal> [+ ...]` and
 * `const NAME = { ... }` bindings. `let` is excluded (reassignable → the
 * captured value may not be the one that runs).
 */
function collectConsts(tokens: ReadonlyArray<Token>): Map<string, ConstValue> {
  const consts = new Map<string, ConstValue>();
  for (const [k, token] of tokens.entries()) {
    const name = tokens[k + 1];
    if (
      token.kind !== 'ident' ||
      token.text !== 'const' ||
      name?.kind !== 'ident' ||
      !isPunct(tokens[k + 2], '=')
    ) {
      continue;
    }
    if (isPunct(tokens[k + 3], '{')) {
      const close = closingIndex(tokens, k + 3);
      consts.set(name.text, {
        kind: 'object',
        tokens: tokens.slice(k + 3, close + 1),
      });
      continue;
    }
    const parts: Array<ConstPart> = [];
    let hasUnresolved = false;
    for (let p = k + 3; ; p += 2) {
      const operand = tokens[p];
      if (operand?.kind === 'string') {
        parts.push({ kind: 'string', body: operand.body });
      } else if (operand?.kind === 'template') {
        parts.push({ kind: 'template', parts: operand.parts });
      } else {
        hasUnresolved = true;
        break;
      }
      if (!isPunct(tokens[p + 1], '+')) {
        break;
      }
    }
    if (parts.length > 0) {
      consts.set(name.text, { kind: 'text', parts, hasUnresolved });
    }
  }
  return consts;
}

type Resolved = { text: string; hasUnresolved: boolean };

/**
 * Resolve the string a prompt expression produces: concatenate string/template
 * literals and any bare `NAME` / `${NAME}` that names a string/template const.
 * Literal `${...}` inside single/double quotes is NOT interpolated (JS doesn't
 * either). `hasUnresolved` is set when a dynamic value (unknown identifier, call,
 * or dynamic `${expr}`) contributes, so callers can avoid a confident "missing"
 * verdict.
 */
function resolvePromptText(
  tokens: ReadonlyArray<Token>,
  consts: Map<string, ConstValue>,
): Resolved {
  let text = '';
  let hasUnresolved = false;
  for (const [k, token] of tokens.entries()) {
    if (token.kind === 'string') {
      text += token.body;
    } else if (token.kind === 'template') {
      const inner = resolveTemplate(token.parts, consts, new Set());
      text += inner.text;
      hasUnresolved ||= inner.hasUnresolved;
    } else if (token.kind === 'ident' && !isMemberAt(tokens, k)) {
      const value = consts.get(token.text);
      if (value?.kind === 'text' && !isPunct(tokens[k + 1], '(')) {
        const resolved = resolveConst(value, consts, new Set([token.text]));
        text += resolved.text;
        hasUnresolved ||= resolved.hasUnresolved;
      } else if (token.text !== 'undefined' && token.text !== 'null') {
        hasUnresolved = true;
      }
    }
  }
  return { text, hasUnresolved };
}

/**
 * Resolve a template's parts against known consts, transitively (a referenced
 * template const is itself resolved). `seen` guards reference cycles. A dynamic
 * `${expr}` or unknown/cyclic name contributes nothing and sets `hasUnresolved`.
 */
function resolveTemplate(
  parts: ReadonlyArray<TemplatePart>,
  consts: Map<string, ConstValue>,
  seen: ReadonlySet<string>,
): Resolved {
  let text = '';
  let hasUnresolved = false;
  for (const part of parts) {
    if (part.kind === 'text') {
      text += part.raw;
      continue;
    }
    const name = part.src.trim();
    const value =
      /^[A-Za-z_$][\w$]*$/.test(name) ? consts.get(name) : undefined;
    if (value?.kind === 'text' && !seen.has(name)) {
      const nested = resolveConst(value, consts, new Set(seen).add(name));
      text += nested.text;
      hasUnresolved ||= nested.hasUnresolved;
    } else {
      hasUnresolved = true;
    }
  }
  return { text, hasUnresolved };
}

/**
 * Resolve a collected const to the text it contributes. A quoted part is
 * literal; a template part has its `${NAME}` expanded against other consts. A
 * non-literal operand in the initializer propagates as `hasUnresolved`.
 */
function resolveConst(
  value: TextConst,
  consts: Map<string, ConstValue>,
  seen: ReadonlySet<string>,
): Resolved {
  let text = '';
  let hasUnresolved = value.hasUnresolved;
  for (const part of value.parts) {
    if (part.kind === 'string') {
      text += part.body;
      continue;
    }
    const inner = resolveTemplate(part.parts, consts, seen);
    text += inner.text;
    hasUnresolved ||= inner.hasUnresolved;
  }
  return { text, hasUnresolved };
}

// ── Sub-workflows ───────────────────────────────────────────────────
// `workflow(nameOrRef, args?)` runs another workflow inline: a saved one by
// name, or a script file by `{scriptPath}`. A named one is out of scope, as a
// Workflow launch by name is; a script file is checked like the parent.

type WorkflowRef =
  | { kind: 'name' }
  | { kind: 'path'; path: string; src: string }
  | { kind: 'dynamic'; src: string };

/**
The fully static string `tokens` evaluate to, or undefined.
*/
function staticString(
  tokens: ReadonlyArray<Token>,
  consts: Map<string, ConstValue>,
): string | undefined {
  if (tokens.length === 0) {
    return undefined;
  }
  const { text, hasUnresolved } = resolvePromptText(tokens, consts);
  return hasUnresolved ? undefined : text;
}

function workflowRef(
  arg: ReadonlyArray<Token>,
  consts: Map<string, ConstValue>,
  src: string,
): WorkflowRef {
  if (staticString(arg, consts) !== undefined) {
    return { kind: 'name' };
  }
  const scriptPath = objectEntries(arg)?.find(
    entry => entry.kind === 'property' && entry.key === 'scriptPath',
  );
  const path =
    scriptPath?.kind === 'property' ?
      staticString(scriptPath.value, consts)
    : undefined;
  return path === undefined ?
      { kind: 'dynamic', src }
    : { kind: 'path', path, src };
}

function scanWorkflowRefs(
  src: string,
  tokens: ReadonlyArray<Token>,
  consts: Map<string, ConstValue>,
): Array<WorkflowRef> {
  const refs: Array<WorkflowRef> = [];
  for (const list of tokenLists(tokens)) {
    for (const [k, token] of list.entries()) {
      if (
        token.kind !== 'ident' ||
        token.text !== 'workflow' ||
        isMemberAt(list, k) ||
        !isPunct(list[k + 1], '(')
      ) {
        continue;
      }
      const close = closingIndex(list, k + 1);
      const [arg = []] = splitArgs(list.slice(k + 2, close));
      const callSrc = sourceOf(src, list.slice(k, close + 1));
      refs.push(workflowRef(arg, consts, callSrc));
    }
  }
  return refs;
}

// ── Validation ──────────────────────────────────────────────────────

type UnverifiableReason = 'opaque' | 'unresolved' | 'opaque-options';

type CallResult =
  | {
      kind: 'unverifiable';
      reason: UnverifiableReason;
      label: string;
      promptSrc: string;
    }
  | {
      kind: 'checked';
      label: string;
      promptSrc: string;
      missingRequired: ReadonlyArray<ValidationRule>;
      missingRecommended: ReadonlyArray<ValidationRule>;
    };

function escapeRegExp(value: string): string {
  return value.replaceAll(/[.*+?^${}()|[\]\\]/g, String.raw`\$&`);
}

function hasAnyTagWithContent(
  prompt: string,
  tags: ReadonlyArray<string>,
): boolean {
  return tags.some(tag => {
    // Each block's content ends at its own first closing tag, so an empty
    // block can't borrow a later block's content; the length gate counts
    // trimmed content, so padding doesn't satisfy it. The tag is escaped so
    // a future metacharacter tag can't corrupt the pattern.
    const esc = escapeRegExp(tag);
    const blocks = prompt.matchAll(
      new RegExp(String.raw`<${esc}(?:\s[^>]*)?>([\s\S]*?)<\/${esc}>`, 'g'),
    );
    return blocks.some(
      ([, content = '']) => content.trim().length >= MIN_TAG_CONTENT_LENGTH,
    );
  });
}

function validateCall(
  call: AgentCall,
  consts: Map<string, ConstValue>,
): CallResult {
  const schema = schemaOption(call.optsTokens, consts, new Set());
  const base = { label: call.label, promptSrc: call.promptSrc };
  const { text, hasUnresolved } = resolvePromptText(call.promptTokens, consts);

  // Nothing statically visible (bare variable, or a call like `agent(build())`).
  if (!text.trim()) {
    return { kind: 'unverifiable', reason: 'opaque', ...base };
  }

  const missing = RULES.filter((rule: ValidationRule) => {
    if (hasAnyTagWithContent(text, rule.tags)) {
      return false;
    }
    if (schema === 'present' && rule.satisfiedBySchemaOption) {
      return false;
    }
    return true;
  });
  const missingRequired = missing.filter(rule => rule.level === 'required');

  // A required block looks absent, but part of the prompt is dynamic and could
  // contain it — don't claim it's missing; ask for it to be made resolvable.
  if (hasUnresolved && missingRequired.length > 0) {
    return { kind: 'unverifiable', reason: 'unresolved', ...base };
  }

  // A block only `schema` could supply is absent, and the options are too
  // dynamic to tell whether `schema` is set.
  if (
    schema === 'unknown' &&
    missingRequired.some(
      (rule: ValidationRule) => rule.satisfiedBySchemaOption === true,
    )
  ) {
    return { kind: 'unverifiable', reason: 'opaque-options', ...base };
  }

  return {
    kind: 'checked',
    ...base,
    missingRequired,
    missingRecommended: missing.filter(rule => rule.level === 'recommended'),
  };
}

// ── Message formatting ──────────────────────────────────────────────

const LEVEL_MARKER: Record<RuleLevel, string> = {
  required: '✗',
  recommended: '○',
};

const TASK_SPECIFIC_CUE = `
Consider adding based on task type:
  - Coding or debugging: add <completeness_contract>, <verification_loop>, <missing_context_gating>
  - Review or adversarial review: add <dig_deeper_nudge>
  - Research or recommendation tasks: add <research_mode> and <citation_rules>
  - Write-capable tasks: add <action_safety> so the subagent stays narrow and avoids unrelated refactors`;

// Shown only when a prompt failed as unverifiable — a resolvability failure
// is fixed by restructuring, and one concrete pattern beats prose.
const VALID_PATTERN_EXAMPLE = `
Valid pattern — blocks static, data dynamic:
  const BASE = \`<task>Review the file for bugs</task>
<grounding_rules>Cite file:line for every claim</grounding_rules>\`
  pipeline(items, it => agent(\`\${BASE}\\nFile: \${it.path}\`, {schema: FINDINGS}))`;

const CALL_INDENT = ' '.repeat(4);
const PREVIEW_LEN = 60;

function preview(promptSrc: string): string {
  const flat = promptSrc
    .replaceAll(/\s+/g, ' ')
    .replace(/^['"`+\s]+/, '')
    .trim();
  return flat.length > PREVIEW_LEN ? `${flat.slice(0, PREVIEW_LEN)}…` : flat;
}

function formatRule(rule: ValidationRule, indent: string): string {
  const tags = rule.tags.map(t => `<${t}>`).join(' or ');
  return `${indent}${LEVEL_MARKER[rule.level]} ${tags} — ${rule.description}`;
}

function denyHeader(failing: number, total: number): string {
  return (
    `Workflow blocked: ${failing} of ${total} agent() prompt(s) don't meet the subagent prompt contract.\n\n` +
    `Workflow subagents inherit nothing from your session, so each agent() prompt ` +
    `must carry the same contract blocks as an Agent dispatch — the required blocks ` +
    `are listed below. Fix the prompts in the script and relaunch.\n` +
    `Notes:\n` +
    `- The \`schema\` option already satisfies <output_contract>.\n` +
    `- Dynamic \${...} interpolation is allowed — the hook only checks that the\n` +
    `  required blocks appear in statically resolvable text (literal text or\n` +
    `  simple string consts).`
  );
}

const UNVERIFIABLE_MESSAGE: Record<UnverifiableReason, string> = {
  opaque:
    '✗ prompt is fully dynamic (bare variable or call) — write a template literal at the agent() call site with the required blocks in literal text; per-item data can stay interpolated',
  unresolved:
    "✗ required blocks not found in the statically visible text, and the dynamic parts can't be checked — move the blocks into literal text or a simple string const; per-item data can stay interpolated",
  'opaque-options':
    '✗ <output_contract> not found, and the options are too dynamic to tell whether `schema` is set — pass an object literal or a const object with `schema`, or add <output_contract>',
};

function formatCall(result: CallResult): string {
  const heading = `  agent ${result.label} — prompt preview: "${preview(result.promptSrc)}":`;
  if (result.kind === 'unverifiable') {
    return `${heading}\n${CALL_INDENT}${UNVERIFIABLE_MESSAGE[result.reason]}`;
  }
  const lines = [...result.missingRequired, ...result.missingRecommended].map(
    rule => formatRule(rule, CALL_INDENT),
  );
  return [heading, ...lines].join('\n');
}

function buildDenyReason(
  failing: ReadonlyArray<CallResult>,
  total: number,
): string {
  const isUnverifiable = failing.some(result => result.kind === 'unverifiable');
  return [
    denyHeader(failing.length, total),
    '',
    ...failing.map(result => formatCall(result)),
    ...(isUnverifiable ? [VALID_PATTERN_EXAMPLE] : []),
    TASK_SPECIFIC_CUE,
  ].join('\n');
}

// The tokenizer hit an unterminated literal. Either the script is invalid
// JavaScript (the run would fail anyway) or the validator misread it; either
// way no agent() call past that point could be checked, so the run is gated,
// like any unverifiable prompt, rather than waved through.
function buildUnreadableReason({ what, line }: Unterminated): string {
  return (
    `Workflow blocked: the prompt validator could not read the script past line ${line} ` +
    `(unterminated ${what}), so its agent() prompts can't be checked.\n\n` +
    `If the script is valid JavaScript, the validator misread an expression near that ` +
    `line, most likely a regex literal containing a quote. Rewrite it as ` +
    `new RegExp('...') or move it out of the script, then relaunch.`
  );
}

function buildDynamicWorkflowReason(src: string): string {
  return (
    `Workflow blocked: ${src} runs a script the validator can't locate ` +
    `statically, so its agent() prompts can't be checked. Pass a saved ` +
    `workflow's name or {scriptPath: '<literal path>'}, then relaunch.`
  );
}

function buildRecommendedContext(soft: ReadonlyArray<CallResult>): string {
  return [
    'Recommended blocks missing from some workflow agent() prompts:',
    ...soft.map(result => formatCall(result)),
  ].join('\n');
}

// ── Hook I/O & entrypoint ───────────────────────────────────────────

function allow(additionalContext?: string): SyncHookJSONOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'allow',
      ...(additionalContext && { additionalContext }),
    },
  };
}

function deny(reason: string): SyncHookJSONOutput {
  return {
    hookSpecificOutput: {
      hookEventName: 'PreToolUse',
      permissionDecision: 'deny',
      permissionDecisionReason: reason,
    },
  };
}

function respond(result: SyncHookJSONOutput): void {
  console.log(JSON.stringify(result));
}

type Verdict =
  | { decision: 'allow'; context?: string }
  | { decision: 'deny'; reason: string };

type ScriptSource = { field: 'script' | 'scriptPath'; text: string };

// tool_input is intentionally read as `unknown` and narrowed here rather than
// typed as the SDK `WorkflowInput`: the script string is security-gated, so it
// must be validated at runtime, not merely asserted.
function readScripts(toolInput: unknown): Array<ScriptSource> {
  if (typeof toolInput !== 'object' || toolInput === null) {
    return [];
  }
  const sources: Array<ScriptSource> = [];
  if ('script' in toolInput && typeof toolInput.script === 'string') {
    sources.push({ field: 'script', text: toolInput.script });
  }
  if ('scriptPath' in toolInput && typeof toolInput.scriptPath === 'string') {
    try {
      sources.push({
        field: 'scriptPath',
        text: readFileSync(toolInput.scriptPath, 'utf8'),
      });
    } catch {
      // unreadable → the run can't load it either; out of scope, fail open
    }
  }
  // A launch by name (saved/bundled) carries no source: out of scope.
  return sources.filter(source => source.text.trim() !== '');
}

type LabeledVerdict = { label: string; verdict: Verdict };

/**
Merge verdicts: any deny denies. With more than one, each message is prefixed
with its label so the reader can tell the sources apart.
*/
function mergeVerdicts(items: ReadonlyArray<LabeledVerdict>): Verdict {
  const show = (label: string, message: string): string =>
    items.length > 1 ? `[${label}] ${message}` : message;
  const denials = items.flatMap(({ label, verdict }) =>
    verdict.decision === 'deny' ? [show(label, verdict.reason)] : [],
  );
  if (denials.length > 0) {
    return { decision: 'deny', reason: denials.join('\n\n') };
  }
  const contexts = items.flatMap(({ label, verdict }) =>
    verdict.decision === 'allow' && verdict.context ?
      [show(label, verdict.context)]
    : [],
  );
  return contexts.length > 0 ?
      { decision: 'allow', context: contexts.join('\n\n') }
    : { decision: 'allow' };
}

function evaluateCalls(
  calls: ReadonlyArray<AgentCall>,
  consts: Map<string, ConstValue>,
): Verdict {
  const results = calls.map(call => validateCall(call, consts));
  const failing = results.filter(
    result =>
      result.kind === 'unverifiable' || result.missingRequired.length > 0,
  );
  if (failing.length > 0) {
    return {
      decision: 'deny',
      reason: buildDenyReason(failing, calls.length),
    };
  }
  const soft = results.filter(
    result => result.kind === 'checked' && result.missingRecommended.length > 0,
  );
  return soft.length > 0 ?
      { decision: 'allow', context: buildRecommendedContext(soft) }
    : { decision: 'allow' };
}

// Reads a sub-workflow's script file; undefined when it can't be read (the
// run can't load it either, so there is nothing to check).
type ScriptLoader = (path: string) => string | undefined;

/**
 * Pure decision core: one script source in, a verdict out. With a loader, each
 * `workflow({scriptPath})` child is checked too, one level deep (a nested
 * workflow() inside a child throws at run time). Hook JSON and fail-open
 * handling stay in main().
 */
function evaluateScript(script: string, loadScript?: ScriptLoader): Verdict {
  const lexed = tokenize(script);
  if (!lexed.ok) {
    return {
      decision: 'deny',
      reason: buildUnreadableReason(lexed.unterminated),
    };
  }
  const consts = collectConsts(lexed.tokens);
  const items: Array<LabeledVerdict> = [
    {
      label: 'agent() calls',
      verdict: evaluateCalls(scanAgentCalls(script, lexed.tokens), consts),
    },
  ];
  if (loadScript) {
    for (const ref of scanWorkflowRefs(script, lexed.tokens, consts)) {
      if (ref.kind === 'dynamic') {
        items.push({
          label: ref.src,
          verdict: {
            decision: 'deny',
            reason: buildDynamicWorkflowReason(ref.src),
          },
        });
      } else if (ref.kind === 'path') {
        const child = loadScript(ref.path);
        if (child !== undefined) {
          items.push({ label: ref.src, verdict: evaluateScript(child) });
        }
      }
    }
  }
  return mergeVerdicts(items);
}

function toHookOutput(verdict: Verdict): SyncHookJSONOutput {
  return verdict.decision === 'deny' ?
      deny(verdict.reason)
    : allow(verdict.context);
}

// The envelope is narrowed at runtime for the same reason as tool_input in
// readScripts: JSON.parse returns `any`, and this input gates a security
// decision, so it must be validated, not asserted.
function isWorkflowHookInput(
  input: unknown,
): input is PreToolUseHookInput & { tool_name: 'Workflow' } {
  return (
    typeof input === 'object' &&
    input !== null &&
    'tool_name' in input &&
    input.tool_name === 'Workflow'
  );
}

async function main(): Promise<void> {
  try {
    const input: unknown = JSON.parse(await Bun.stdin.text());

    if (!isWorkflowHookInput(input)) {
      respond(allow());
      return;
    }

    const cwd = typeof input.cwd === 'string' ? input.cwd : process.cwd();
    const loadScript: ScriptLoader = path => {
      try {
        return readFileSync(resolve(cwd, path), 'utf8');
      } catch {
        return; // unreadable: the run can't load it either
      }
    };
    const sources = readScripts(input.tool_input);
    const verdicts = sources.map(source => ({
      label: `tool_input.${source.field}`,
      verdict: evaluateScript(source.text, loadScript),
    }));
    respond(toHookOutput(mergeVerdicts(verdicts)));
  } catch (error) {
    console.error(
      `[validate-workflow-prompts] Hook error, allowing by default: ${String(error)}`,
    );
    respond(allow());
  }
}

try {
  await main();
} catch (error) {
  console.error(
    `[validate-workflow-prompts] Unhandled error: ${String(error)}`,
  );
  process.exit(0);
}
