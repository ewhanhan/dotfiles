import { describe, expect, it } from "vite-plus/test";

import { NAME, problemText, run } from "../support/run.ts";

const TOP_LEVEL_FIX = `run \`${NAME} --help\` to see the commands and options`;

const GREET_FIX = `run \`${NAME} greet --help\` to see how to use it`;

const usageError = (detail: string, fix: string) => ({
  status: 2,
  stderr: problemText("USAGE", detail, fix),
  stdout: "",
});

describe("usage errors", () => {
  it.each([
    {
      args: ["--bogus"],
      detail: "unknown option '--bogus'",
      fix: TOP_LEVEL_FIX,
    },
    {
      args: ["greet"],
      detail: "missing required argument 'name'",
      fix: GREET_FIX,
    },
    {
      args: ["greet", "Ada", "extra"],
      detail: "unexpected argument 'extra'",
      fix: GREET_FIX,
    },
    {
      args: ["greet", "Ada", "extra", "more"],
      detail: "unexpected arguments 'extra' and 'more'",
      fix: GREET_FIX,
    },
    {
      args: ["greet", "--bogus", "Ada"],
      detail: "unknown option '--bogus'",
      fix: GREET_FIX,
    },
  ])("$args exits 2 and points at the help", ({ args, detail, fix }) => {
    expect(run(args)).toStrictEqual(usageError(detail, fix));
  });

  it.each([
    {
      fix: `did you mean 'greet'? \`${NAME} --help\` lists every command`,
      typed: "gret",
    },
    { fix: `\`${NAME} --help\` lists every command`, typed: "zzzzzz" },
  ])("an unknown command $typed exits 2", ({ fix, typed }) => {
    expect(run([typed])).toStrictEqual({
      status: 2,
      stderr: problemText("UNKNOWN_COMMAND", `unknown command '${typed}'`, fix),
      stdout: "",
    });
  });
});
