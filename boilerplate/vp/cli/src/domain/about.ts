import pkg from "../../package.json" with { type: "json" };

/** The name people type to run this program: its first `bin` entry. */
export const NAME = Object.keys(pkg.bin)[0] ?? pkg.name;

export const { description: DESCRIPTION, version: VERSION } = pkg;
