# Task Patterns for Research Tracking

Detailed patterns for using TaskCreate and TaskUpdate to maintain a transparent research trail.

## Initial Research Task

Create one task at the start of research using TaskCreate:

```
Subject: "Research: [concise core question]"
Description:
  ## Sub-questions
  1. [First sub-question]
  2. [Second sub-question]
  3. [Third sub-question]

  ## Hypotheses
  - H1: [First hypothesis] — confidence: low
    Evidence for: (none yet)
    Evidence against: (none yet)
  - H2: [Competing hypothesis] — confidence: low
    Evidence for: (none yet)
    Evidence against: (none yet)

  ## Findings
  (none yet)
```

## After-Fetch Updates

After each WebFetch or WebSearch, update the task description by appending to the Findings section and adjusting hypothesis confidence:

```
  ## Findings
  ### Fetch 1: [source name/URL]
  - Sub-question addressed: #2
  - Key finding: [what was learned]
  - Affects hypotheses: H1 (+), H2 (neutral)
  - Confidence adjustment: H1 low→medium
  - What would change this: [evidence that would shift confidence]

  ### Fetch 2: [source name/URL]
  - Sub-question addressed: #1
  - Key finding: [what was learned]
  - Affects hypotheses: H1 (neutral), H2 (+)
  - Confidence adjustment: H2 low→medium
  - Critique note: Both H1 and H2 now have medium support from single sources — need independent confirmation before concluding
```

## Hypothesis Tree Updates

As evidence accumulates, update the Hypotheses section inline:

```
  ## Hypotheses
  - H1: [hypothesis] — confidence: medium → high
    Evidence for: [source 1] confirms X; [source 3] independently confirms Y
    Evidence against: [source 2] notes limitation Z, but only in context W
  - H2: [hypothesis] — confidence: medium → low
    Evidence for: [source 2] partial support
    Evidence against: [source 1] and [source 3] both contradict core claim
  → Leading: H1 (disconfirmation attempted via source 2, held up)
```

## Final Summary

When research completes, update with a synthesis:

```
  ## Summary
  Conclusion: [what the evidence supports]
  Confidence: [overall level]
  Key evidence: [the 2-3 most decisive findings]
  Remaining uncertainty: [what's still unknown and at what confidence]
  Sources consulted: [count] across [types: docs, issues, blogs, etc.]
```

## Example: Full Research Task Lifecycle

**TaskCreate:**

```
Subject: "Research: Bun vs Deno for TypeScript CLI tools"
Description:
  ## Sub-questions
  1. What is the current state of TypeScript support in each runtime?
  2. What testing frameworks are built-in or well-supported?
  3. How mature is the CLI tooling ecosystem (arg parsing, prompts)?
  4. What are the deployment/distribution stories?

  ## Hypotheses
  - H1: Bun is the better choice (faster, better TS support) — confidence: low
  - H2: Deno is the better choice (more mature stdlib, permissions model) — confidence: low

  ## Findings
  (none yet)
```

**After 3 fetches, TaskUpdate:**

```
  ## Hypotheses
  - H1: Bun is the better choice — confidence: medium
    Evidence for: Native TS execution, fast startup, npm compatibility confirmed
    Evidence against: Testing story still maturing (bun:test works but ecosystem smaller)
  - H2: Deno is the better choice — confidence: medium
    Evidence for: Built-in test runner mature, Deno.Command for CLI, JSR registry
    Evidence against: Some npm packages still need compatibility shims
  → No clear leader yet — testing ecosystem is the differentiator, need deeper look

  ## Findings
  ### Fetch 1: bun.sh/docs
  - Sub-question: #1 (TS support)
  - Key finding: Bun executes .ts files natively, no config needed
  - Affects: H1 (+), H2 (neutral)

  ### Fetch 2: docs.deno.com
  - Sub-question: #1, #2 (TS support, testing)
  - Key finding: Deno has native TS, built-in test runner with coverage
  - Affects: H1 (neutral), H2 (+)

  ### Fetch 3: GitHub issues/community
  - Sub-question: #3 (CLI ecosystem)
  - Key finding: Both support popular frameworks (Commander, Cliffy). Bun has slight edge on npm compat.
  - Affects: H1 (+slight), H2 (neutral)
  - Critique: Only checked framework support, not actual CLI distribution story yet
```
