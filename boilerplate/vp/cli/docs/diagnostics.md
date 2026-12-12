<!-- Generated from src/diagnostics/catalog.ts. `vp test` rewrites it when it is out of date. Do not edit it by hand. -->

# my-cli error codes

Each section is one code that my-cli prints when a run ends with an error. my-cli links each error to its section.

## BLANK_NAME

- Why: the name to greet, ' ', is blank
- Fix: give a name that is more than spaces, such as `my-cli greet Ada`

Example:

```text
[BLANK_NAME] the name to greet, ' ', is blank
╰▶ fix: give a name that is more than spaces, such as `my-cli greet Ada`
```

## UNEXPECTED

- Why: my-cli stopped on an error it did not expect
- Fix: report it as a bug in my-cli, with all of this output

Example:

```text
[UNEXPECTED] my-cli stopped on an error it did not expect
╰▶ fix: report it as a bug in my-cli, with all of this output
```

## UNKNOWN_COMMAND

- Why: unknown command 'gret'
- Fix: did you mean 'greet'? `my-cli --help` lists every command

Example:

```text
[UNKNOWN_COMMAND] unknown command 'gret'
╰▶ fix: did you mean 'greet'? `my-cli --help` lists every command
```

## USAGE

- Why: missing required argument 'name'
- Fix: run `my-cli greet --help` to see how to use it

Example:

```text
[USAGE] missing required argument 'name'
╰▶ fix: run `my-cli greet --help` to see how to use it
```
