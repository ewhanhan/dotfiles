import { Help } from "@commander-js/extra-typings";

import { boldWhereColoured } from "../adapters/terminal.ts";
import { NAME } from "../domain/about.ts";
import { EXIT_STATUSES } from "../domain/problems.ts";

export const HELP_WIDTH = 80;

export const styleTitle = boldWhereColoured;

const helper = new Help();

helper.helpWidth = HELP_WIDTH;

const itemList = (
  heading: string,
  items: readonly (readonly [term: string, description: string])[]
) => {
  const termWidth = Math.max(...items.map(([term]) => term.length));

  return [
    styleTitle(heading),
    ...items.map(([term, description]) =>
      helper.formatItem(term, termWidth, description, helper)
    ),
    "",
  ];
};

export const TOP_LEVEL_EPILOGUE = [
  "",
  ...itemList(
    "Exit statuses:",
    EXIT_STATUSES.map(
      ({ meaning, status }) => [String(status), meaning] as const
    )
  ),
  `Run \`${NAME} help <command>\` or \`${NAME} <command> --help\` for one command.`,
].join("\n");
