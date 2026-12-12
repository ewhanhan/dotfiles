import type { Styles } from "../domain/styles.ts";

export interface Context {
  readonly show: (line: (styles: Styles) => string) => void;
}
