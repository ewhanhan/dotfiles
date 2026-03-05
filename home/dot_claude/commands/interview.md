---
description: Interview the user in depth about any document or topic using AskUserQuestion, then optionally write the enriched result to a file.
argument-hint: '[optional topic]'
allowed-tools: [Skill]
---

Invoke Skill(interview) to conduct an in-depth interview.

Topic or focus: "$ARGUMENTS"

If no topic is provided, use the current conversation context. If a file was provided via `@file`, it is already in context. If no relevant context exists, use AskUserQuestion to ask the user what they want to be interviewed about.
