import { describe, expect, it } from "vite-plus/test";

import { NAME, problemText, run } from "../support/run.ts";

describe("greet", () => {
  it.each([
    { args: ["Ada"], stdout: "Hello, Ada.\n" },
    { args: ["Ada", "--shout"], stdout: "HELLO, ADA!\n" },
  ])("greet $args prints only the greeting", ({ args, stdout }) => {
    expect(run(["greet", ...args])).toStrictEqual({
      status: 0,
      stderr: "",
      stdout,
    });
  });

  it("puts the name in bold when FORCE_COLOR asks for colour", () => {
    expect(run(["greet", "Ada"], { FORCE_COLOR: "1" }).stdout).toBe(
      "Hello, \u001B[1mAda\u001B[22m.\n"
    );
  });

  it("refuses a blank name with exit status 2", () => {
    expect(run(["greet", "  "])).toStrictEqual({
      status: 2,
      stderr: problemText(
        "BLANK_NAME",
        "the name to greet, '  ', is blank",
        `give a name that is more than spaces, such as \`${NAME} greet Ada\``
      ),
      stdout: "",
    });
  });
});
