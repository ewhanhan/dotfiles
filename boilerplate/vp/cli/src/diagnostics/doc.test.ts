import { readFileSync, writeFileSync } from "node:fs";
import path from "node:path";

import { describe, expect, it } from "vite-plus/test";

import { renderDiagnosticsDoc } from "./doc.ts";

const DOC = path.join(import.meta.dirname, "../../docs/diagnostics.md");

describe("docs/diagnostics.md", () => {
  it("is what the catalog generates, and a failed run rewrites it", ({
    onTestFailed,
  }) => {
    const generated = renderDiagnosticsDoc();

    onTestFailed(() => {
      writeFileSync(DOC, generated);
    });

    expect(readFileSync(DOC, "utf-8")).toBe(generated);
  });
});
