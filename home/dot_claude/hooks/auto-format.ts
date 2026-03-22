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

import { statSync } from 'fs';
import { dirname, basename, extname, resolve } from 'path';
import { spawnSync } from 'child_process';

// Verified against actual Claude Code hook input and SDK (PostToolUseHookInput)
type BaseHookFields = {
  session_id: string;
  transcript_path: string;
  cwd: string;
  permission_mode?: string;
  agent_id?: string;
  agent_type?: string;
  hook_event_name: 'PostToolUse';
  tool_use_id: string;
};

type StructuredPatch = {
  oldStart: number;
  oldLines: number;
  newStart: number;
  newLines: number;
  lines: ReadonlyArray<string>;
};

type BaseToolInput = { file_path: string };

type EditOperation = {
  old_string: string;
  new_string: string;
  replace_all?: boolean;
};

type WriteToolInput = BaseToolInput & { content: string };
type EditToolInput = BaseToolInput & EditOperation;
type MultiEditToolInput = BaseToolInput & {
  edits: ReadonlyArray<EditOperation>;
};

type BaseToolResponse = {
  filePath: string;
  structuredPatch: ReadonlyArray<StructuredPatch>;
};

type WriteToolResponse = BaseToolResponse & {
  type: 'create' | 'update';
  content: string;
  originalFile: string | null;
};

type EditToolResponse = BaseToolResponse & {
  oldString: string;
  newString: string;
  originalFile: string;
  userModified: boolean;
  replaceAll: boolean;
};

type MultiEditToolResponse = BaseToolResponse & {
  originalFileContents: string;
  edits: ReadonlyArray<Required<EditOperation>>;
  userModified: boolean;
};

type WriteHookInput = BaseHookFields & {
  tool_name: 'Write';
  tool_input: WriteToolInput;
  tool_response: WriteToolResponse;
};

type EditHookInput = BaseHookFields & {
  tool_name: 'Edit';
  tool_input: EditToolInput;
  tool_response: EditToolResponse;
};

type MultiEditHookInput = BaseHookFields & {
  tool_name: 'MultiEdit';
  tool_input: MultiEditToolInput;
  tool_response: MultiEditToolResponse;
};

type HookInput = WriteHookInput | EditHookInput | MultiEditHookInput;

// Narrow type for the runtime path — only claims what the guard validates
type ValidatedHookInput = {
  tool_name: HookInput['tool_name'];
  tool_input: BaseToolInput;
};

type FormatResult =
  | { status: 'skipped' }
  | { status: 'formatted' }
  | { status: 'unchanged' }
  | { status: 'error'; message: string };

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
  const obj = data as Record<string, unknown>;

  const name = obj.tool_name;
  if (name !== 'Write' && name !== 'Edit' && name !== 'MultiEdit') {
    return false;
  }

  if (typeof obj.tool_input !== 'object' || obj.tool_input === null) {
    return false;
  }
  return (
    typeof (obj.tool_input as Record<string, unknown>).file_path === 'string'
  );
}

async function formatFile(absPath: string): Promise<FormatResult> {
  const ext = extname(absPath).toLowerCase();
  if (!PRETTIER_EXTENSIONS.has(ext)) {
    return { status: 'skipped' };
  }

  try {
    if (statSync(absPath).size > MAX_FILE_SIZE_BYTES) {
      return { status: 'skipped' };
    }
  } catch {
    return { status: 'skipped' };
  }

  const [isBinary, hasPragma] = await Promise.all([
    isBinaryFile(absPath),
    hasFormatIgnorePragma(absPath),
  ]);
  if (isBinary || hasPragma) {
    return { status: 'skipped' };
  }

  // cwd is the file's directory so prettier walks up from there for config resolution
  const result = spawnSync('bunx', ['prettier', '--write', absPath], {
    cwd: dirname(absPath),
    encoding: 'utf-8',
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

    const firstLine = result.stderr?.split('\n').find(line => line.trim());
    return {
      status: 'error',
      message:
        firstLine ?
          `prettier failed for ${file}: ${firstLine}`
        : `prettier failed for ${file}`,
    };
  }

  // prettier --write prints "<path> <time>ms (unchanged)" when no changes
  const isFormatted = !result.stdout?.includes('(unchanged)');
  return { status: isFormatted ? 'formatted' : 'unchanged' };
}

async function runHook(): Promise<void> {
  let input: ValidatedHookInput;
  try {
    const stdin = await Bun.stdin.text();
    const parsed = JSON.parse(stdin);
    if (!isValidHookInput(parsed)) {
      return;
    }
    input = parsed;
  } catch (err) {
    console.error(`[auto-format] ${err instanceof Error ? err.message : err}`);
    return;
  }

  const result = await formatFile(resolve(input.tool_input.file_path));

  switch (result.status) {
    case 'formatted':
      console.log('\u2728 Formatted with prettier');
      break;
    case 'error':
      console.error(`[auto-format] ${result.message}`);
      break;
    case 'skipped':
    case 'unchanged':
      break;
    default: {
      const _exhaustive: never = result;
      return _exhaustive;
    }
  }
}

try {
  await runHook();
} catch (err) {
  console.error(`[auto-format] ${err instanceof Error ? err.message : err}`);
} finally {
  process.exit(0);
}
