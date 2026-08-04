/**
 * PreToolUse hook that validates dynamic-workflow scripts before they run.
 *
 * Self-contained: when Claude launches a Workflow with an inline `script`,
 * this scans every agent() call in that script and enforces the same required
 * XML structural blocks that validate-agent-prompt.ts enforces on Agent tool
 * dispatches — so workflow subagents follow the same prompt contract as
 * regular subagents.
 *
 * The RULES below are intentionally a local copy (this file has no imports of
 * its own logic). They are kept in sync with validate-agent-prompt.ts via the
 * SYNC(subagent-prompt-contract) tag — grep that id before changing either.
 *
 * WHY THIS EXISTS:
 * Workflow agent() spawns are `workflow-subagent` type and never trigger the
 * PreToolUse/Agent hook, so validate-agent-prompt.ts has zero coverage over
 * them (verified empirically: a workflow whose prompts would be DENIED as
 * Agent dispatches ran all agents on attempt 1). The only interception point
 * is the Workflow tool call itself, which carries the full script as
 * `tool_input.script`. This hook gates that call: if any agent() prompt is
 * missing required blocks, it returns permissionDecision "deny" with a
 * per-agent breakdown Claude can fix, then relaunch.
 *
 * SCOPE — authored scripts only:
 * Only `tool_input.script` (inline) and `tool_input.scriptPath` (a re-run of
 * an edited script) are scanned. Runs launched by `name` — saved or bundled
 * workflows such as /deep-research — carry no inspectable script and are
 * allowed unchanged, treated as already vetted.
 *
 * SCHEMA SATISFIES OUTPUT CONTRACT:
 * A call passing the `schema` option has a structured output contract by the
 * workflow API's own mechanism, so `schema` satisfies the <output_contract>
 * requirement even without the XML tag.
 *
 * STATIC-ANALYSIS LIMITS (fail-safe):
 * The prompts don't exist yet at PreToolUse time, so the hook approximates each
 * prompt string from source: it follows `${NAME}` interpolation and bare `NAME`
 * concatenation to simple string/template `const`s, transitively (a const may
 * reference another; a cycle guard bounds it). This is best-effort, not sound —
 * resolution is scope-flat (last same-named const wins). A prompt it can't
 * resolve at all (bare variable, `agent(build())`), or one whose dynamic part
 * could hold a block that looks missing, is reported unverifiable and gates the
 * run rather than guessed. Regex literals are stepped over heuristically (the
 * standard expression-position guess) so their quotes/comment-starters don't
 * desync the walker; a regex after a bare keyword like `return` (single-char
 * lookback) or inside an agent() argument list is not modeled. On any parse
 * error the hook fails open.
 *
 * PIPELINE (read main() at the bottom first):
 *   readScript          — narrow tool_input to an inspectable script source
 *   scanAgentCalls      — locate agent() calls; split prompt source from options
 *   collectStringConsts — collect string/template const bindings
 *   validateCall        — resolve each prompt via resolvePromptText, then check
 *                         RULES (the schema option satisfies <output_contract>)
 *   buildDenyReason / buildRecommendedContext — compose the decision message
 *
 * FAIL-OPEN IS INTENTIONAL:
 * On any parse/IO error the hook allows (stderr logged). A broken validator
 * must not block all workflow launches. Do not change this to fail-closed.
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
// Hook I/O types come from the SDK (see validate-agent-prompt.ts header for
// the refresh cadence).
import type {
  PreToolUseHookInput,
  SyncHookJSONOutput,
} from '@anthropic-ai/claude-agent-sdk';

// ── Prompt contract ─────────────────────────────────────────────────
// SYNC(subagent-prompt-contract): keep RULES / MIN_TAG_CONTENT_LENGTH aligned
// with validate-agent-prompt.ts. The canonical contract text is the
// <subagent_prompting> block in that file's DENY_HEADER.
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

// ── Lexer primitives ────────────────────────────────────────────────
// A small string/template/comment/regex-aware walker layer — deliberately not
// a full JS parser. Shared by the scanner (scanAgentCalls, splitFirstArg,
// hasSchemaOption), the const collector (collectStringConsts), and the
// resolver (resolvePromptText).

const IDENT_START = /[A-Za-z_$]/;
const IDENT_PART = /[\w$]/;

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

// Exclude member accesses like `x.agent(` or `x.schema`: when the previous
// significant char is `.`, the identifier is a property, not a free reference.
function isPrecededByDot(src: string, identStart: number): boolean {
  let k = identStart - 1;
  while (k >= 0 && /\s/.test(src.charAt(k))) {
    k--;
  }
  return k >= 0 && src.charAt(k) === '.';
}

/**
Index of the first non-whitespace char at or after `i`.
*/
function skipWs(src: string, i: number): number {
  while (i < src.length && /\s/.test(src.charAt(i))) {
    i++;
  }
  return i;
}

function skipString(src: string, i: number, quote: string): number {
  i++;
  while (i < src.length) {
    const c = src.charAt(i);
    if (c === '\\') {
      i += 2;
      continue;
    }
    if (c === quote) {
      return i + 1;
    }
    i++;
  }
  return i;
}

function skipTemplate(src: string, i: number): number {
  i++; // past opening backtick
  while (i < src.length) {
    const c = src.charAt(i);
    if (c === '\\') {
      i += 2;
      continue;
    }
    if (c === '`') {
      return i + 1;
    }
    if (c === '$' && src.charAt(i + 1) === '{') {
      i = skipDelimited(src, i + 1, '{', '}');
      continue;
    }
    i++;
  }
  return i;
}

function skipLineComment(src: string, i: number): number {
  i += 2;
  while (i < src.length && src.charAt(i) !== '\n') {
    i++;
  }
  return i;
}

function skipBlockComment(src: string, i: number): number {
  i += 2;
  while (
    i < src.length &&
    !(src.charAt(i) === '*' && src.charAt(i + 1) === '/')
  ) {
    i++;
  }
  return i + 2;
}

const REGEX_PRECEDER_CHARS = '([{,;:=!&|?+-*/%^~<>';
const REGEX_PRECEDER_KEYWORDS = new Set([
  'return',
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

/**
 * A `/` starts a regex literal (not division) only in expression position — when
 * the previous significant token can't end an expression. Best-effort char/keyword
 * heuristic (see STATIC-ANALYSIS LIMITS header).
 */
function canPrecedeRegex(prevSig: string): boolean {
  return (
    prevSig === '' ||
    (prevSig.length === 1 && REGEX_PRECEDER_CHARS.includes(prevSig))
  );
}

/**
 * Advance past a regex literal whose opening `/` is at `i`. Honors escapes and
 * character classes (a `/` inside `[...]` doesn't close it). A newline aborts —
 * regex literals can't span lines, so a misdetected division stops here instead of
 * swallowing the rest of the source.
 */
function skipRegex(src: string, i: number): number {
  i++; // past opening slash
  let isInClass = false;
  while (i < src.length) {
    const c = src.charAt(i);
    if (c === '\\') {
      i += 2;
      continue;
    }
    if (c === '\n') {
      return i;
    }
    if (c === '[') {
      isInClass = true;
    } else if (c === ']') {
      isInClass = false;
    } else if (c === '/' && !isInClass) {
      return i + 1;
    }
    i++;
  }
  return i;
}

/**
 * Advance past a string/template/comment — or a regex literal when `prevSig` marks
 * expression position — if one begins at `i`; else return i unchanged. `prevSig` is
 * the previous significant char (see sigCharAfterSkip); omit it to disable regex detection
 * for callers that don't track token context.
 */
function skipLiteralOrComment(
  src: string,
  i: number,
  prevSig?: string,
): number {
  const c = src.charAt(i);
  if (c === '/' && src.charAt(i + 1) === '/') {
    return skipLineComment(src, i);
  }
  if (c === '/' && src.charAt(i + 1) === '*') {
    return skipBlockComment(src, i);
  }
  if (c === '"' || c === "'") {
    return skipString(src, i, c);
  }
  if (c === '`') {
    return skipTemplate(src, i);
  }
  if (c === '/' && prevSig !== undefined && canPrecedeRegex(prevSig)) {
    return skipRegex(src, i);
  }
  return i;
}

/**
 * The significant char to remember after skipLiteralOrComment advanced past the construct at
 * `start`: strings/templates/regexes are operand values (a following `/` is
 * division), so return a non-preceder marker; comments are insignificant, so keep
 * the prior significant char.
 */
function sigCharAfterSkip(src: string, start: number, prevSig: string): string {
  const c = src.charAt(start);
  const n = src.charAt(start + 1);
  if (c === '/' && (n === '/' || n === '*')) {
    return prevSig; // comment
  }
  return 'x'; // string, template, or regex value
}

/**
 * prevSig to record after consuming the identifier `word`: keywords like `return`
 * can precede a regex; other identifiers are operands (a following `/` is division).
 */
function sigCharAfterIdent(word: string): string {
  return REGEX_PRECEDER_KEYWORDS.has(word) ? '=' : 'x';
}

/**
 * Return the index just past a balanced `open`/`close` region whose opening
 * delimiter is at `openIdx`. String/template/comment-aware so delimiters inside
 * strings or comments do not affect depth.
 */
function skipDelimited(
  src: string,
  openIdx: number,
  open: string,
  close: string,
): number {
  let i = openIdx + 1;
  let depth = 1;
  while (i < src.length && depth > 0) {
    const skipped = skipLiteralOrComment(src, i);
    if (skipped !== i) {
      i = skipped;
      continue;
    }
    const c = src.charAt(i);
    if (c === open) {
      depth++;
    } else if (c === close) {
      depth--;
    }
    i++;
  }
  return i;
}

// One identifier-dispatch step: a handler either consumes a construct and
// returns the resume index plus the prevSig to record, or returns undefined
// to let the walker apply the default identifier bookkeeping.
type TokenStep = { i: number; prevSig: string } | undefined;

/**
 * The token-walk skeleton shared by scanAgentCalls and collectStringConsts:
 * advances through src with literals/comments/regexes skipped and prevSig
 * maintained, dispatching each free identifier to `onIdent`. A handler that
 * consumes a construct owns the correctness of the TokenStep it returns.
 */
function walkTokens(
  src: string,
  onIdent: (word: string, start: number, end: number) => TokenStep,
): void {
  let i = 0;
  let prevSig = '';
  while (i < src.length) {
    const skipped = skipLiteralOrComment(src, i, prevSig);
    if (skipped !== i) {
      prevSig = sigCharAfterSkip(src, i, prevSig);
      i = skipped;
      continue;
    }
    const c = src.charAt(i);
    if (IDENT_START.test(c)) {
      const j = scanIdent(src, i);
      const word = src.slice(i, j);
      const step = onIdent(word, i, j);
      if (step === undefined) {
        prevSig = sigCharAfterIdent(word);
        i = j;
      } else {
        prevSig = step.prevSig;
        i = step.i;
      }
      continue;
    }
    if (!/\s/.test(c)) {
      prevSig = c;
    }
    i++;
  }
}

// ── Script scanning ─────────────────────────────────────────────────
// Locates top-level `agent(` calls, extracts the first argument (the prompt)
// and the options object source; robust to concatenation, template literals,
// and nesting inside parallel()/pipeline()/.map().

type AgentCall = {
  promptSrc: string;
  optsSrc: string;
  label: string;
};

/**
Split an argument-list source into its first argument and the remainder.
*/
function splitFirstArg(args: string): { first: string; rest: string } {
  let depth = 0;
  let i = 0;
  while (i < args.length) {
    const skipped = skipLiteralOrComment(args, i);
    if (skipped !== i) {
      i = skipped;
      continue;
    }
    const c = args.charAt(i);
    if ('([{'.includes(c)) {
      depth++;
    } else if (')]}'.includes(c)) {
      depth--;
    } else if (c === ',' && depth === 0) {
      return { first: args.slice(0, i), rest: args.slice(i + 1) };
    }
    i++;
  }
  return { first: args, rest: '' };
}

function extractLabel(optsSrc: string, fallback: string): string {
  const match = /\blabel\s*:\s*(['"`])([^'"`]*)\1/.exec(optsSrc);
  return match?.[2] ?? fallback;
}

/**
 * True when the options object has a `schema` property key. Literal/comment-aware so a
 * `schema:` substring inside a string/template/comment (e.g.
 * `note: 'obey the schema: strict'`) does NOT count — a naive regex would.
 */
function hasSchemaOption(optsSrc: string): boolean {
  let i = 0;
  while (i < optsSrc.length) {
    const skipped = skipLiteralOrComment(optsSrc, i);
    if (skipped !== i) {
      i = skipped;
      continue;
    }
    const c = optsSrc.charAt(i);
    if (IDENT_START.test(c)) {
      const j = scanIdent(optsSrc, i);
      if (optsSrc.slice(i, j) === 'schema') {
        const p = skipWs(optsSrc, j);
        if (!isPrecededByDot(optsSrc, i) && optsSrc.charAt(p) === ':') {
          return true;
        }
      }
      i = j;
      continue;
    }
    i++;
  }
  return false;
}

function scanAgentCalls(src: string): Array<AgentCall> {
  const calls: Array<AgentCall> = [];
  walkTokens(src, (word, start, end) => {
    // `subagent` never matches: the walker dispatches whole identifiers.
    if (word !== 'agent' || isPrecededByDot(src, start)) {
      return;
    }
    const p = skipWs(src, end);
    if (src.charAt(p) !== '(') {
      return;
    }
    const argsEnd = skipDelimited(src, p, '(', ')');
    const args = src.slice(p + 1, argsEnd - 1);
    const { first, rest } = splitFirstArg(args);
    calls.push({
      promptSrc: first.trim(),
      optsSrc: rest,
      label: extractLabel(rest, `#${calls.length + 1}`),
    });
    return { i: argsEnd, prevSig: ')' };
  });
  return calls;
}

// ── Prompt resolution ───────────────────────────────────────────────
// The prompts don't exist yet at PreToolUse time — the script hasn't run. To
// judge them we approximate what each first-argument expression evaluates to,
// following `${NAME}` interpolation and bare `NAME` concatenation to simple
// string/template `const`s, transitively with a cycle guard. Best-effort, not
// sound: resolution is scope-flat (last same-named const wins). Anything
// unresolved is tracked so a possibly-present block is never reported as
// confidently missing.

// A collected `const` value: the literal operands of its initializer's `+`
// chain. A single/double-quoted part is used verbatim (its `${...}` is not
// interpolated); a template part has its `${NAME}` expanded against other
// consts during resolution. `hasUnresolved` marks a non-literal operand
// (call, identifier, …) whose text is unknown.
type ConstPart = { kind: 'string' | 'template'; body: string };
type ConstValue = { parts: ReadonlyArray<ConstPart>; hasUnresolved: boolean };

/**
 * Collect `const NAME = <string|template literal>` bindings. `let` is excluded
 * (reassignable → the captured value may not be the one that runs).
 */
function collectStringConsts(src: string): Map<string, ConstValue> {
  const consts = new Map<string, ConstValue>();
  walkTokens(src, (word, _start, end) => {
    if (word !== 'const') {
      return;
    }
    let p = skipWs(src, end);
    const nameStart = p;
    if (!IDENT_START.test(src.charAt(p))) {
      return;
    }
    p = scanIdent(src, nameStart);
    const name = src.slice(nameStart, p);
    p = skipWs(src, p);
    if (src.charAt(p) !== '=') {
      return;
    }
    p++;
    // Collect the initializer's `+` chain of literals. A non-literal
    // operand ends collection and marks the value unresolved, so a
    // block hidden inside it is never reported as confidently missing.
    const parts: Array<ConstPart> = [];
    let hasUnresolved = false;
    for (;;) {
      p = skipWs(src, p);
      const q = src.charAt(p);
      if (q === '"' || q === "'") {
        const litEnd = skipString(src, p, q);
        parts.push({ kind: 'string', body: src.slice(p + 1, litEnd - 1) });
        p = litEnd;
      } else if (q === '`') {
        const litEnd = skipTemplate(src, p);
        parts.push({ kind: 'template', body: src.slice(p + 1, litEnd - 1) });
        p = litEnd;
      } else {
        hasUnresolved = true;
        break;
      }
      const next = skipWs(src, p);
      if (src.charAt(next) !== '+') {
        break;
      }
      p = next + 1;
    }
    if (parts.length === 0) {
      return;
    }
    consts.set(name, { parts, hasUnresolved });
    return { i: p, prevSig: 'x' };
  });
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
  expr: string,
  consts: Map<string, ConstValue>,
): Resolved {
  let text = '';
  let hasUnresolved = false;
  let i = 0;
  while (i < expr.length) {
    const c = expr.charAt(i);
    if (c === '/' && expr.charAt(i + 1) === '/') {
      i = skipLineComment(expr, i);
      continue;
    }
    if (c === '/' && expr.charAt(i + 1) === '*') {
      i = skipBlockComment(expr, i);
      continue;
    }
    if (c === '"' || c === "'") {
      const end = skipString(expr, i, c);
      text += expr.slice(i + 1, end - 1);
      i = end;
      continue;
    }
    if (c === '`') {
      const end = skipTemplate(expr, i);
      const inner = resolveTemplateInner(
        expr.slice(i + 1, end - 1),
        consts,
        new Set(),
      );
      text += inner.text;
      hasUnresolved ||= inner.hasUnresolved;
      i = end;
      continue;
    }
    if (IDENT_START.test(c)) {
      const j = scanIdent(expr, i);
      const name = expr.slice(i, j);
      const isMember = isPrecededByDot(expr, i);
      const isCall = expr.charAt(skipWs(expr, j)) === '(';
      const value = consts.get(name);
      if (!isMember && !isCall && value !== undefined) {
        const resolved = resolveConst(value, consts, new Set([name]));
        text += resolved.text;
        hasUnresolved ||= resolved.hasUnresolved;
      } else if (!isMember && name !== 'undefined' && name !== 'null') {
        hasUnresolved = true;
      }
      i = j;
      continue;
    }
    i++;
  }
  return { text, hasUnresolved };
}

/**
 * Resolve `${NAME}` in a template body against known consts, transitively (a
 * referenced template const is itself resolved). `seen` guards reference cycles.
 * A dynamic `${expr}` or unknown/cyclic name contributes nothing and sets
 * `hasUnresolved`.
 */
function resolveTemplateInner(
  inner: string,
  consts: Map<string, ConstValue>,
  seen: ReadonlySet<string>,
): Resolved {
  let text = '';
  let hasUnresolved = false;
  let i = 0;
  while (i < inner.length) {
    const c = inner.charAt(i);
    if (c === '\\') {
      text += inner.slice(i, i + 2);
      i += 2;
      continue;
    }
    if (c === '$' && inner.charAt(i + 1) === '{') {
      const end = skipDelimited(inner, i + 1, '{', '}');
      const name = inner.slice(i + 2, end - 1).trim();
      const value =
        /^[A-Za-z_$][\w$]*$/.test(name) ? consts.get(name) : undefined;
      if (value !== undefined && !seen.has(name)) {
        const nested = resolveConst(value, consts, new Set(seen).add(name));
        text += nested.text;
        hasUnresolved ||= nested.hasUnresolved;
      } else {
        hasUnresolved = true;
      }
      i = end;
      continue;
    }
    text += c;
    i++;
  }
  return { text, hasUnresolved };
}

/**
 * Resolve a collected const to the text it contributes. A single/double-quoted
 * part is literal (its `${...}` stays raw — JS doesn't interpolate it); a
 * template part has its `${NAME}` expanded against other consts. A non-literal
 * operand in the initializer propagates as `hasUnresolved`.
 */
function resolveConst(
  value: ConstValue,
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
    const inner = resolveTemplateInner(part.body, consts, seen);
    text += inner.text;
    hasUnresolved ||= inner.hasUnresolved;
  }
  return { text, hasUnresolved };
}

// ── Validation ──────────────────────────────────────────────────────

type UnverifiableReason = 'opaque' | 'unresolved';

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
    // Escape the tag so a future metacharacter tag can't corrupt the pattern;
    // the lookahead requires at least one non-whitespace char so a padded or
    // whitespace-only block does not satisfy the length gate.
    const esc = escapeRegExp(tag);
    return new RegExp(
      String.raw`<${esc}(?:\s[^>]*)?>(?=[\s\S]*?\S[\s\S]*?<\/${esc}>)[\s\S]{${MIN_TAG_CONTENT_LENGTH},}?<\/${esc}>`,
    ).test(prompt);
  });
}

function validateCall(
  call: AgentCall,
  consts: Map<string, ConstValue>,
): CallResult {
  const hasSchema = hasSchemaOption(call.optsSrc);
  const base = { label: call.label, promptSrc: call.promptSrc };
  const { text, hasUnresolved } = resolvePromptText(call.promptSrc, consts);

  // Nothing statically visible (bare variable, or a call like `agent(build())`).
  if (!text.trim()) {
    return { kind: 'unverifiable', reason: 'opaque', ...base };
  }

  const missing = RULES.filter((rule: ValidationRule) => {
    if (hasAnyTagWithContent(text, rule.tags)) {
      return false;
    }
    if (hasSchema && rule.satisfiedBySchemaOption) {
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

// tool_input is intentionally read as `unknown` and narrowed here rather than
// typed as the SDK `WorkflowInput`: the script string is security-gated, so it
// must be validated at runtime, not merely asserted.
function readScript(toolInput: unknown): string {
  if (typeof toolInput !== 'object' || toolInput === null) {
    return '';
  }
  if ('script' in toolInput && typeof toolInput.script === 'string') {
    return toolInput.script;
  }
  if ('scriptPath' in toolInput && typeof toolInput.scriptPath === 'string') {
    try {
      return readFileSync(toolInput.scriptPath, 'utf8');
    } catch {
      return ''; // unreadable → out of scope, fail open
    }
  }
  return ''; // launched by name (saved/bundled) → out of scope
}

// Pure decision core: script source in, hook decision out. All stdin/stdout
// and fail-open handling stay in main().
function evaluateScript(script: string): SyncHookJSONOutput {
  const calls = scanAgentCalls(script);
  if (calls.length === 0) {
    return allow();
  }

  const consts = collectStringConsts(script);
  const results = calls.map(call => validateCall(call, consts));
  const failing = results.filter(
    result =>
      result.kind === 'unverifiable' || result.missingRequired.length > 0,
  );

  if (failing.length === 0) {
    const soft = results.filter(
      result =>
        result.kind === 'checked' && result.missingRecommended.length > 0,
    );
    return allow(soft.length > 0 ? buildRecommendedContext(soft) : undefined);
  }

  return deny(buildDenyReason(failing, calls.length));
}

// The envelope is narrowed at runtime for the same reason as tool_input in
// readScript: JSON.parse returns `any`, and this input gates a security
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

    const script = readScript(input.tool_input);
    if (!script) {
      respond(allow());
      return;
    }

    respond(evaluateScript(script));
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
