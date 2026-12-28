# my-cli

A command-line program on [Vite+](https://viteplus.dev/guide/). Each layer of `src/` has one job, and the linter refuses imports that cross the layers the wrong way.

## Start a project

1. Set `name` and the `bin` key in `package.json`. The help, the error messages, and the tests read the program's name from there.
2. Run `vp test`. After a rename, its first run rewrites `docs/diagnostics.md` and fails once. Run it again.
3. Replace the `greet` command with your own. See [Add a command](#add-a-command).

## Commands

| Command | What it does |
| --- | --- |
| `vp install` | Installs the dependencies and the pre-commit hook |
| `vp check` | Formats, lints, and type checks |
| `vp test` | Runs the `unit`, `e2e`, and `invariants` suites |
| `vp pack` | Builds `dist/main.mjs`, the file `bin` points at |
| `vp run coverage` | Runs the tests with coverage |
| `vp run mutation` | Runs Stryker on `src/domain/`, `src/utils/`, and `terminal.ts` |

## Dependencies

Every version is in the `catalog` in `pnpm-workspace.yaml`, and `package.json` refers to it with `catalog:`.

- `vp add <name>` puts a new dependency's version in the catalog.
- `vp update --latest` upgrades the whole catalog. Keep `vite` in `devDependencies`: no code imports it, but without it this command leaves Vite+'s core behind.
- To add a workspace, list its folder under `packages` in `pnpm-workspace.yaml` and use `catalog:` in its `package.json`.

## Layers

| Path | Holds |
| --- | --- |
| `src/main.ts` | The only code that touches `process`. It builds a `Host` and runs `runCli`. |
| `src/cli/` | The commander program, help text, and usage errors |
| `src/actions/` | One function for each command. Actions get what they need in a `Context`. |
| `src/domain/` | Pure logic: no filesystem, processes, network, or environment |
| `src/adapters/` | The `Host` type and the terminal's colours |
| `src/diagnostics/` | The error catalog and the renderer for errors |
| `src/utils/` | Helpers that know nothing about this program |

`tools/layers.ts` holds the import rules, and `vp lint` applies them. `tools/layers.test.ts` lints one planted violation for each rule in `test/fixture/planted/` and checks the exact refusal.

stdout holds only the result. Errors go to stderr. Colour follows `NO_COLOR`, `FORCE_COLOR`, and whether the stream is a terminal.

## Add a command

1. Write its logic in `src/domain/` and its action in `src/actions/`.
2. In `src/cli/program.ts`, add its request type to `Requests` and its action to `ACTIONS`.
3. Register it in `createProgram`. Parse each argument into a domain type there, as `greet` does with `parseName`.
4. Add an e2e test in `test/e2e/` that runs the program and checks its stdout, stderr, and exit status. Each test there starts the program itself, so `vite.config.ts` turns off `landmines/no-cold-start-in-test` for that folder.

## Add an error

1. In `src/domain/problems.ts`, add the code and its fields to `ProblemFields`, and its exit status to `EXIT_STATUS_BY_CODE`.
2. In `src/diagnostics/catalog.ts`, add an entry with an `example`, a `why`, and a `fix`. Start both texts in lower case, with no full stop.
3. Throw `new ProblemError([{ code: "YOUR_CODE", ... }])`.
4. Run `vp test` to rewrite `docs/diagnostics.md`. Each error links to its section of that file.
