import { NAME } from "../domain/about.ts";
import { plainStyles } from "../domain/styles.ts";
import { createCatalog, ENTRIES, toDiagnostic } from "./catalog.ts";
import { renderDiagnostic } from "./report.ts";

const section = (diagnostic: ReturnType<typeof toDiagnostic>) => [
  `## ${diagnostic.code}`,
  "",
  `- Why: ${diagnostic.message}`,
  `- Fix: ${diagnostic.fix ?? ""}`,
  "",
  "Example:",
  "",
  "```text",
  renderDiagnostic(diagnostic, plainStyles),
  "```",
];

export const renderDiagnosticsDoc = () => {
  const catalog = createCatalog();

  return [
    "<!-- Generated from src/diagnostics/catalog.ts. `vp test` rewrites it when it is out of date. Do not edit it by hand. -->",
    "",
    `# ${NAME} error codes`,
    "",
    `Each section is one code that ${NAME} prints when a run ends with an error. ${NAME} links each error to its section.`,
    ...Object.values(ENTRIES).flatMap(({ example }) => [
      "",
      ...section(toDiagnostic(catalog, example)),
    ]),
    "",
  ].join("\n");
};
