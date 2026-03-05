---
name: interview
description: >
  Interview the user in depth about any document or topic using AskUserQuestion,
  then optionally write the enriched result to a file. Use this skill when the
  user wants to "interview me", "ask me questions about this", "flesh out this
  spec", "help me think through this", "deep dive into this document", "extract
  requirements", "explore this topic interactively", or any situation where
  structured Q&A would surface hidden assumptions, unexamined tradeoffs, or
  underspecified details. Also use when the user provides a document or spec
  and wants it enriched through questioning, even if they don't explicitly say
  "interview".
user-invocable: false
allowed-tools: AskUserQuestion, Read, Write, Glob, Grep, WebSearch, WebFetch
---

# Interview

Goal: Conduct an in-depth, non-obvious interview about a document or topic — technical implementation, UI & UX, concerns, tradeoffs, edge cases, and literally anything else relevant — then write the result to a file.

<tool_usage>
Present all interview questions by calling the AskUserQuestion tool. Never output questions as plain text or markdown tables. Each question must be a separate AskUserQuestion invocation (one question per call, sequential).
</tool_usage>

## Resolve Input

Determine the interview subject from available context:

1. If the conversation indicates a specific topic or focus area, use it.
2. If a file was provided via `@file`, it is already in context — use it.
3. If no relevant context exists, use AskUserQuestion to ask the user what they want to be interviewed about.

## Interview

Interview the user in depth about the subject. Ask about literally anything relevant: technical implementation, UI & UX, architecture, data modeling, security, performance, failure modes, deployment, user workflows, tradeoffs, concerns, constraints, terminology, edge cases, observability, migration — whatever the subject demands.

Do not follow a fixed checklist or category structure. Let each question emerge from the subject matter and the user's previous answers. Go wherever the most important gaps and ambiguities are. If the context includes a focus area, weight early questions toward those aspects but do not limit the interview to them.

**Rules:**

- One question at a time via AskUserQuestion.
- Do not re-ask questions whose answers are already explicitly stated in the input. Do revisit earlier topics when a later answer introduces new implications, contradictions, or tradeoffs worth exploring.
- Be very in-depth. Prioritize questions that surface hidden assumptions, unexamined tradeoffs, or underspecified details the user may not have considered.
- Build on previous answers — later questions should be informed by earlier responses.
- For each AskUserQuestion call:
  - `question`: Specific, in-depth. Prepend recommendation if you have one: "Recommended: <option> because <reason>."
  - `header`: Max 12 chars, derived from topic area (e.g., "Auth", "Data Model", "Errors").
  - `options`: 2–4 options with `label` and `description`. Recommended option first with "(Recommended)" in its label. Do NOT add an "Other" option — the tool provides one automatically.
  - `multiSelect`: `false` by default; `true` only when multiple selections genuinely apply.
- No hard cap on questions. Continue until the subject is thoroughly covered.
- Stop when the user signals completion ("done", "stop", "that's enough") or further questions would not materially improve the result.
- Maintain an internal running summary of all answers.

## Write

Use AskUserQuestion to ask if and where the user wants the result written to a file. The user may decline.

When writing, produce a freeform narrative organized by topic as discovered during the interview:

- Open with a concise summary of the subject and its purpose.
- Group related decisions into coherent sections with markdown headings.
- Use the user's own language and terminology.
- Accurately reflect what was decided and what remains open.
- Include discussed tradeoffs and the chosen direction.
- Add an "Open Questions" section only if items were explicitly deferred.
