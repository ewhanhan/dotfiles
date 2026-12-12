import * as z from "zod";

import type { Styles } from "./styles.ts";

const NameSchema = z.string().trim().min(1).brand<"Name">();

export type Name = z.infer<typeof NameSchema>;

export interface Greeting {
  readonly name: Name;
  readonly shout: boolean;
}

export const parseName = (text: string) => {
  const parsed = NameSchema.safeParse(text);

  return parsed.success ? parsed.data : null;
};

export const greeting = ({ name, shout }: Greeting, { bold }: Styles) =>
  shout ? `HELLO, ${bold(name.toUpperCase())}!\n` : `Hello, ${bold(name)}.\n`;
