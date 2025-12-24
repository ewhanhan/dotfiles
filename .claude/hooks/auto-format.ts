/**
 * Claude Code Hook: Auto-Format PostToolUse (Prettier-only)
 * ==========================================================
 * PostToolUse hook for Write, Edit, and MultiEdit tools that auto-formats files
 * using Prettier with proper config resolution.
 *
 * Key Features:
 * - Monorepo-aware config resolution
 * - Respects ignore files (.prettierignore, .gitignore) via `ignore` package
 * - Git-staging-safe (re-stages if file was staged)
 * - Graceful degradation (never blocks workflow)
 * - Checks Prettier availability before running
 *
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

import { existsSync, readFileSync, statSync } from "fs";
import { dirname, basename, extname, join, resolve, relative } from "path";
import { spawnSync } from "child_process";
import ignore, { type Ignore } from "ignore";

// ─────────────────────────────────────────────────────────────────────────────
// Types
// ─────────────────────────────────────────────────────────────────────────────

interface HookInput {
  tool_name: string;
  tool_input: {
    file_path?: string;
    content?: string;
  };
  tool_result?: {
    success?: boolean;
  };
}

type PackageManager = "pnpm" | "npm" | "yarn" | "bun";

interface ExecutionStrategy {
  /** Command array with at least one element (binary + args) */
  command: [string, ...string[]];
  cwd: string;
  isLocal: boolean;
}

interface FormatAttempt {
  configPath: string | null;
  projectRoot: string;
  success: boolean;
  modified: boolean;
  error?: string;
}

interface FormatResult {
  success: boolean;
  modified: boolean;
  attempts: FormatAttempt[];
}

interface ProjectContext {
  /** Absolute path to project root (VCS or monorepo marker) */
  projectRoot: string;

  /** Path to nearest Prettier config file, or null if none */
  configPath: string | null;

  /** Full chain of configs from nearest to root */
  configChain: Array<{ configPath: string; projectRoot: string }>;

  /** Detected package manager, or null */
  packageManager: PackageManager | null;

  /** Path to local prettier binary, or null */
  localBinaryPath: string | null;

  /** Root of node_modules containing local binary */
  nodeModulesRoot: string | null;

  /** Pre-built ignore checker with .gitignore + .prettierignore */
  ignoreChecker: Ignore;

  /** Whether prettier is available via any method */
  prettierAvailable: boolean;
}

// ─────────────────────────────────────────────────────────────────────────────
// Prettier Configuration
// ─────────────────────────────────────────────────────────────────────────────

const PRETTIER_COMMAND: [string, ...string[]] = ["prettier", "--write"];

const PRETTIER_CONFIG_FILES = [
  // JSON/YAML formats
  ".prettierrc",
  ".prettierrc.json",
  ".prettierrc.yml",
  ".prettierrc.yaml",
  ".prettierrc.json5",
  ".prettierrc.toml",
  // JavaScript formats
  ".prettierrc.js",
  "prettier.config.js",
  ".prettierrc.cjs",
  "prettier.config.cjs",
  ".prettierrc.mjs",
  "prettier.config.mjs",
  // TypeScript formats (Prettier 3.0+)
  ".prettierrc.ts",
  "prettier.config.ts",
  ".prettierrc.cts",
  "prettier.config.cts",
  ".prettierrc.mts",
  "prettier.config.mts",
];

// Extensions Prettier supports natively or with common plugins
const PRETTIER_EXTENSIONS = new Set([
  // JavaScript/TypeScript
  ".js",
  ".jsx",
  ".mjs",
  ".cjs",
  ".ts",
  ".tsx",
  ".mts",
  ".cts",
  // Web formats
  ".json",
  ".css",
  ".scss",
  ".less",
  ".html",
  ".vue",
  ".svelte",
  ".astro",
  // Documentation
  ".md",
  ".mdx",
  ".yaml",
  ".yml",
  // Query languages
  ".graphql",
  ".gql",
]);

// Monorepo marker files (to find workspace roots)
const MONOREPO_MARKERS = [
  "pnpm-workspace.yaml",
  "lerna.json",
  "rush.json",
  "nx.json",
  "turbo.json",
];

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────

const CONSTANTS = {
  /** Maximum file size to format (5MB) - larger files slow down formatters */
  MAX_FILE_SIZE_BYTES: 5 * 1024 * 1024,

  /** Timeout for prettier subprocess (30 seconds) */
  PRETTIER_TIMEOUT_MS: 30_000,

  /** Bytes to read for format-ignore pragma check */
  PRAGMA_CHECK_BYTES: 1024,

  /** Bytes to sample for binary file detection */
  BINARY_SAMPLE_BYTES: 512,
} as const;

// ─────────────────────────────────────────────────────────────────────────────
// Utility Functions
// ─────────────────────────────────────────────────────────────────────────────

/** Memoization cache for command availability (lives only for this invocation) */
const commandCache = new Map<string, boolean>();

function commandExists(cmd: string): boolean {
  const cached = commandCache.get(cmd);
  if (cached !== undefined) return cached;

  // Bun.which() returns path or null - faster than spawning `which`
  const result = Bun.which(cmd) !== null;
  commandCache.set(cmd, result);
  return result;
}

function isVcsRoot(dir: string): boolean {
  return existsSync(join(dir, ".git")) || existsSync(join(dir, ".hg"));
}

function isMonorepoRoot(dir: string): boolean {
  return MONOREPO_MARKERS.some((marker) => existsSync(join(dir, marker)));
}

function hasPackageJsonPrettierKey(dir: string): boolean {
  const pkgPath = join(dir, "package.json");
  if (!existsSync(pkgPath)) return false;

  try {
    const pkg = JSON.parse(readFileSync(pkgPath, "utf-8"));
    return "prettier" in pkg;
  } catch {
    return false;
  }
}

function buildIgnoreChecker(projectRoot: string): Ignore {
  const ig = ignore();

  // Always add node_modules as ignored
  ig.add("node_modules/");

  // Prettier respects .gitignore
  const gitignorePath = join(projectRoot, ".gitignore");
  if (existsSync(gitignorePath)) {
    try {
      ig.add(readFileSync(gitignorePath, "utf-8"));
    } catch {
      // Ignore read errors
    }
  }

  // Prettier-specific ignore file
  const prettierignorePath = join(projectRoot, ".prettierignore");
  if (existsSync(prettierignorePath)) {
    try {
      ig.add(readFileSync(prettierignorePath, "utf-8"));
    } catch {
      // Ignore read errors
    }
  }

  return ig;
}

function isFileIgnored(
  filePath: string,
  projectRoot: string,
  ignoreChecker: Ignore,
): boolean {
  try {
    const relativePath = relative(projectRoot, filePath);
    return ignoreChecker.ignores(relativePath);
  } catch {
    return false;
  }
}

/**
 * Single traversal to collect all project context needed for formatting.
 * Replaces multiple separate traversals for config, package manager, and binary detection.
 */
function buildProjectContext(filePath: string): ProjectContext {
  const fileDir = dirname(resolve(filePath));
  let current = fileDir;
  const root = resolve("/");

  // Results to collect
  let projectRoot = fileDir;
  let configPath: string | null = null;
  const configChain: Array<{ configPath: string; projectRoot: string }> = [];
  let packageManager: PackageManager | null = null;
  let localBinaryPath: string | null = null;
  let nodeModulesRoot: string | null = null;

  const lockfiles: Record<string, PackageManager> = {
    "pnpm-lock.yaml": "pnpm",
    "bun.lockb": "bun",
    "bun.lock": "bun",
    "yarn.lock": "yarn",
    "package-lock.json": "npm",
  };

  const seenConfigs = new Set<string>();

  // Single traversal - collect everything
  while (current !== root) {
    // 1. Check for local prettier binary (first match wins)
    if (!localBinaryPath) {
      const binPath = join(current, "node_modules", ".bin", "prettier");
      if (existsSync(binPath)) {
        localBinaryPath = binPath;
        nodeModulesRoot = current;
      }
    }

    // 2. Check for package manager lockfile (first match wins)
    if (!packageManager) {
      for (const [lockfile, pm] of Object.entries(lockfiles)) {
        if (existsSync(join(current, lockfile))) {
          packageManager = pm;
          break;
        }
      }
    }

    // 3. Check for Prettier config files (collect all for fallback chain)
    for (const configFile of PRETTIER_CONFIG_FILES) {
      const cfgPath = join(current, configFile);
      if (existsSync(cfgPath) && !seenConfigs.has(cfgPath)) {
        seenConfigs.add(cfgPath);
        configChain.push({ configPath: cfgPath, projectRoot: current });
        if (!configPath) {
          configPath = cfgPath;
        }
      }
    }

    // 4. Check package.json for "prettier" key
    const pkgPath = join(current, "package.json");
    if (!seenConfigs.has(pkgPath) && hasPackageJsonPrettierKey(current)) {
      seenConfigs.add(pkgPath);
      configChain.push({ configPath: pkgPath, projectRoot: current });
      if (!configPath) {
        configPath = pkgPath;
      }
    }

    // 5. Track project root (VCS or monorepo marker)
    if (isVcsRoot(current) || isMonorepoRoot(current)) {
      projectRoot = current;
    }

    // Move up
    const parent = dirname(current);
    if (parent === current) break;
    current = parent;
  }

  // Build ignore checker using discovered project root
  const ignoreChecker = buildIgnoreChecker(projectRoot);

  // Determine prettier availability from collected data
  const prettierAvailable =
    localBinaryPath !== null ||
    commandExists("prettier") ||
    (packageManager !== null &&
      commandExists(packageManager === "bun" ? "bunx" : packageManager)) ||
    commandExists("bunx") ||
    commandExists("npx");

  return {
    projectRoot,
    configPath,
    configChain,
    packageManager,
    localBinaryPath,
    nodeModulesRoot,
    ignoreChecker,
    prettierAvailable,
  };
}

async function hasFormatIgnorePragma(filePath: string): Promise<boolean> {
  try {
    // Read only the first chunk instead of entire file
    const chunk = await Bun.file(filePath)
      .slice(0, CONSTANTS.PRAGMA_CHECK_BYTES)
      .text();
    return (
      chunk.includes("@format-ignore") ||
      chunk.includes("@prettier-ignore-file")
    );
  } catch {
    return false;
  }
}

function wasFileStaged(filePath: string): boolean {
  try {
    const result = spawnSync("git", ["diff", "--cached", "--name-only"], {
      encoding: "utf-8",
      stdio: ["pipe", "pipe", "pipe"],
      cwd: dirname(filePath),
    });
    if (result.status !== 0) return false;

    const absPath = resolve(filePath);
    const stagedFiles = result.stdout.split("\n").filter(Boolean);

    // Get git root to resolve relative paths
    const rootResult = spawnSync("git", ["rev-parse", "--show-toplevel"], {
      encoding: "utf-8",
      stdio: ["pipe", "pipe", "pipe"],
      cwd: dirname(filePath),
    });
    if (rootResult.status !== 0) return false;

    const gitRoot = rootResult.stdout.trim();
    return stagedFiles.some((f) => resolve(gitRoot, f) === absPath);
  } catch {
    return false;
  }
}

function restageFile(filePath: string): void {
  try {
    const result = spawnSync("git", ["add", filePath], {
      encoding: "utf-8",
      stdio: ["pipe", "pipe", "pipe"],
      cwd: dirname(filePath),
    });
    if (result.status !== 0) {
      console.error(
        `[auto-format] Warning: failed to re-stage ${basename(filePath)}`,
      );
    }
  } catch {
    // Git not available - ignore
  }
}

async function isBinaryFile(filePath: string): Promise<boolean> {
  try {
    // Read only the first chunk instead of entire file
    const buffer = await Bun.file(filePath)
      .slice(0, CONSTANTS.BINARY_SAMPLE_BYTES)
      .arrayBuffer();
    const bytes = new Uint8Array(buffer);

    // Check for null bytes (common indicator of binary)
    for (const byte of bytes) {
      if (byte === 0) return true;
    }
    return false;
  } catch {
    return false;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Prettier Execution
// ─────────────────────────────────────────────────────────────────────────────

function buildPrettierCommand(
  filePath: string,
  configPath: string | null,
  ctx: ProjectContext,
): ExecutionStrategy {
  const baseArgs = [...PRETTIER_COMMAND.slice(1)];

  // Add config flag if we have a config
  function addConfigArgs(args: string[], cfgPath: string | null): string[] {
    if (!cfgPath) return args;
    return [...args, "--config", cfgPath];
  }

  // Strategy 1: Local binary (preferred - resolves plugins correctly)
  if (ctx.localBinaryPath && ctx.nodeModulesRoot) {
    const args = addConfigArgs(baseArgs, configPath);
    args.push(filePath);
    return {
      command: [ctx.localBinaryPath, ...args],
      cwd: ctx.nodeModulesRoot,
      isLocal: true,
    };
  }

  // Strategy 2: Package manager exec (only if command is available)
  if (ctx.packageManager) {
    const pmBinary = ctx.packageManager === "bun" ? "bunx" : ctx.packageManager;
    if (commandExists(pmBinary)) {
      const args = addConfigArgs(baseArgs, configPath);
      args.push(filePath);

      let pmCommand: [string, ...string[]];
      switch (ctx.packageManager) {
        case "pnpm":
          pmCommand = ["pnpm", "exec", "prettier", ...args];
          break;
        case "npm":
          pmCommand = ["npm", "exec", "--", "prettier", ...args];
          break;
        case "yarn":
          pmCommand = ["yarn", "prettier", ...args];
          break;
        case "bun":
          pmCommand = ["bunx", "prettier", ...args];
          break;
        default:
          throw new Error(
            `Unknown package manager: ${ctx.packageManager satisfies never}`,
          );
      }

      return {
        command: pmCommand,
        cwd: ctx.projectRoot,
        isLocal: true,
      };
    }
    // Package manager not in PATH, fall through to next strategy
  }

  // Strategy 3: bunx fallback (fast - Bun is optimized for speed)
  if (commandExists("bunx")) {
    const args = addConfigArgs(baseArgs, configPath);
    args.push(filePath);
    return {
      command: ["bunx", "prettier", ...args],
      cwd: ctx.projectRoot,
      isLocal: false,
    };
  }

  // Strategy 4: npx fallback (slower but universal)
  if (commandExists("npx")) {
    const args = addConfigArgs(baseArgs, configPath);
    args.push(filePath);
    return {
      command: ["npx", "prettier", ...args],
      cwd: ctx.projectRoot,
      isLocal: false,
    };
  }

  // Strategy 5: Global command (last resort - correctness risk)
  const args = addConfigArgs(baseArgs, configPath);
  args.push(filePath);
  return {
    command: ["prettier", ...args],
    cwd: ctx.projectRoot,
    isLocal: false,
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// Format Execution
// ─────────────────────────────────────────────────────────────────────────────

function formatFile(filePath: string, ctx: ProjectContext): FormatResult {
  const attempts: FormatAttempt[] = [];

  // Get file mtime before formatting
  let mtimeBefore: number;
  try {
    mtimeBefore = statSync(filePath).mtimeMs;
  } catch {
    return { success: false, modified: false, attempts: [] };
  }

  // Prettier requires config - if none found, we can't format
  if (ctx.configChain.length === 0) {
    return { success: false, modified: false, attempts: [] };
  }

  for (const { configPath, projectRoot } of ctx.configChain) {
    const strategy = buildPrettierCommand(filePath, configPath, ctx);

    try {
      const result = spawnSync(strategy.command[0], strategy.command.slice(1), {
        encoding: "utf-8",
        stdio: ["pipe", "pipe", "pipe"],
        cwd: strategy.cwd,
        timeout: CONSTANTS.PRETTIER_TIMEOUT_MS,
      });

      // Check if file was modified
      let modified = false;
      try {
        const mtimeAfter = statSync(filePath).mtimeMs;
        modified = mtimeAfter !== mtimeBefore;
      } catch {
        // Ignore stat errors
      }

      const attempt: FormatAttempt = {
        configPath,
        projectRoot,
        success: result.status === 0,
        modified,
        error: result.status !== 0 ? result.stderr?.trim() : undefined,
      };
      attempts.push(attempt);

      if (attempt.success) {
        return { success: true, modified, attempts };
      }

      // Log failure to stderr for visibility
      const cfgName = configPath ? basename(configPath) : "default";
      console.error(`[auto-format] prettier failed with ${cfgName}`);
      // Print first non-empty line of stderr
      const firstLine = result.stderr?.split("\n").find((line) => line.trim());
      if (firstLine) {
        console.error(`[auto-format]   ${firstLine}`);
      }
    } catch (err) {
      const attempt: FormatAttempt = {
        configPath,
        projectRoot,
        success: false,
        modified: false,
        error: err instanceof Error ? err.message : String(err),
      };
      attempts.push(attempt);
    }
  }

  return { success: false, modified: false, attempts };
}

// ─────────────────────────────────────────────────────────────────────────────
// Main Hook Logic
// ─────────────────────────────────────────────────────────────────────────────

/**
 * Validates that the parsed JSON matches the expected HookInput shape.
 */
function isValidHookInput(data: unknown): data is HookInput {
  if (typeof data !== "object" || data === null) return false;
  const obj = data as Record<string, unknown>;
  return (
    typeof obj.tool_name === "string" &&
    typeof obj.tool_input === "object" &&
    obj.tool_input !== null
  );
}

/**
 * Core hook logic extracted for single exit point pattern.
 * Returns void - all paths handled internally.
 */
async function runHook(): Promise<void> {
  // Parse and validate input
  let input: HookInput;
  try {
    const stdin = await Bun.stdin.text();
    const parsed = JSON.parse(stdin);
    if (!isValidHookInput(parsed)) {
      console.error(`[auto-format] Invalid hook input schema`);
      return;
    }
    input = parsed;
  } catch (err) {
    console.error(
      `[auto-format] Failed to parse hook input: ${err instanceof Error ? err.message : String(err)}`,
    );
    return;
  }

  // Only handle Write, Edit, and MultiEdit tools
  if (!["Write", "Edit", "MultiEdit"].includes(input.tool_name)) return;

  // Only format if tool succeeded
  if (input.tool_result?.success === false) return;

  const filePath = input.tool_input?.file_path;
  if (!filePath) return;

  // Resolve to absolute path
  let absPath: string;
  try {
    absPath = resolve(filePath);
  } catch (err) {
    console.error(
      `[auto-format] Cannot resolve path: ${err instanceof Error ? err.message : String(err)}`,
    );
    return;
  }

  // Check file exists
  if (!existsSync(absPath)) return;

  // Skip very large files - formatters can be slow
  try {
    const stats = statSync(absPath);
    if (stats.size > CONSTANTS.MAX_FILE_SIZE_BYTES) return;
  } catch {
    return;
  }

  // Skip binary files
  if (await isBinaryFile(absPath)) return;

  // Skip files with format-ignore pragma
  if (await hasFormatIgnorePragma(absPath)) return;

  // Check if extension is supported by Prettier
  const ext = extname(absPath).toLowerCase();
  if (!PRETTIER_EXTENSIONS.has(ext)) return;

  // Build project context (single traversal for all config/binary/pm detection)
  const ctx = buildProjectContext(absPath);

  // Check if Prettier is available
  if (!ctx.prettierAvailable) return;

  // Prettier requires config - respect project intent
  if (!ctx.configPath) return;

  // Check if file is ignored
  if (isFileIgnored(absPath, ctx.projectRoot, ctx.ignoreChecker)) return;

  // Check if file was staged before formatting
  const wasStaged = wasFileStaged(absPath);

  // Format the file with fallback chain
  const result = formatFile(absPath, ctx);

  if (result.success && result.modified) {
    // Re-stage if it was staged before
    if (wasStaged) {
      restageFile(absPath);
    }

    // Output informational message
    console.log(`\u2728 Formatted with prettier`);
    const successfulAttempt = result.attempts.find((a) => a.success);
    if (successfulAttempt?.configPath) {
      const relConfig = successfulAttempt.configPath.replace(
        Bun.env.HOME || "",
        "~",
      );
      console.log(`   Config: ${relConfig}`);
    }
  } else if (!result.success && result.attempts.length > 0) {
    // All attempts failed - log details for debugging
    console.error(
      `[auto-format] All ${result.attempts.length} config(s) failed for ${basename(absPath)}`,
    );
    for (const attempt of result.attempts) {
      // Print first non-empty line of error
      const firstLine = attempt.error?.split("\n").find((line) => line.trim());
      if (firstLine) {
        const cfgName = attempt.configPath
          ? basename(attempt.configPath)
          : "default";
        console.error(`[auto-format]   ${cfgName}: ${firstLine}`);
      }
    }
  }
}

// Single entry point with single exit
runHook().then(() => process.exit(0));
