---
name: subagent-orchestration
description: >
  Guidance for dispatching, managing context, and integrating results from
  parallel subagents. Use when dispatching 2+ subagents, managing a long
  multi-step session, or integrating subagent results.
---

# Subagent Orchestration

## Dispatch

Subagents exist to isolate context, not to simulate a team. Each subagent gets
its own context window that cannot see yours — this isolation is the entire
value. Dispatch subagents when you have genuinely independent problems that
benefit from parallel execution with separate context.

### The independence test

Could each agent complete its work without knowing what the other agents are
doing? If the answer is no — if agent B needs agent A's output, or agents would
edit the same files, or the findings only make sense combined — do not dispatch
them in parallel. Work sequentially or do it yourself.

### When to dispatch

- Two or more independent problems that each require substantial file reading
  or exploration
- Problems in unrelated parts of the codebase (different modules, different
  languages, different concerns)
- Tasks where each agent produces a self-contained artifact (a diff, a finding,
  a summary) that you integrate afterward

### When to work directly instead

- The task requires maintaining context across steps (refactoring that touches
  shared interfaces)
- A single grep, read, or bash call would answer the question
- Previous subagent results revealed that the problems are coupled (stop
  dispatching, consolidate)

### Constructing subagent prompts

Agents inherit nothing from your session. Every prompt must be self-contained:

1. State the single problem clearly in the first sentence
2. Include every file path, function name, and constraint the agent needs — do
   not reference "the file we were just looking at" or "the approach discussed
   above"
3. Specify the output format: what to return, what structure, what to include
   and exclude
4. Set boundaries: which files to examine, which to ignore, what is out of scope
5. State completion criteria: how the agent knows it is done
6. Request compressed output: the agent may explore tens of thousands of tokens
   but should return a condensed summary of 1,000-2,000 tokens with specific
   findings, not a transcript of its exploration

A prompt that says "look into the authentication issue" fails on all six
points. A prompt that says "In /src/auth/token.ts, the refreshToken function
(line 42-78) silently swallows errors from the /api/refresh endpoint. Determine
whether the catch block on line 67 should propagate the error or retry. Return:
the root cause, the recommended fix with a code snippet, and any callers of
refreshToken that would need updating. Do not modify files. Keep your response
under 1,500 tokens." passes all six.

### Parallelism limits

Cap at 3-5 subagents per dispatch. Beyond 5, the integration cost (reading all
outputs, checking for conflicts, verifying consistency) exceeds the parallelism
benefit. If a task seems to need more, decompose into sequential batches:
dispatch 3-5, integrate their results, then dispatch the next batch informed by
what you learned.

Each subagent uses its own context window — cost scales linearly with agent
count. Dispatch when parallelism saves wall-clock time or when context isolation
prevents pollution, not as a default work style.

## Context Hygiene

Your context window is a finite attention budget, not a storage bin. Every token
competes for influence over your next decision. Tool outputs (file contents,
command results, subagent responses) typically dominate context volume. Managing
this budget well means better decisions throughout a long session.

### Route state through the filesystem

When you produce findings, plans, intermediate results, or status tracking that
will be needed later in the session, write them to files. When you need that
information again, read the file — do not rely on it persisting in your context.
This keeps your working context focused on the current problem rather than
accumulating resolved work.

Why files: they survive compaction, they are available to subagents without
copying into prompts, and reading a file is cheaper than re-deriving the
information. Use TaskCreate/TaskUpdate for lightweight progress tracking; use
actual files (plans, findings, summaries) for substantial intermediate artifacts.

### Recognize compaction pressure

As your context grows during a long session, monitor for signs you are
approaching capacity: increasingly long tool outputs accumulating, multiple
rounds of exploration stacking up, or the harness compacting your context.
Before compaction occurs:

1. Write current progress, open questions, and next steps to a file
2. Commit any in-flight code changes so they are recoverable from git
3. Summarize your working state — what has been done, what remains, what
   decisions were made and why

After compaction, re-orient by reading the progress file rather than relying on
whatever context survived. Treat compaction as a fresh start with a good
briefing document, not as a degraded continuation.

The exact degradation threshold for 1M-class models is not pinned by public
benchmarks — monitor for symptoms (missed instructions, repeated questions,
contradictory outputs) rather than relying on a fixed percentage.

### Guard against context poisoning

Once incorrect information enters your context — a wrong assumption in a
subagent response, an outdated file you read early in the session, a
hallucinated detail you did not catch — it influences all downstream decisions.

The most reliable recovery is to write your verified current state to a progress
file and let the next compaction cycle provide clean context. Stating corrections
inline is a weak mitigation — research shows the original error retains
attention weight even after correction. If the poisoning is in a critical
reasoning chain, prefer filesystem-based recovery (write verified state to a
file, re-read it after compaction) over inline correction.

For less critical cases:

- When a subagent returns findings, verify claims that other work depends on
  before building on them (cross-reference against actual files, not summaries)
- When tool output is large, extract the relevant portions into your reasoning
  rather than relying on the full output remaining accessible in context

### Be selective during execution

This applies during implementation and investigation, not during the initial
exploration phase described in explore_before_editing — study the area first,
be surgical afterward. Once you understand the relevant patterns and are
executing: before reading a file or running a command, have a specific question
you expect it to answer. Reading files "just in case" adds tokens that compete
with relevant information for attention.

## Integration

Subagent outputs are summaries of work done in a context you cannot see. The
agent may have read code correctly and summarized well, or it may have
hallucinated a detail, missed a relevant file, or solved a different problem
than the one you posed. Treat subagent outputs as unverified hypotheses until
you confirm them against the actual codebase.

### Verification protocol

For subagent outputs specifically (your own direct claims are still governed by
evidence_first, which requires reading every referenced file):

1. **Identify load-bearing claims first.** A claim is load-bearing if
   downstream work — your next edit, decision, or report — depends on it.
   Triage focuses effort where wrong answers compound; non-load-bearing
   claims get neither verification nor downstream weight.
2. **Fully verify every load-bearing claim at its source.** Read the cited
   lines. Run the test the agent said passes. Diff the file the agent said it
   modified. Spot-checking — sampling and trusting the rest — leaves
   unsampled load-bearing claims to silently break downstream work. A claim
   worth building on is worth reading the evidence for.
3. **Sanity-check internal consistency across the rest.** Do paths resolve?
   Do cited line numbers exist? Do findings support their conclusions, or did
   the agent leap a step? Inconsistencies signal other claims may also be
   wrong — promote adjacent claims into load-bearing for full verification.
4. **Reconcile across agents.** Did two propose changes to the same file? Do
   their findings contradict? Did one's assumptions invalidate another's
   approach? Cross-agent conflicts are what you are positioned to catch — the
   agents could not see each other.
5. **Read the artifacts, not the summary.** When agents wrote files (plans,
   patches, findings), the file is the source of truth; the summary is a
   convenience. "Applied the fix" does not tell you whether the fix matches
   what you wanted — the diff does.

### Handling conflicts

When subagent outputs conflict, do not pick a winner based on which summary
sounds more confident. Go to the underlying evidence: read the files both agents
examined, trace the logic each followed, and determine which conclusion the code
actually supports. If the conflict cannot be resolved from existing evidence, do
additional investigation yourself rather than dispatching another agent — the
problem has revealed that the tasks were not truly independent.

### Synthesis

Your job after integration is to synthesize subagent findings into a coherent
result, not to paste their outputs together. Subagents answered narrow
questions; you hold the broader context of what the user actually needs.
Translate per-agent findings into a unified answer that addresses the original
task. Where agents produced code changes, verify they compose correctly —
individually correct changes can conflict when applied together.

### Integration check

When subagent work involved code changes, run the test suite (or at minimum the
affected tests) after applying all changes together. Individual agents verified
their own work in isolation; integration bugs only surface when changes are
combined.

### Self-review before reporting

Synthesis is multi-source inference; combining verified inputs still compounds
uncertainty no single agent could catch. Before reporting:

1. **Steel-man the opposite conclusion.** If the synthesis had landed on the
   inverse answer, what evidence would support it? If that evidence sits in
   the agents' outputs or cited files, the conclusion is shakier than it
   looks — investigate before leaning on the agents' framing.
2. **Re-tag synthesized claims as `[inferred]`, not `[verified]`** (per
   evidence_tags). Verified inputs still combine into inference; do not let
   the confidence of individual inputs leak into the synthesized conclusion.
3. **Confirm the integration check passed, not just ran.** Read the exit code,
   failure count, and failure names. A post-combination failure is a synthesis
   defect — each agent passed in isolation, so the bug lives in how the pieces
   compose.
4. **Surface unresolved conflicts.** If you resolved an inter-agent
   disagreement from the code, say which side the code supported. If it was a
   judgment call under remaining uncertainty, flag where the synthesis is
   load-bearing on a call rather than on evidence.
