import { greeting } from "../domain/greeting.ts";
import type { Greeting } from "../domain/greeting.ts";
import type { Context } from "./context.ts";

export const greet = (request: Greeting, { show }: Context) => {
  show((styles) => greeting(request, styles));
};
