import { describe, expect, it } from "vite-plus/test";

import { NAME, run } from "../support/run.ts";

const ESCAPE = "\u001B[";

describe("help", () => {
  it.each([["--help"], ["-h"], ["help"]])(
    "%s lists the commands and the exit statuses on stdout",
    (...args) => {
      const { status, stderr, stdout } = run(args);

      expect({ status, stderr }).toStrictEqual({ status: 0, stderr: "" });
      expect(stdout).toContain(`Usage: ${NAME} [options] [command]`);
      expect(stdout).toMatch(/^ {2}greet +say hello to someone$/mu);
      expect(stdout).toContain("Exit statuses:");
    }
  );

  it("shows one command's help", () => {
    const { status, stdout } = run(["greet", "--help"]);

    expect(status).toBe(0);
    expect(stdout).toContain(`Usage: ${NAME} greet [options] <name>`);
  });

  it("has no colour when stdout is not a terminal", () => {
    expect(run(["--help"]).stdout).not.toContain(ESCAPE);
  });

  it("puts its titles in bold when FORCE_COLOR asks for colour", () => {
    expect(run(["--help"], { FORCE_COLOR: "1" }).stdout).toContain(
      `${ESCAPE}1mUsage:`
    );
  });

  it("goes to stderr, with exit status 2, when no command is given", () => {
    const { status, stderr, stdout } = run([]);

    expect({ status, stdout }).toStrictEqual({ status: 2, stdout: "" });
    expect(stderr).toContain(`Usage: ${NAME} [options] [command]`);
  });
});
