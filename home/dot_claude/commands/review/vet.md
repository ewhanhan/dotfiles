---
description: Review Claude's analysis for gaps, risks, and issues with verified confidence scoring
argument-hint: '[review-aspects]'
allowed-tools: [Skill]
---

Invoke Skill(vet) to review your previous response.

Review aspects: "$ARGUMENTS"

If no review aspects are specified, check the conversation for specific concerns mentioned (e.g., "check for risks", "any gaps?"). If specific concerns are found, honor that narrower scope. If the previous response or review target is ambiguous, use AskUserQuestion to clarify what should be reviewed. Otherwise, run all applicable reviews based on the content type of the previous response.
