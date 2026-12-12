import { describe, expect, it } from "vite-plus/test";

import { greeting, parseName } from "./greeting.ts";
import { plainStyles } from "./styles.ts";
import type { Styles } from "./styles.ts";

const ADA = parseName("Ada") ?? expect.unreachable();

const tag = (name: string) => (text: string) => `<${name}>${text}</${name}>`;

const TAGGED: Styles = {
  bold: tag("bold"),
  dim: tag("dim"),
  red: tag("red"),
  yellow: tag("yellow"),
};

describe(parseName, () => {
  it.each(["", " ", "\t\n"])("refuses the blank name %j", (text) => {
    expect(parseName(text)).toBeNull();
  });

  it("keeps the name without the spaces around it", () => {
    expect(parseName("  Ada Lovelace ")).toBe("Ada Lovelace");
  });
});

describe(greeting, () => {
  it.each([
    { expected: "Hello, Ada.\n", shout: false },
    { expected: "HELLO, ADA!\n", shout: true },
  ])("greets with shout $shout", ({ expected, shout }) => {
    expect(greeting({ name: ADA, shout }, plainStyles)).toBe(expected);
  });

  it.each([
    { expected: "Hello, <bold>Ada</bold>.\n", shout: false },
    { expected: "HELLO, <bold>ADA</bold>!\n", shout: true },
  ])("styles only the name, with shout $shout", ({ expected, shout }) => {
    expect(greeting({ name: ADA, shout }, TAGGED)).toBe(expected);
  });
});
