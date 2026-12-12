import { inspect } from "node:util";

import { ansiFormatter } from "nostics/formatters/ansi";

import type { Problem } from "../domain/problems.ts";
import { unstyled } from "../domain/styles.ts";
import type { Styles } from "../domain/styles.ts";
import { toDiagnostic } from "./catalog.ts";
import type { createCatalog } from "./catalog.ts";

const causeChain = (cause: unknown) => {
  const chain: unknown[] = [];
  let next = cause;

  while (next !== undefined && !chain.includes(next)) {
    chain.push(next);
    next = next instanceof Error ? next.cause : undefined;
  }

  return chain;
};

const describeCause = (cause: unknown, showStack: boolean) => {
  if (!(cause instanceof Error)) {
    return inspect(cause);
  }

  if (showStack && cause.stack !== undefined) {
    return cause.stack;
  }

  return `${cause.name}: ${cause.message}`;
};

export const renderDiagnostic = (
  diagnostic: ReturnType<typeof toDiagnostic>,
  { bold, dim, red, yellow }: Styles
) =>
  ansiFormatter({ cyan: unstyled, gray: unstyled, bold, dim, red, yellow })(
    diagnostic
  );

export const describeProblem = (
  catalog: ReturnType<typeof createCatalog>,
  problem: Problem,
  styles: Styles
) => {
  const showStack = problem.code === "UNEXPECTED";

  return [
    renderDiagnostic(toDiagnostic(catalog, problem), styles),
    ...causeChain(problem.cause).map(
      (cause) => `caused by: ${describeCause(cause, showStack)}`
    ),
  ].join("\n");
};
