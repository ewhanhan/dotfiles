---
name: validate-implementation
description: >-
  Enforce rigorous post-implementation validation through observable evidence.
  This skill should be activated proactively after completing any implementation
  task — writing code, scripts, configuration, templates, or any "build this"
  work. Use after "write a script that", "add a function to", "set up X",
  "configure Y", "implement Z", "create a component for", "modify X to do Y",
  "refactor X", "add support for", or any task where Claude produces new or
  changed code/config. Do not activate for bug fixes where something is broken
  and needs fixing (use validate-fix instead), pure documentation edits, or
  tasks where the user explicitly declines validation.
---

# Validate Implementation

Intent is not behavior. Code that "looks correct" is untested code. Validation means executing through the intended entry point and comparing actual output against the user's stated requirements — not reasoning about whether the logic should work.

## When This Activates

Activate after completing any implementation task: new features, scripts, configuration changes, refactors, utilities, templates, or component creation. Scale validation depth proportionally to the change — a one-line addition gets a quick smoke test, a multi-file feature gets thorough validation. Make the depth judgment silently.

Do not activate for:

- Bug fixes where something is broken (defer to validate-fix)
- Documentation-only edits
- Tasks where the user explicitly says not to validate

## Step 1: Establish Acceptance Criteria

Before running anything, review the conversation to extract what the user asked for and what was promised during implementation. Distill these into concrete, verifiable criteria — specific behaviors, outputs, or states that must be true for the implementation to be considered successful. Each criterion should be answerable with a clear yes or no.

Derive criteria only from the user's request and any commitments made during implementation. Do not invent requirements the user did not ask for — the goal is to verify what was requested, not to audit comprehensively. If the user asked for a script that "prints totals by category," that is the criterion. Adding "handles empty input gracefully" when the user never mentioned it is scope creep that obscures whether the actual request was met.

If the criteria are ambiguous after reviewing context, ask the user what success looks like before proceeding. Ambiguous criteria produce ambiguous validation — better to spend a question upfront than to validate against assumptions.

The reason this step comes first: without explicit criteria established before looking at output, validation devolves into "does this look right to me" — which is the same reasoning that produced the implementation. Grading your own homework with the answer key you wrote is circular.

## Step 2: Execute Through the Intended Entry Point

Run the code the way the user would run it. The specific form depends on what was built:

- **Scripts**: Execute with representative arguments
- **Functions/modules**: Call through their public interface with realistic inputs
- **Configuration**: Validate through the consuming tool — run the linter, build the project, apply the config with `chezmoi apply`, source the shell file, restart the service
- **Templates**: Render them and inspect the output
- **API endpoints**: Send actual HTTP requests
- **UI components**: Render in the browser or test framework

If the implementation cannot be directly executed (a type definition, a partial component, an interface), validate through the nearest executable consumer — the test suite that imports it, the build that compiles it, the component that renders it.

Reading code and reasoning about whether it should work is how bugs get written in the first place. Running it and reading actual output is how they get caught. Import errors, missing dependencies, syntax issues, type mismatches, wrong return values — these surface at runtime, not during review.

## Step 3: Check for Expected Outcomes

For each acceptance criterion, compare actual output against what was expected. This means reading specific values in the output — return values, rendered content, state changes, log entries, HTTP response bodies — not just checking the exit code.

"No errors" is necessary but not sufficient. A function that silently returns `None` instead of the expected data produces no errors. A config that applies cleanly but sets the wrong value produces no errors. A test suite that runs zero tests produces no errors. The absence of failure is not the presence of correctness.

For each criterion, identify the specific piece of output that demonstrates it is met. If that evidence cannot be found, the criterion has not been validated — regardless of whether anything failed.

## Step 4: Look Beyond What Was Built

New code can break existing code through shared imports, changed interfaces, modified state, or resource conflicts. The implementation itself may be correct in isolation while breaking something adjacent.

Run existing tests in the affected area. Check that imports resolve, types remain compatible, and integration points still connect. The scope of adjacent checking should be proportional to the change:

- A one-line change in an isolated function needs a quick check that its callers still work
- A new file added to an existing module needs the module's test suite run
- A multi-file feature that touches shared code needs the full affected test suites plus a check of integration points

The goal is not exhaustive coverage — it is catching the collateral damage that is easy to miss when focused on the new thing. A renamed export, a changed return type, a conflicting route — these are the bugs that ship because validation only looked at the thing that was built.

## Scaling Validation Depth

| Change scope | Criteria     | Execution                      | Adjacent checks                             | Report          |
| ------------ | ------------ | ------------------------------ | ------------------------------------------- | --------------- |
| One-liner    | 1–2 criteria | Run once, check output         | Quick smoke test of callers                 | Brief inline    |
| Single file  | 2–4 criteria | Run with representative inputs | Run file's existing tests                   | Standard report |
| Multi-file   | 3–6 criteria | Full entry-point execution     | Run affected test suites, check integration | Full report     |

Match the effort to the risk. Over-validating a trivial change wastes time. Under-validating a complex change lets bugs through. When in doubt, err toward more validation — the cost of a missed bug exceeds the cost of an extra test run.

## Validation Report

End with a structured summary that makes the validation result scannable:

```
## Validation Report

**Implemented**: [one-sentence description of what was built]

**Acceptance criteria**:
- [criterion 1]: PASS — [actual output or evidence]
- [criterion 2]: PASS — [actual output or evidence]
- [criterion 3]: FAIL — [what was expected vs. what was observed]

**Adjacent checks**:
- [what was checked and result]

**Verdict**: VALIDATED | VALIDATED WITH CONCERNS | FAILED
```

Use **VALIDATED** when all acceptance criteria pass and adjacent checks are clean. Use **VALIDATED WITH CONCERNS** when criteria pass but adjacent checks reveal issues worth noting, or when evidence is indirect. Use **FAILED** when any acceptance criterion does not pass.

When the verdict is FAILED, describe what went wrong and fix the issue before reporting. Validation that finds a problem and stops is only half the job — find it, fix it, re-validate.

## Artifact Policy

Default to ephemeral — run checks, report results, leave no files behind. The validation report is part of the conversation, not a persistent artifact.

After successful validation, when the implementation has no existing test coverage and the acceptance criteria translate cleanly into assertions, offer to persist the checks as tests. Frame it as a question: "This validated successfully. Want me to add tests for [specific criteria] since there's no existing coverage here?" Do not create test files without asking.

## Anti-Patterns

Stop and re-examine if any of these patterns emerge:

- **"The implementation looks correct"** — without having run it. Correct-looking code with a subtle bug is the entire reason this validation exists.
- **"No errors" as proof** — checking that nothing crashed instead of checking that the right things happened. An empty output with exit code 0 passes this bar.
- **"It's straightforward, no need to validate"** — the frequency of bugs does not correlate with perceived complexity. Simple changes break things too, often because they seem too simple to check.
- **Validating against own expectations** — comparing output to what the code "should" produce rather than what the user asked for. These are different when the implementation has a bug.
- **Inventing acceptance criteria** — adding requirements the user never mentioned, then validating against those invented criteria. This obscures whether the actual request was met and makes validation feel like an audit.
- **Skipping execution for non-executable artifacts** — a config file, template, or type definition still has a consuming tool that can validate it. "I can't run a TOML file" is not a reason to skip validation — apply it through the tool that consumes it.
