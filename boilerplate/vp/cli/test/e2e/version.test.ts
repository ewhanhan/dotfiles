import { describe, expect, it } from "vite-plus/test";

import { run, VERSION } from "../support/run.ts";

describe("--version", () => {
  it("prints the version", () => {
    expect(run(["--version"])).toStrictEqual({
      status: 0,
      stderr: "",
      stdout: `${VERSION}\n`,
    });
  });
});
