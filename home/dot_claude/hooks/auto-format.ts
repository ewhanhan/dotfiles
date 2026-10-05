/**
 * Registration in ~/.claude/settings.json:
 * {
 *   "hooks": {
 *     "PostToolUse": [{
 *       "matcher": "Write|Edit|MultiEdit",
 *       "hooks": [{
 *         "type": "command",
 *         "command": "bun ~/.claude/hooks/auto-format.ts"
 *       }]
 *     }]
 *   }
 * }
 */

import { existsSync, statSync } from 'node:fs';
import { dirname, basename, extname, join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

type ToolName = 'Write' | 'Edit' | 'MultiEdit';

// Only the fields the hook consumes; validated at runtime by isValidHookInput.
type ValidatedHookInput = {
  readonly tool_name: ToolName;
  readonly tool_input: {
    readonly file_path: string;
  };
};

type SkipReason =
  | 'unknown-ext'
  | 'too-large'
  | 'stat-failed'
  | 'binary'
  | 'ignore-pragma';

type FormatResult =
  | { readonly status: 'skipped'; readonly reason: SkipReason }
  | { readonly status: 'formatted' }
  | { readonly status: 'unchanged' }
  | { readonly status: 'error'; readonly message: string };

const LOG_PREFIX = '[auto-format]';
const MAX_FILE_SIZE_BYTES = 5 * 1024 * 1024;
const PRETTIER_TIMEOUT_MS = 30_000;
const PRAGMA_CHECK_BYTES = 1024;
const BINARY_SAMPLE_BYTES = 512;

const PRETTIER_EXTENSIONS = new Set([
  '.js',
  '.jsx',
  '.mjs',
  '.cjs',
  '.ts',
  '.tsx',
  '.mts',
  '.cts',
  '.json',
  '.css',
  '.scss',
  '.less',
  '.html',
  '.vue',
  '.svelte',
  '.astro',
  '.md',
  '.mdx',
  '.yaml',
  '.yml',
  '.graphql',
  '.gql',
]);

// Not native prettier features — prettier only has inline prettier-ignore
async function hasFormatIgnorePragma(filePath: string): Promise<boolean> {
  try {
    const chunk = await Bun.file(filePath).slice(0, PRAGMA_CHECK_BYTES).text();
    return (
      chunk.includes('@format-ignore') ||
      chunk.includes('@prettier-ignore-file')
    );
  } catch {
    return false;
  }
}

const IGNORE_FILE_NAMES = ['.gitignore', '.prettierignore'] as const;

/**
 * Every ignore file from the repository root down to `dir`, root first, or
 * an empty list outside a git repository (prettier then keeps its defaults).
 *
 * Prettier reads ignore files only from its cwd, and an explicit
 * `--ignore-path` replaces those defaults rather than adding to them
 * (https://prettier.io/docs/cli#--ignore-path), so a monorepo's root and
 * per-package ignore files must all be passed. Each file's patterns resolve
 * relative to its own directory: observed on prettier 3.9.9, not documented.
 * Prettier 2 honors only the last `--ignore-path`; root-first order makes
 * that the nearest one.
 */
function ignorePathsFor(
  dir: string,
  isPresent: (path: string) => boolean,
): Array<string> {
  const found: Array<string> = [];
  for (let current = dir; ; current = dirname(current)) {
    found.unshift(
      ...IGNORE_FILE_NAMES.map(name => join(current, name)).filter(path =>
        isPresent(path),
      ),
    );
    if (isPresent(join(current, '.git'))) {
      return found;
    }
    if (dirname(current) === current) {
      return [];
    }
  }
}

async function isBinaryFile(filePath: string): Promise<boolean> {
  try {
    const bytes = await Bun.file(filePath)
      .slice(0, BINARY_SAMPLE_BYTES)
      .bytes();
    return bytes.includes(0);
  } catch {
    return false;
  }
}

function isValidHookInput(data: unknown): data is ValidatedHookInput {
  if (typeof data !== 'object' || data === null) {
    return false;
  }
  if (!('tool_name' in data) || !('tool_input' in data)) {
    return false;
  }

  const { tool_name, tool_input } = data;
  if (
    tool_name !== 'Write' &&
    tool_name !== 'Edit' &&
    tool_name !== 'MultiEdit'
  ) {
    return false;
  }
  if (typeof tool_input !== 'object' || tool_input === null) {
    return false;
  }
  return 'file_path' in tool_input && typeof tool_input.file_path === 'string';
}

async function formatFile(absPath: string): Promise<FormatResult> {
  const ext = extname(absPath).toLowerCase();
  if (!PRETTIER_EXTENSIONS.has(ext)) {
    return { status: 'skipped', reason: 'unknown-ext' };
  }

  try {
    if (statSync(absPath).size > MAX_FILE_SIZE_BYTES) {
      return { status: 'skipped', reason: 'too-large' };
    }
  } catch {
    return { status: 'skipped', reason: 'stat-failed' };
  }

  const [isBinary, hasPragma] = await Promise.all([
    isBinaryFile(absPath),
    hasFormatIgnorePragma(absPath),
  ]);
  if (isBinary) {
    return { status: 'skipped', reason: 'binary' };
  }
  if (hasPragma) {
    return { status: 'skipped', reason: 'ignore-pragma' };
  }

  const args = [
    'prettier',
    '--write',
    ...ignorePathsFor(dirname(absPath), existsSync).flatMap(path => [
      '--ignore-path',
      path,
    ]),
    absPath,
  ];
  // cwd is the file's directory so bunx resolves the nearest local prettier
  // (a package may pin its own). Config resolves from the file's path and
  // ignore files are passed explicitly, so cwd affects neither.
  const result = spawnSync('bunx', args, {
    cwd: dirname(absPath),
    encoding: 'utf8',
    stdio: ['pipe', 'pipe', 'pipe'],
    timeout: PRETTIER_TIMEOUT_MS,
  });

  if (result.status !== 0) {
    const file = basename(absPath);

    if (result.signal) {
      return {
        status: 'error',
        message: `prettier timed out for ${file} (${PRETTIER_TIMEOUT_MS / 1000}s)`,
      };
    }

    if (result.error) {
      return {
        status: 'error',
        message: `prettier failed for ${file}: ${result.error.message}`,
      };
    }

    const firstLine = result.stderr.split('\n').find(line => line.trim());
    return {
      status: 'error',
      message:
        firstLine ?
          `prettier failed for ${file}: ${firstLine}`
        : `prettier failed for ${file}`,
    };
  }

  // prettier --write prints "<path> <time>ms (unchanged)" when nothing changed,
  // and empty stdout when it skips the file (e.g. matched by .prettierignore).
  const summary = result.stdout.trim();
  const isUnchanged = summary === '' || summary.endsWith('(unchanged)');
  return { status: isUnchanged ? 'unchanged' : 'formatted' };
}

async function runHook(): Promise<void> {
  let input: ValidatedHookInput;
  try {
    const stdin = await Bun.stdin.text();
    const parsed: unknown = JSON.parse(stdin);
    if (!isValidHookInput(parsed)) {
      return;
    }
    input = parsed;
  } catch (error) {
    console.error(
      `${LOG_PREFIX} ${error instanceof Error ? error.message : String(error)}`,
    );
    return;
  }

  const absPath = resolve(input.tool_input.file_path);
  const result = await formatFile(absPath);

  switch (result.status) {
    case 'formatted': {
      console.log(
        `${LOG_PREFIX} ✨ Formatted ${basename(absPath)} with prettier`,
      );
      break;
    }
    case 'error': {
      console.error(`${LOG_PREFIX} ${result.message}`);
      break;
    }
    case 'skipped': {
      if (process.env.AUTO_FORMAT_DEBUG) {
        console.error(
          `${LOG_PREFIX} skipped ${basename(absPath)} (${result.reason})`,
        );
      }
      break;
    }
    case 'unchanged': {
      break;
    }
    default: {
      const _exhaustive: never = result;
      throw new Error(
        `unreachable FormatResult: ${JSON.stringify(_exhaustive)}`,
      );
    }
  }
}

try {
  await runHook();
} catch (error) {
  console.error(
    `${LOG_PREFIX} ${error instanceof Error ? error.message : String(error)}`,
  );
} finally {
  process.exit(0);
}
