import { describe, expect, it } from "vite-plus/test";

import { exitStatusOf, ProblemError } from "./problems.ts";
import type { Problems } from "./problems.ts";

const UNEXPECTED = { cause: new Error("boom"), code: "UNEXPECTED" } as const;

const BLANK_NAME = { code: "BLANK_NAME", text: " " } as const;

describe(exitStatusOf, () => {
  it.each<{ expected: number; problems: Problems }>([
    { expected: 1, problems: [UNEXPECTED] },
    { expected: 2, problems: [BLANK_NAME] },
    { expected: 2, problems: [UNEXPECTED, BLANK_NAME] },
    { expected: 2, problems: [BLANK_NAME, UNEXPECTED] },
  ])(
    "gives $expected, the highest status of the problems",
    ({ expected, problems }) => {
      expect(exitStatusOf(problems)).toBe(expected);
    }
  );
});

describe(ProblemError, () => {
  it("names each code in its message and keeps the problems", () => {
    const error = new ProblemError([BLANK_NAME, UNEXPECTED]);

    expect({
      message: error.message,
      name: error.name,
      problems: error.problems,
    }).toStrictEqual({
      message: "BLANK_NAME, UNEXPECTED",
      name: "ProblemError",
      problems: [BLANK_NAME, UNEXPECTED],
    });
  });
});
