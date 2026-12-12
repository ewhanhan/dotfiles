export const EXIT_STATUSES = [
  { meaning: "The command did what was asked.", status: 0 },
  { meaning: "The command failed.", status: 1 },
  {
    meaning: "The command line is wrong. Nothing was changed.",
    status: 2,
  },
] as const;

type ExitStatus = (typeof EXIT_STATUSES)[number]["status"];

export interface ProblemFields {
  readonly BLANK_NAME: { readonly text: string };
  readonly UNEXPECTED: { readonly cause: unknown };
  readonly UNKNOWN_COMMAND: {
    readonly closest: string | null;
    readonly name: string;
  };
  readonly USAGE: {
    readonly command: string | null;
    readonly detail: string;
  };
}

export type ProblemCode = keyof ProblemFields;

export type Problem<Code extends ProblemCode = ProblemCode> = {
  readonly [C in Code]: {
    readonly cause?: unknown;
    readonly code: C;
  } & ProblemFields[C];
}[Code];

export type Problems = readonly [Problem, ...Problem[]];

const EXIT_STATUS_BY_CODE = {
  BLANK_NAME: 2,
  UNEXPECTED: 1,
  UNKNOWN_COMMAND: 2,
  USAGE: 2,
} as const satisfies Record<ProblemCode, ExitStatus>;

export class ProblemError extends Error {
  readonly problems: Problems;

  constructor(problems: Problems) {
    super(problems.map(({ code }) => code).join(", "));
    this.name = "ProblemError";
    this.problems = problems;
  }
}

export const exitStatusOf = (problems: Problems) =>
  Math.max(...problems.map(({ code }) => EXIT_STATUS_BY_CODE[code]));
