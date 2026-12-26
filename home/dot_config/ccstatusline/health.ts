/**
 * @fileoverview Line 2 of the ccstatusline layout: context, rate limits, prompt count,
 * compactions, and prompt cache. Runs as a ccstatusline Custom Command; reads Claude Code's
 * status JSON (plus ccstatusline's terminal_width) on stdin and prints one ANSI-colored line
 * sized to the pane. Colors are ANSI palette indexes, so they follow the terminal theme.
 */

import * as fs from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

interface RateLimitWindow {
  readonly used_percentage?: number;
  readonly resets_at?: number;
}

/** Claude Code's status JSON; every field can be missing or null. */
interface Status {
  readonly session_id?: string;
  readonly transcript_path?: string;
  readonly terminal_width?: number;
  readonly context_window?: {
    readonly used_percentage?: number | null;
    readonly total_input_tokens?: number | null;
  };
  readonly rate_limits?: {
    readonly five_hour?: RateLimitWindow;
    readonly seven_day?: RateLimitWindow;
  };
  readonly prompt_cache?: {
    readonly warm?: boolean;
    readonly expires_at?: number | null;
  };
}

type Level = 'ok' | 'warn' | 'alert';

interface Segment {
  readonly text: string;
  readonly tone: 'label' | Level;
}

type Gauge = Segment[];

const SGR = { label: '90', ok: '39', warn: '33', alert: '31' } as const;
const ESC = '\u{1B}'; // escape character; starts each SGR color sequence
const PROMPT_ICON = '\u{F036A}'; // Nerd Font md-message_text_outline, before the prompt count
const COMPACTION_ICON = '\u{F054E}'; // Nerd Font md-unfold_less_horizontal, before the compaction count
const RESET_ICON = '\u{F0453}'; // Nerd Font md-reload, before a rate limit's time to reset
const PROMPTS_WARN = 20;
const PROMPTS_ALERT = 50;
const CACHE_WARN_SECONDS = 300;
const CACHE_MAX_AGE_MS = 14 * 86_400_000;
const FIVE_HOURS_SECONDS = 5 * 3600;
const SEVEN_DAYS_SECONDS = 7 * 86_400;

/** Reads the status JSON from stdin; anything but a JSON object reads as no data. */
function readStatus(): Status {
  const parsed: unknown = JSON.parse(fs.readFileSync(0, 'utf8') || '{}');
  // Fields aren't validated up front: each is narrowed where it's read, so a wrong-typed
  // field mis-renders its own gauge at worst.
  return typeof parsed === 'object' && parsed !== null ? parsed : {};
}

const status = readStatus();
const now = Date.now() / 1000;

interface Counts {
  ino: number;
  offset: number;
  prompts: number;
  compactions: number;
}

function isCounts(value: unknown): value is Counts {
  if (typeof value !== 'object' || value === null) {
    return false;
  }
  const v = value as Record<string, unknown>;
  return ['ino', 'offset', 'prompts', 'compactions'].every(
    k => typeof v[k] === 'number',
  );
}

/**
 * Counts prompts and compactions in the transcript, reading only the bytes appended since
 * the last render. The offset is checkpointed after every chunk, so a first scan of a huge
 * transcript that hits the widget timeout resumes on the next render.
 */
function countTranscript(path: string, sessionId: string): Counts {
  const dir = join(homedir(), '.cache', 'ccstatusline', 'health');
  const cacheFile = join(
    dir,
    `${sessionId.replaceAll(/[^A-Za-z0-9-]/g, '')}.json`,
  );
  const fd = fs.openSync(path, 'r');
  try {
    const { ino, size } = fs.fstatSync(fd);
    const cached = readCachedCounts(cacheFile);
    if (!cached) {
      pruneCache(dir);
    }
    // A replaced or truncated transcript is counted from the start.
    const counts: Counts =
      cached?.ino === ino && cached.offset <= size ?
        cached
      : { ino, offset: 0, prompts: 0, compactions: 0 };

    let chunk = 16 * 1024 * 1024;
    while (counts.offset < size) {
      const bytes = Buffer.allocUnsafe(Math.min(chunk, size - counts.offset));
      const read = fs.readSync(fd, bytes, 0, bytes.length, counts.offset);
      if (read <= 0) {
        break;
      }
      const lastNewline = bytes.lastIndexOf(0x0a, read - 1);
      if (lastNewline === -1) {
        if (counts.offset + read >= size) {
          break; // trailing line still being written
        }
        chunk *= 2; // a single line longer than the chunk
        continue;
      }
      for (const line of bytes.toString('utf8', 0, lastNewline).split('\n')) {
        countLine(line, counts);
      }
      counts.offset += lastNewline + 1;
      fs.mkdirSync(dir, { recursive: true });
      const tmp = `${cacheFile}.${process.pid}.tmp`;
      fs.writeFileSync(tmp, JSON.stringify(counts));
      fs.renameSync(tmp, cacheFile);
    }
    return counts;
  } finally {
    fs.closeSync(fd);
  }
}

function readCachedCounts(cacheFile: string): Counts | undefined {
  try {
    const cached: unknown = JSON.parse(fs.readFileSync(cacheFile, 'utf8'));
    return isCounts(cached) ? cached : undefined;
  } catch {
    return undefined; // first render of this session, or an unreadable cache: count from the start
  }
}

/** Deletes checkpoints idle for 14 days. Runs once per new session, so finished sessions don't pile up. */
function pruneCache(dir: string) {
  let names: string[];
  try {
    names = fs.readdirSync(dir);
  } catch {
    return; // no cache directory yet
  }
  for (const name of names) {
    const file = join(dir, name);
    try {
      if (Date.now() - fs.statSync(file).mtimeMs > CACHE_MAX_AGE_MS) {
        fs.unlinkSync(file);
      }
    } catch {
      // another render removed it first
    }
  }
}

interface TranscriptEntry {
  readonly isCompactSummary?: unknown;
  readonly type?: unknown;
  readonly message?: { readonly content?: unknown };
  readonly isSidechain?: unknown;
  readonly isMeta?: unknown;
}

/**
 * Counts one transcript line. A compact summary resets the prompt count; a prompt is a
 * main-chain, non-meta user entry whose content is a plain string (tool results carry arrays).
 */
function countLine(line: string, counts: Counts) {
  if (
    !line.includes('"type":"user"') &&
    !line.includes('"isCompactSummary":true')
  ) {
    return;
  }
  let entry: TranscriptEntry;
  try {
    // The "key":value text matched above only occurs inside an object, so entry isn't a primitive.
    entry = JSON.parse(line) as TranscriptEntry;
  } catch {
    return; // not a complete JSON line
  }
  if (entry.isCompactSummary === true) {
    counts.prompts = 0;
    counts.compactions += 1;
  } else if (
    !entry.isSidechain &&
    !entry.isMeta &&
    entry.type === 'user' &&
    typeof entry.message?.content === 'string'
  ) {
    counts.prompts += 1;
  }
}

function formatPercent(n: number) {
  return `${Math.round(n)}%`;
}

function formatTokens(n: number) {
  if (n >= 999_950) {
    return `${(n / 1e6).toFixed(1).replace(/\.0$/, '')}M`;
  }
  if (n >= 1000) {
    return `${Math.round(n / 1000)}k`;
  }
  return String(n);
}

/** Formats seconds as 1d2h, 3h4m, or 5m; isCoarse drops the minutes from 3h4m. */
function formatDuration(seconds: number, isCoarse: boolean) {
  const totalSeconds = Math.max(0, Math.round(seconds));
  const days = Math.floor(totalSeconds / 86_400);
  const hours = Math.floor((totalSeconds % 86_400) / 3600);
  if (days > 0) {
    return hours > 0 ? `${days}d${hours}h` : `${days}d`;
  }
  const minutes = Math.floor((totalSeconds % 3600) / 60);
  if (hours > 0) {
    return isCoarse ? `${hours}h` : `${hours}h${minutes}m`;
  }
  return `${minutes}m`;
}

/** Draws a bar: filled track in the gauge's tone, empty track dim, ┃ at the elapsed share of the window. */
function bar(
  cells: number,
  percent: number,
  tone: Level,
  cursorPercent?: number,
): Segment[] {
  const clamped = Math.min(100, Math.max(0, percent));
  // Any nonzero usage shows at least one cell, so a short bar never reads as empty.
  const filled =
    clamped > 0 ? Math.max(1, Math.round((clamped / 100) * cells)) : 0;
  const cursor =
    cursorPercent === undefined ? -1 : (
      Math.min(Math.floor((cursorPercent / 100) * cells), cells - 1)
    );
  const segments: Segment[] = [];
  for (let i = 0; i < cells; i++) {
    if (i === cursor) {
      segments.push({ text: '┃', tone: 'ok' });
    } else if (i < filled) {
      segments.push({ text: '━', tone });
    } else {
      segments.push({ text: '─', tone: 'label' });
    }
  }
  return segments;
}

type GaugeId =
  'prompts' | 'compactions' | 'cache' | 'context' | 'fiveHour' | 'sevenDay';

/** One candidate layout: bar width (0 = numbers only), detail levels, and gauges left out. */
interface Layout {
  readonly cells: number;
  readonly showTokens: boolean;
  readonly resets: 'all' | '5h' | 'none';
  readonly omit: readonly GaugeId[];
}

function contextGauge(layout: Layout): Gauge | undefined {
  const used = status.context_window?.used_percentage;
  if (typeof used !== 'number') {
    return undefined;
  }
  const tone: Level =
    used >= 80 ? 'alert'
    : used >= 50 ? 'warn'
    : 'ok';
  const gauge: Gauge = [{ text: 'ctx ', tone: 'label' }];
  if (layout.cells) {
    gauge.push(...bar(layout.cells, used, tone), { text: ' ', tone: 'label' });
  }
  const total = status.context_window?.total_input_tokens;
  if (total && layout.showTokens) {
    gauge.push({ text: `${formatTokens(total)} `, tone: 'label' });
  }
  gauge.push({ text: formatPercent(used), tone });
  return gauge;
}

function limitGauge(
  key: 'five_hour' | 'seven_day',
  layout: Layout,
): Gauge | undefined {
  const w = status.rate_limits?.[key];
  const used = w?.used_percentage;
  if (typeof used !== 'number') {
    return undefined;
  }
  const windowSeconds =
    key === 'five_hour' ? FIVE_HOURS_SECONDS : SEVEN_DAYS_SECONDS;
  const left = w?.resets_at ? w.resets_at - now : undefined;
  const elapsed =
    left === undefined ? undefined : (
      100 * Math.min(1, Math.max(0, 1 - left / windowSeconds))
    );
  // Warn when spending faster than the window refills, not merely when the number is big.
  const isAheadOfPace =
    elapsed !== undefined && used >= 25 && used > elapsed + 10;
  const isWarning = isAheadOfPace || used >= 75;
  const tone: Level =
    used >= 90 ? 'alert'
    : isWarning ? 'warn'
    : 'ok';
  const gauge: Gauge = [
    { text: key === 'five_hour' ? '5h ' : '7d ', tone: 'label' },
  ];
  if (layout.cells) {
    gauge.push(...bar(layout.cells, used, tone, elapsed), {
      text: ' ',
      tone: 'label',
    });
  }
  gauge.push({ text: formatPercent(used), tone });
  const shouldShowReset =
    layout.resets === 'all' || (layout.resets === '5h' && key === 'five_hour');
  if (shouldShowReset && left !== undefined) {
    const reset = formatDuration(left, /* isCoarse= */ key === 'seven_day');
    gauge.push({ text: ` ${RESET_ICON} ${reset}`, tone: 'label' });
  }
  return gauge;
}

function promptGauge(prompts?: number): Gauge | undefined {
  if (!prompts) {
    return undefined;
  }
  const tone: Level | 'label' =
    prompts > PROMPTS_ALERT ? 'alert'
    : prompts > PROMPTS_WARN ? 'warn'
    : 'label';
  return [{ text: `${PROMPT_ICON} ${prompts}`, tone }];
}

function compactionGauge(compactions?: number): Gauge | undefined {
  return compactions ?
      [{ text: `${COMPACTION_ICON} ${compactions}`, tone: 'label' }]
    : undefined;
}

function cacheGauge(): Gauge | undefined {
  const cache = status.prompt_cache;
  if (!cache) {
    return undefined;
  }
  if (!cache.warm || !cache.expires_at) {
    return [{ text: 'cache cold', tone: 'label' }];
  }
  const left = cache.expires_at - now;
  return [
    { text: 'cache ', tone: 'label' },
    {
      text: formatDuration(left, /* isCoarse= */ false),
      tone: left <= CACHE_WARN_SECONDS ? 'warn' : 'label',
    },
  ];
}

const SEPARATOR: Segment = { text: ' · ', tone: 'label' };
const graphemes = new Intl.Segmenter();

/** Counts terminal columns. Every glyph used here is one column wide, so graphemes count columns. */
function columns(text: string) {
  return [...graphemes.segment(text)].length;
}

function width(segments: Segment[]) {
  return segments.reduce((n, s) => n + columns(s.text), 0);
}

function render(segments: Segment[]) {
  return (
    segments.map(s => `${ESC}[${SGR[s.tone]}m${s.text}`).join('') + `${ESC}[39m`
  );
}

function joinGauges(gauges: Array<Gauge | undefined>) {
  return gauges
    .filter((g): g is Gauge => g !== undefined)
    .flatMap((g, i) => (i ? [SEPARATOR, ...g] : g));
}

/** Returns the pane width in columns, or 0 when it's unknown. */
function paneWidth() {
  if (typeof status.terminal_width === 'number') {
    return status.terminal_width;
  }
  const fromEnv = Number(process.env.COLUMNS);
  return Number.isFinite(fromEnv) ? fromEnv : 0;
}

/** Left-to-right order on the line; which gauges give way first is DROP_ORDER and LAYOUTS. */
const ORDER: readonly GaugeId[] = [
  'prompts',
  'compactions',
  'cache',
  'context',
  'fiveHour',
  'sevenDay',
];

/**
 * Layouts in order of preference. Bars outrank token counts, the cache countdown, and the
 * 7d reset, because their length reads at a glance; compactions are the first thing to go.
 */
const LAYOUTS: readonly Layout[] = [
  { cells: 10, showTokens: true, resets: 'all', omit: [] },
  { cells: 6, showTokens: true, resets: 'all', omit: [] },
  { cells: 6, showTokens: true, resets: '5h', omit: ['compactions', 'cache'] },
  { cells: 6, showTokens: false, resets: '5h', omit: ['compactions', 'cache'] },
  { cells: 0, showTokens: true, resets: 'all', omit: [] },
  { cells: 0, showTokens: false, resets: '5h', omit: ['compactions'] },
  {
    cells: 0,
    showTokens: false,
    resets: 'none',
    omit: ['compactions', 'cache'],
  },
];

/** When even the leanest layout is too wide, gauges go in this order; context always stays. */
const DROP_ORDER: readonly GaugeId[] = [
  'compactions',
  'cache',
  'sevenDay',
  'fiveHour',
  'prompts',
];

function readCounts(): Counts | undefined {
  if (!status.transcript_path || !status.session_id) {
    return undefined;
  }
  try {
    return countTranscript(status.transcript_path, status.session_id);
  } catch {
    return undefined; // unreadable transcript: show the gauges without counts
  }
}

const counts = readCounts();

const GAUGES: Record<GaugeId, (layout: Layout) => Gauge | undefined> = {
  prompts: () => promptGauge(counts?.prompts),
  compactions: () => compactionGauge(counts?.compactions),
  cache: () => cacheGauge(),
  context: layout => contextGauge(layout),
  fiveHour: layout => limitGauge('five_hour', layout),
  sevenDay: layout => limitGauge('seven_day', layout),
};

/** Joins the layout's gauges in display order, leaving out omitted and dropped ones. */
function lineFor(layout: Layout, dropped: readonly GaugeId[]): Segment[] {
  const ids = ORDER.filter(
    id => !layout.omit.includes(id) && !dropped.includes(id),
  );
  return joinGauges(ids.map(id => GAUGES[id](layout)));
}

/** Yields candidate lines, richest first: each layout, then the leanest with gauges dropped. */
function* candidateLines(): Generator<Segment[]> {
  for (const layout of LAYOUTS) {
    yield lineFor(layout, []);
  }
  const leanest = LAYOUTS.at(-1);
  if (!leanest) {
    return;
  }
  for (let n = 1; n <= DROP_ORDER.length; n++) {
    yield lineFor(leanest, DROP_ORDER.slice(0, n));
  }
}

const terminalWidth = paneWidth();
// SYNC(statusline): ccstatusline's flexMode "full" (dot_config/ccstatusline/settings.json)
// truncates at width - 6 in 2.2.32 and width - 5 in 2.2.34. .chezmoidata/claude.toml lets it
// update itself, so keep to the narrower one; the widget's left padding takes 1 more.
const budget = terminalWidth ? terminalWidth - 6 - 1 : Infinity;

let line: Segment[] = [];
for (const candidate of candidateLines()) {
  line = candidate;
  if (width(line) <= budget) {
    break;
  }
}

process.stdout.write(render(line));
