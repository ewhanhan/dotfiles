export type Styles = Readonly<
  Record<"bold" | "dim" | "red" | "yellow", (text: string) => string>
>;

export const unstyled = (text: string) => text;

export const plainStyles: Styles = {
  bold: unstyled,
  dim: unstyled,
  red: unstyled,
  yellow: unstyled,
};
