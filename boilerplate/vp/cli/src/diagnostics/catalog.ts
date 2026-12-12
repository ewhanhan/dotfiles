import { defineDiagnostics } from "nostics";
import type { Diagnostic } from "nostics";

import { NAME } from "../domain/about.ts";
import type {
  Problem,
  ProblemCode,
  ProblemFields,
} from "../domain/problems.ts";

const didYouMean = (closest: string | null, rest: string) =>
  closest === null
    ? rest
    : `did you mean '${closest}'? ${rest.charAt(0).toUpperCase()}${rest.slice(1)}`;

type Text<Code extends ProblemCode> = (fields: ProblemFields[Code]) => string;

interface Entry<Code extends ProblemCode> {
  readonly example: Problem<Code>;
  readonly fix: Text<Code>;
  readonly why: Text<Code>;
}

type Entries = { readonly [Code in ProblemCode]: Entry<Code> };

export const ENTRIES: Entries = {
  BLANK_NAME: {
    example: { code: "BLANK_NAME", text: " " },
    fix: () =>
      `give a name that is more than spaces, such as \`${NAME} greet Ada\``,
    why: ({ text }) => `the name to greet, '${text}', is blank`,
  },
  UNEXPECTED: {
    example: {
      cause: new TypeError(
        "Cannot read properties of undefined (reading 'name')"
      ),
      code: "UNEXPECTED",
    },
    fix: () => `report it as a bug in ${NAME}, with all of this output`,
    why: () => `${NAME} stopped on an error it did not expect`,
  },
  UNKNOWN_COMMAND: {
    example: { closest: "greet", code: "UNKNOWN_COMMAND", name: "gret" },
    fix: ({ closest }) =>
      didYouMean(closest, `\`${NAME} --help\` lists every command`),
    why: ({ name }) => `unknown command '${name}'`,
  },
  USAGE: {
    example: {
      code: "USAGE",
      command: "greet",
      detail: "missing required argument 'name'",
    },
    fix: ({ command }) =>
      command === null
        ? `run \`${NAME} --help\` to see the commands and options`
        : `run \`${NAME} ${command} --help\` to see how to use it`,
    why: ({ detail }) => detail,
  },
};

export const createCatalog = (docsFile?: URL) =>
  defineDiagnostics({
    codes: ENTRIES,
    docsBase: (code) =>
      docsFile === undefined
        ? undefined
        : `${docsFile.href}#${code.toLowerCase()}`,
  });

type Handles = {
  readonly [Code in ProblemCode]: (
    problem: Problem<Code>
  ) => Diagnostic<undefined, Code>;
};

export const toDiagnostic = <Code extends ProblemCode>(
  catalog: Handles,
  problem: Problem<Code>
) => catalog[problem.code](problem);
