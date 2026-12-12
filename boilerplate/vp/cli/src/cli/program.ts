import { Command, CommanderError } from "@commander-js/extra-typings";

import type { Context } from "../actions/context.ts";
import { greet } from "../actions/greet.ts";
import type { Host } from "../adapters/host.ts";
import { hasColour, streamStyles } from "../adapters/terminal.ts";
import { createCatalog } from "../diagnostics/catalog.ts";
import { describeProblem } from "../diagnostics/report.ts";
import { DESCRIPTION, NAME, VERSION } from "../domain/about.ts";
import { parseName } from "../domain/greeting.ts";
import type { Greeting } from "../domain/greeting.ts";
import { exitStatusOf, ProblemError } from "../domain/problems.ts";
import type { Problems } from "../domain/problems.ts";
import { HELP_WIDTH, styleTitle, TOP_LEVEL_EPILOGUE } from "./help.ts";
import { NO_COMMAND, usageProblem } from "./usage-error.ts";

type Writer = Pick<NodeJS.WritableStream, "write">;

interface Requests {
  readonly greet: Greeting;
}

type CommandName = keyof Requests;

export type Invocation<Name extends CommandName = CommandName> = {
  readonly [N in Name]: { readonly command: N; readonly request: Requests[N] };
}[Name];

export type Run = (invocation: Invocation) => Promise<void> | void;

type Actions = {
  readonly [N in CommandName]: (
    request: Requests[N],
    context: Context
  ) => Promise<void> | void;
};

const ACTIONS: Actions = { greet };

const dispatch = async <Name extends CommandName>(
  { command, request }: Invocation<Name>,
  context: Context
) => {
  await ACTIONS[command](request, context);
};

export const createProgram = (
  {
    colours,
    stderr,
    stdout,
  }: {
    readonly colours: { readonly stderr: boolean; readonly stdout: boolean };
    readonly stderr: Writer;
    readonly stdout: Writer;
  },
  run: Run
) => {
  const program = new Command(NAME)
    .description(DESCRIPTION)
    .version(VERSION, "--version", "print the version")
    .helpOption("-h, --help", "show this help")
    .exitOverride()
    .showSuggestionAfterError(false)
    .configureHelp({
      styleTitle,
      subcommandTerm: (command) => command.name(),
    })
    .configureOutput({
      getErrHasColors: () => colours.stderr,
      getErrHelpWidth: () => HELP_WIDTH,
      getOutHasColors: () => colours.stdout,
      getOutHelpWidth: () => HELP_WIDTH,
      // oxlint-disable-next-line no-empty-function -- commander must print nothing: runCli prints usage errors itself
      outputError: () => {},
      writeErr: (text) => {
        stderr.write(text);
      },
      writeOut: (text) => {
        stdout.write(text);
      },
    })
    .addHelpText("after", TOP_LEVEL_EPILOGUE);

  const greetCommand = program
    .command("greet")
    .description("say hello to someone")
    .argument("<name>", "who to greet")
    .option("--shout", "greet in capitals");

  greetCommand.action(async (text, { shout = false }) => {
    const name = parseName(text);

    if (name === null) {
      throw new ProblemError([{ code: "BLANK_NAME", text }]);
    }

    await run({ command: "greet", request: { name, shout } });
  });

  return program;
};

export const runCli = async (host: Host, docsFile: URL) => {
  const catalog = createCatalog(docsFile);

  const fail = (problems: Problems) => {
    const styles = streamStyles(host.env, host.stderr);

    host.setExitStatus(exitStatusOf(problems));

    for (const problem of problems) {
      host.stderr.write(`${describeProblem(catalog, problem, styles)}\n`);
    }
  };

  const context: Context = {
    show: (line) => {
      host.stdout.write(line(streamStyles(host.env, host.stdout)));
    },
  };

  const program = createProgram(
    {
      colours: {
        stderr: hasColour(host.env, host.stderr),
        stdout: hasColour(host.env, host.stdout),
      },
      stderr: host.stderr,
      stdout: host.stdout,
    },
    async (invocation) => {
      await dispatch(invocation, context);
    }
  );

  try {
    await program.parseAsync(host.args, { from: "user" });
  } catch (error) {
    if (error instanceof ProblemError) {
      fail(error.problems);
    } else if (!(error instanceof CommanderError)) {
      fail([{ cause: error, code: "UNEXPECTED" }]);
    } else if (error.exitCode === 0) {
      host.setExitStatus(0);
    } else if (error.code === "commander.help") {
      host.setExitStatus(exitStatusOf([NO_COMMAND]));
    } else {
      fail([usageProblem(error, program)]);
    }
  }
};
