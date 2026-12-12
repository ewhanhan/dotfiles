import { describe, expect, it } from "vite-plus/test";

import { NAME } from "../domain/about.ts";
import { createCatalog, ENTRIES, toDiagnostic } from "./catalog.ts";

const catalog = createCatalog();

const breaksVoice = (text: string) =>
  /^\p{Lu}/u.test(text) || text.endsWith(".");

describe("catalog", () => {
  it.each(Object.values(ENTRIES))(
    "$example.code: why and fix start in lower case, with no full stop",
    ({ example }) => {
      const { fix = "", message } = toDiagnostic(catalog, example);

      expect([message, fix].filter(breaksVoice)).toStrictEqual([]);
    }
  );
});

describe("UNKNOWN_COMMAND", () => {
  it.each([
    {
      closest: "greet",
      fix: `did you mean 'greet'? \`${NAME} --help\` lists every command`,
    },
    { closest: null, fix: `\`${NAME} --help\` lists every command` },
  ])("suggests $closest", ({ closest, fix }) => {
    expect(
      toDiagnostic(catalog, { closest, code: "UNKNOWN_COMMAND", name: "x" }).fix
    ).toBe(fix);
  });
});

describe("USAGE", () => {
  it.each([
    {
      command: null,
      fix: `run \`${NAME} --help\` to see the commands and options`,
    },
    {
      command: "greet",
      fix: `run \`${NAME} greet --help\` to see how to use it`,
    },
  ])("points $command at its help", ({ command, fix }) => {
    expect(
      toDiagnostic(catalog, { command, code: "USAGE", detail: "x" }).fix
    ).toBe(fix);
  });
});
