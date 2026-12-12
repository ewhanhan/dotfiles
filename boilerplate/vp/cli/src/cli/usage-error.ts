import type {
  CommanderError,
  CommandUnknownOpts,
} from "@commander-js/extra-typings";

import type { Problem } from "../domain/problems.ts";
import { closest } from "../utils/closest.ts";

const CONJUNCTION = new Intl.ListFormat("en", { type: "conjunction" });

const unexpectedArguments = ({
  args,
  registeredArguments,
}: Pick<CommandUnknownOpts, "args" | "registeredArguments">) => {
  const extra = args.slice(registeredArguments.length).map((arg) => `'${arg}'`);

  return `unexpected argument${extra.length === 1 ? "" : "s"} ${CONJUNCTION.format(extra)}`;
};

export const usageProblem = (
  error: CommanderError,
  program: Pick<CommandUnknownOpts, "args" | "commands" | "registeredArguments">
) => {
  const [typed = ""] = program.args;

  if (error.code === "commander.unknownCommand") {
    return {
      closest: closest(
        typed,
        program.commands.map((command) => command.name())
      ),
      code: "UNKNOWN_COMMAND",
      name: typed,
    } satisfies Problem;
  }

  const command = program.commands.find(
    (subcommand) => subcommand.name() === typed
  );

  return {
    code: "USAGE",
    command: command?.name() ?? null,
    detail:
      error.code === "commander.excessArguments"
        ? unexpectedArguments(command ?? program)
        : error.message.replace(/^error: /u, ""),
  } satisfies Problem;
};

export const NO_COMMAND = {
  code: "USAGE",
  command: null,
  detail: "no command given",
} as const satisfies Problem;
