import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

import pkg from "../../package.json" with { type: "json" };

const MAIN = fileURLToPath(new URL("../../src/main.ts", import.meta.url));

const DOCS = new URL("../../docs/diagnostics.md", import.meta.url).href;

export const [NAME = pkg.name] = Object.keys(pkg.bin);

export const { version: VERSION } = pkg;

export const problemText = (code: string, why: string, fix: string) =>
  [
    `[${code}] ${why}`,
    `├▶ fix: ${fix}`,
    `╰▶ see: ${DOCS}#${code.toLowerCase()}`,
    "",
  ].join("\n");

/** Runs the program from source, with only the environment given. */
export const run = (
  args: readonly string[],
  env: Readonly<Record<string, string>> = {}
) => {
  const { status, stderr, stdout } = spawnSync(
    process.execPath,
    [MAIN, ...args],
    { encoding: "utf-8", env: { ...env } }
  );

  return { status, stderr, stdout };
};
