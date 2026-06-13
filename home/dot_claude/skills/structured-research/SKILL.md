---
name: structured-research
description: >-
  INVOKE THIS SKILL when investigating any question that requires multiple tool calls
  to answer well. Covers three-phase loop (decompose into atomic sub-questions,
  fetch-critique investigate, synthesize), competing hypotheses with disconfirmation,
  and three-level confidence calibration (high/medium/low).
---

# Structured Research

A systematic methodology for investigation that prevents shallow, anchoring-prone research. Shallow research that locks onto the first plausible answer leads to confidently wrong recommendations. This skill enforces decomposition, competing hypotheses, confidence tracking, and persistent progress notes.

## Phase 1: Decompose

Before any tool call, break the research question into atomic sub-questions. Each sub-question should be answerable from a focused source.

1. Identify the core question and its dimensions (technical feasibility, community adoption, tradeoffs, compatibility, etc.)
2. List 3-7 sub-questions that collectively cover the space
3. Identify which sub-questions are prerequisites for others — fetch those first
4. Create a research tracking task (see [Task Structure](#task-structure))

Resist the urge to start fetching immediately. Ten seconds of decomposition prevents minutes of unfocused browsing.

## Phase 2: Investigate

Execute a fetch-critique loop for each sub-question. This is the core of the methodology — interleaving information gathering with critical reflection.

### Fetch

- Target the most authoritative source first (primary > secondary > tertiary; e.g. official docs > blogs > forum posts, or source code > tests > comments)
- Prefer primary sources over summaries — documentation, changelogs, and RFCs over tutorial recaps
- When sources conflict, fetch a third independent source rather than picking a side

### Critique (after every fetch)

Pause after each tool result and answer these questions before proceeding:

- **Assumptions**: What am I taking for granted that this source might not support?
- **Disconfirmation**: What evidence would weaken my current leading hypothesis?
- **Gaps**: What sub-questions remain unanswered? What haven't I checked?
- **Source quality**: Is this source authoritative, current, and relevant to the user's specific context?

Update the research task with findings and adjusted confidence after each fetch. See [the task-patterns reference](references/task-patterns.md) for the update format.

### Hypothesis Management

Maintain at least two competing hypotheses throughout the investigation. The point is not to be contrarian — it is to prevent premature convergence.

- After the first substantive finding, formulate at least two plausible explanations or recommendations
- Track evidence for and against each hypothesis
- Do not collapse to a single hypothesis until the evidence clearly forces it — "clearly" means multiple independent sources agree, or a primary source is definitive
- If all evidence supports one hypothesis early, actively seek disconfirming evidence before concluding

## Phase 3: Synthesize

Once sub-questions are sufficiently answered:

1. Evaluate each hypothesis against the full evidence set
2. State which hypothesis the evidence most supports and the key evidence that decided it
3. Flag remaining uncertainties with their confidence levels
4. Present findings organized by the user's actual decision points, not by the order fetched
5. Cite sources — link to the specific pages or documents consulted

Mark the research task as completed with a final summary.

## Task Structure

Use TaskCreate at the start of research to make the investigation transparent. Use TaskUpdate after each fetch to maintain a living record.

**Initial task** (Phase 1):

```
Subject: "Research: [core question]"
Description:
  Sub-questions:
  1. [sub-question]
  2. [sub-question]
  ...
  Hypotheses:
  - H1: [hypothesis] (confidence: low)
  - H2: [hypothesis] (confidence: low)
```

**Updates** (Phase 2, after each fetch):

Update the task description with findings appended. See [the task-patterns reference](references/task-patterns.md) for detailed patterns including hypothesis tree format and confidence progression examples.

## Confidence Calibration

Rate each finding and each hypothesis on a three-level scale:

| Level      | Meaning                                                                                | Typical evidence                                                                                                   |
| ---------- | -------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| **High**   | Multiple independent sources agree; evidence is direct and current                     | Primary source + independent confirmation, recent (e.g. official docs + community, or source code + passing tests) |
| **Medium** | Single authoritative source, or sources partially agree, or evidence is somewhat dated | One primary source, or two sources with minor conflicts                                                            |
| **Low**    | Indirect evidence, sources conflict, limited data, or significantly outdated           | Secondary sources only (forum posts, comments, dated material), no primary confirmation                            |

For each rating, note what evidence would shift it one level up or down. This prevents false confidence and identifies productive next fetches.

## Completion Criteria

Research is complete when:

- All sub-questions from Phase 1 have been addressed (or explicitly marked as unanswerable)
- The leading hypothesis has at least medium confidence
- At least one disconfirmation attempt was made against the leading hypothesis
- Remaining uncertainties are flagged with their confidence levels

Research is NOT complete when:

- Only one source has been consulted on a multi-faceted question
- No disconfirming evidence was sought
- Confidence ratings were never updated from their initial values

## Anti-Patterns

These failure modes are common and worth watching for:

- **Anchoring**: Treating the first result as ground truth and seeking only confirming evidence. Counter by formulating a competing hypothesis immediately after the first fetch.
- **Source stacking**: Fetching five sources that all say the same thing to feel confident, rather than seeking diverse perspectives. Counter by varying source types (docs, issues, benchmarks, community discussion).
- **Premature synthesis**: Drawing conclusions after one or two fetches when the question has multiple dimensions. Counter by checking sub-question coverage before synthesizing.
- **Recency bias**: Assuming the newest source is the most accurate. Counter by checking whether the newest information supersedes or merely adds to older authoritative sources.

Prefer depth over breadth when sources conflict.
