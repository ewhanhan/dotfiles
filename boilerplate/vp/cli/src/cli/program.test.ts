import { describe, expect, it } from "vite-plus/test";

import { createProgram } from "./program.ts";
import type { Invocation } from "./program.ts";

const SILENT = {
  colours: { stderr: false, stdout: false },
  stderr: { write: () => true },
  stdout: { write: () => true },
};

const invocationsOf = async (args: readonly string[]) => {
  const invocations: Invocation[] = [];

  await createProgram(SILENT, (invocation) => {
    invocations.push(invocation);
  }).parseAsync(args, { from: "user" });

  return invocations;
};

describe(createProgram, () => {
  it.each([
    { args: ["greet", "Ada"], request: { name: "Ada", shout: false } },
    {
      args: ["greet", " Ada ", "--shout"],
      request: { name: "Ada", shout: true },
    },
    {
      args: ["greet", "--shout", "Ada"],
      request: { name: "Ada", shout: true },
    },
  ])("$args runs greet with $request", async ({ args, request }) => {
    await expect(invocationsOf(args)).resolves.toStrictEqual([
      { command: "greet", request },
    ]);
  });

  it("refuses a blank name before it runs anything", async () => {
    await expect(invocationsOf(["greet", "  "])).rejects.toMatchObject({
      problems: [{ code: "BLANK_NAME", text: "  " }],
    });
  });
});
