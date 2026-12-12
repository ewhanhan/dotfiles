import { styleText } from "node:util";

import { plainStyles } from "../domain/styles.ts";
import type { Styles } from "../domain/styles.ts";
import type { Host } from "./host.ts";

type Stream = Pick<Host["stderr"], "isTTY">;

const FORCED_OFF = new Set(["0", "false"]);

export const hasColour = (env: Host["env"], { isTTY }: Stream) => {
  if ((env.NO_COLOR ?? "") !== "") {
    return false;
  }

  if (env.FORCE_COLOR !== undefined) {
    return !FORCED_OFF.has(env.FORCE_COLOR);
  }

  return isTTY && env.TERM !== "dumb";
};

const styled = (format: Parameters<typeof styleText>[0]) => (text: string) =>
  styleText(format, text, { validateStream: false });

const COLOURED: Styles = {
  bold: styled("bold"),
  dim: styled("dim"),
  red: styled("red"),
  yellow: styled("yellow"),
};

export const boldWhereColoured = styled("bold");

export const streamStyles = (env: Host["env"], stream: Stream) =>
  hasColour(env, stream) ? COLOURED : plainStyles;
