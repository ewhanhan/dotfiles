import * as fc from "fast-check";
import { describe, expect, it } from "vite-plus/test";

import { closest } from "./closest.ts";

const NAMES = ["status", "sync", "setup", "install", "logs"];

describe(closest, () => {
  it.each([
    { expected: "status", typed: "statsu" },
    { expected: "status", typed: "stats" },
    { expected: "install", typed: "instal" },
    { expected: "setup", typed: "stetup" },
    { expected: "logs", typed: "log" },
  ])("finds $expected for $typed", ({ expected, typed }) => {
    expect(closest(typed, NAMES)).toBe(expected);
  });

  it("counts swapping two neighbouring letters as one edit", () => {
    expect(closest("abdc", ["abxy", "abcd"])).toBe("abcd");
  });

  it("takes the first candidate when two are as close", () => {
    expect(closest("sat", ["set", "sit"])).toBe("set");
    expect(closest("sat", ["sit", "set"])).toBe("sit");
  });

  it.each([
    { reason: "more than three edits away", typed: "inxxxxl" },
    { reason: "less than 40% alike", typed: "zzs" },
    { reason: "empty", typed: "" },
  ])("suggests nothing for a name $reason", ({ typed }) => {
    expect(closest(typed, NAMES)).toBeNull();
  });

  it("returns each candidate for itself", async () => {
    await fc.assert(
      fc.property(
        fc.uniqueArray(fc.string({ minLength: 1 }), { minLength: 1 }),
        fc.nat(),
        (candidates, pick) => {
          const typed = candidates[pick % candidates.length] ?? "";

          expect(closest(typed, candidates)).toBe(typed);
        }
      )
    );
  });

  it("suggests only a candidate it was given", async () => {
    await fc.assert(
      fc.property(fc.string(), fc.array(fc.string()), (typed, candidates) => {
        expect([null, ...candidates]).toContain(closest(typed, candidates));
      })
    );
  });
});
