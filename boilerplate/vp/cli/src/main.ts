#!/usr/bin/env node
import type { Host } from "./adapters/host.ts";
import { runCli } from "./cli/program.ts";

const host: Host = {
  args: process.argv.slice(2),
  env: { ...process.env },
  setExitStatus: (status) => {
    process.exitCode = status;
  },
  stderr: process.stderr,
  stdout: process.stdout,
};

await runCli(host, new URL("../docs/diagnostics.md", import.meta.url));
