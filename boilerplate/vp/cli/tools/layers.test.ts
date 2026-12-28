import { spawnSync } from "node:child_process";
import { mkdtempSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";

import { beforeAll, describe, expect, it } from "vite-plus/test";
import * as z from "zod";

import { layerOverrides } from "./layers.ts";

const VP = path.join(import.meta.dirname, "../node_modules/.bin/vp");
const PLANTED = path.join(import.meta.dirname, "../test/fixture/planted");

const Report = z.object({
  diagnostics: z.array(
    z.object({
      filename: z.string(),
      help: z.string().optional(),
      message: z.string(),
    })
  ),
  number_of_files: z.number(),
});

// WARNING: a vp that inherits VP_RAW_SUBCOMMAND from `vp test` prints a note on stderr.
const LINT_ENV = Object.fromEntries(
  Object.entries(process.env).filter(([key]) => key !== "VP_RAW_SUBCOMMAND")
);

const lintPlanted = () => {
  const dir = mkdtempSync(path.join(tmpdir(), "layers-"));

  try {
    const config = path.join(dir, ".oxlintrc.json");
    writeFileSync(config, JSON.stringify({ overrides: layerOverrides }));

    const lint = spawnSync(
      VP,
      ["lint", "-c", config, "--format", "json", PLANTED],
      { encoding: "utf-8", env: LINT_ENV }
    );

    if (lint.status !== 1 || lint.stderr !== "") {
      throw new Error(
        `vp lint should exit 1 with refusals and an empty stderr, but exited ${String(lint.status)}:\n${String(lint.error ?? lint.stderr)}`
      );
    }

    return Report.parse(JSON.parse(lint.stdout));
  } finally {
    rmSync(dir, { force: true, recursive: true });
  }
};

const IMPORTS_ACTIONS_OR_CLI =
  "import is restricted from being used by a pattern. domain and adapters import nothing from actions/ or cli/.";

const DOMAIN_IS_PURE =
  "import is restricted from being used by a pattern. domain has no filesystem, processes, network or environment.";

const PROCESS = "Only src/main.ts touches the process.";

const IMPORTS_DIAGNOSTICS =
  "import is restricted from being used by a pattern. Only src/cli/ imports diagnostics/.";

const STYLE_TEXT =
  "import from 'node:util' is restricted. Only src/adapters/terminal.ts imports styleText from node:util.";

const CONSOLE = "Write through the Host's stdout or stderr, not console.";

const CONSOLE_CALL =
  "Unexpected console statement. Delete this console statement.";

const PLANTED_FILES = [
  {
    file: "src/actions/cli.ts",
    refused: [
      "'../cli/program.ts' import is restricted from being used by a pattern. actions imports nothing from cli/.",
    ],
    rule: "actions/ imports nothing from cli/",
  },
  {
    file: "src/actions/diagnostics.ts",
    refused: [`'../diagnostics/catalog.ts' ${IMPORTS_DIAGNOSTICS}`],
    rule: "actions/ imports nothing from diagnostics/",
  },
  {
    file: "src/actions/global-this.ts",
    refused: [
      `'global.process' is restricted from being used. ${PROCESS}`,
      `'globalThis.process' is restricted from being used. ${PROCESS}`,
      `'globalThis.process' is restricted from being used. ${PROCESS}`,
    ],
    rule: "no layer reaches the process through global or globalThis",
  },
  {
    file: "src/actions/nostics.ts",
    refused: [
      "'nostics' import is restricted from being used. Only src/diagnostics/ imports nostics.",
    ],
    rule: "only diagnostics/ imports nostics",
  },
  {
    file: "src/actions/style.ts",
    refused: [`'styleText' ${STYLE_TEXT}`],
    rule: "only adapters/terminal.ts imports styleText",
  },
  {
    file: "src/actions/util-default.ts",
    refused: [`'default' ${STYLE_TEXT}`],
    rule: "the default import of node:util counts as styleText",
  },
  {
    file: "src/adapters/actions.ts",
    refused: [`'../actions/greet.ts' ${IMPORTS_ACTIONS_OR_CLI}`],
    rule: "adapters/ imports nothing from actions/",
  },
  {
    file: "src/adapters/cli.ts",
    refused: [`'../cli/program.ts' ${IMPORTS_ACTIONS_OR_CLI}`],
    rule: "adapters/ imports nothing from cli/",
  },
  {
    file: "src/adapters/diagnostics.ts",
    refused: [`'../diagnostics/catalog.ts' ${IMPORTS_DIAGNOSTICS}`],
    rule: "adapters/ imports nothing from diagnostics/",
  },
  {
    file: "src/adapters/process-default.ts",
    refused: [
      `'node:process' import is restricted from being used. ${PROCESS}`,
    ],
    rule: "no layer takes the default import of node:process",
  },
  {
    file: "src/adapters/process-named.ts",
    refused: [
      `'node:process' import is restricted from being used. ${PROCESS}`,
    ],
    rule: "no layer takes a named import from node:process",
  },
  {
    file: "src/adapters/process.ts",
    refused: [
      `Unexpected use of 'process'. ${PROCESS} Use a local variable or function parameter instead of the restricted global.`,
    ],
    rule: "no layer uses the process global",
  },
  {
    file: "src/adapters/terminal.ts",
    refused: [],
    rule: "adapters/terminal.ts imports styleText",
  },
  {
    file: "src/cli/console.ts",
    refused: [
      CONSOLE_CALL,
      `'globalThis.console' is restricted from being used. ${CONSOLE}`,
    ],
    rule: "no layer writes through console",
  },
  {
    file: "src/domain/actions.ts",
    refused: [`'../actions/greet.ts' ${IMPORTS_ACTIONS_OR_CLI}`],
    rule: "domain/ imports nothing from actions/",
  },
  {
    file: "src/domain/adapters.ts",
    refused: [`'../adapters/terminal.ts' ${DOMAIN_IS_PURE}`],
    rule: "domain/ imports nothing from adapters/",
  },
  {
    file: "src/domain/cli.ts",
    refused: [`'../cli/program.ts' ${IMPORTS_ACTIONS_OR_CLI}`],
    rule: "domain/ imports nothing from cli/",
  },
  {
    file: "src/domain/commander.ts",
    refused: [
      "'commander' import is restricted from being used. Only src/cli/ imports commander.",
    ],
    rule: "only cli/ imports commander",
  },
  {
    file: "src/domain/diagnostics.ts",
    refused: [`'../diagnostics/catalog.ts' ${IMPORTS_DIAGNOSTICS}`],
    rule: "domain/ imports nothing from diagnostics/",
  },
  {
    file: "src/domain/fs.ts",
    refused: [`'node:fs' ${DOMAIN_IS_PURE}`],
    rule: "domain/ imports no node: module",
  },
  {
    file: "src/domain/nostics-subpath.ts",
    refused: [
      "'nostics/formatters/ansi' import is restricted from being used by a pattern. Only src/diagnostics/ imports nostics.",
    ],
    rule: "only diagnostics/ imports a nostics subpath",
  },
  {
    file: "src/main.ts",
    refused: [
      CONSOLE_CALL,
      `'globalThis.console' is restricted from being used. ${CONSOLE}`,
    ],
    rule: "main.ts touches the process but writes nothing through console",
  },
  {
    file: "src/utils/domain.ts",
    refused: [
      "'../domain/greeting.ts' import is restricted from being used by a pattern. utils knows nothing about the rest of the program.",
    ],
    rule: "utils/ imports nothing from the rest of the program",
  },
] as const;

const byText = (a: string, b: string) => a.localeCompare(b);

const plantedFiles = () =>
  readdirSync(PLANTED, { encoding: "utf-8", recursive: true })
    .filter((name) => name.endsWith(".ts"))
    .toSorted(byText);

describe("layer fences", () => {
  let report: z.infer<typeof Report>;

  beforeAll(() => {
    report = lintPlanted();
  });

  const refusedIn = (file: string) =>
    report.diagnostics
      .filter(({ filename }) => path.relative(PLANTED, filename) === file)
      .map(({ help, message }) =>
        help === undefined ? message : `${message} ${help}`
      )
      .toSorted(byText);

  it.each(PLANTED_FILES)("$file: $rule", ({ file, refused }) => {
    expect(refusedIn(file)).toStrictEqual(refused.toSorted(byText));
  });

  it("has one row for each planted file", () => {
    expect(PLANTED_FILES.map(({ file }) => file)).toStrictEqual(plantedFiles());
  });

  it("lints every planted file", () => {
    expect(report.number_of_files).toBe(plantedFiles().length);
  });
});
