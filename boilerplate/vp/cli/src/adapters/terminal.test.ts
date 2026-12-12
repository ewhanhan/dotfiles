import { describe, expect, it } from "vite-plus/test";

import { hasColour, streamStyles } from "./terminal.ts";

describe(hasColour, () => {
  it.each([
    { env: {}, expected: true, isTTY: true },
    { env: {}, expected: false, isTTY: false },
    { env: { TERM: "dumb" }, expected: false, isTTY: true },
    { env: { NO_COLOR: "1" }, expected: false, isTTY: true },
    { env: { NO_COLOR: "" }, expected: true, isTTY: true },
    { env: { FORCE_COLOR: "1" }, expected: true, isTTY: false },
    { env: { FORCE_COLOR: "" }, expected: true, isTTY: false },
    { env: { FORCE_COLOR: "0" }, expected: false, isTTY: true },
    { env: { FORCE_COLOR: "false" }, expected: false, isTTY: true },
    { env: { FORCE_COLOR: "1", NO_COLOR: "1" }, expected: false, isTTY: true },
  ])(
    "$env on a terminal: $isTTY gives $expected",
    ({ env, expected, isTTY }) => {
      expect(hasColour(env, { isTTY })).toBe(expected);
    }
  );
});

describe(streamStyles, () => {
  const coloured = streamStyles({}, { isTTY: true });
  const plain = streamStyles({}, { isTTY: false });

  it.each([
    { style: "bold", styled: "\u001B[1mx\u001B[22m" },
    { style: "dim", styled: "\u001B[2mx\u001B[22m" },
    { style: "red", styled: "\u001B[31mx\u001B[39m" },
    { style: "yellow", styled: "\u001B[33mx\u001B[39m" },
  ] as const)(
    "$style styles text only where the stream has colour",
    ({ style, styled }) => {
      expect([coloured[style]("x"), plain[style]("x")]).toStrictEqual([
        styled,
        "x",
      ]);
    }
  );
});
