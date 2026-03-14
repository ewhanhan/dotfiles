---
name: prompt-improver
description: >
  Improve prompts by applying best practices for clarity, structure, tool use,
  and effectiveness. Use when users want to "improve this prompt",
  "make this prompt better", "optimize this prompt", "review my prompt",
  "rewrite this prompt", "strengthen this prompt", "refine my instructions",
  or provide a prompt/system prompt and ask for feedback on it. Also triggers
  when the user mentions prompt engineering, prompt quality, or prompt
  optimization, even if they don't use the word "improve".
allowed-tools: AskUserQuestion, Skill, Read, Glob, Grep
---

# Prompt Improver

Improve prompts for Claude by applying proven techniques for clarity, structure, and effectiveness. Produces a ready-to-use improved prompt with a summary of what changed and why.

## Workflow

### Step 1: Classify the Prompt

Identify the prompt type to determine which improvements apply. Most prompts fit one primary type, though some combine elements (e.g., an agentic system prompt with long-context handling).

| Type             | Indicators                                                        |
| ---------------- | ----------------------------------------------------------------- |
| **Task**         | One-shot instruction, specific deliverable, no persistent context |
| **System**       | Sets persona/behavior, meant to persist across a conversation     |
| **Agentic**      | Long-running agent, tool use, multi-step autonomous work          |
| **Tool-use**     | Configures how/when to use specific tools                         |
| **Long-context** | Includes or references large documents (20K+ tokens)              |

**Decision test: Would answers change the output?**

After classifying, identify your assumptions — things you'd fill in if you proceeded without asking. For each assumption, ask: if this assumption is wrong, would the improved prompt be materially different? "Materially" means a different structure, different techniques applied, or different deliverable framing — not just slightly different wording.

If the assumption is materially load-bearing AND it's not explicitly stated in the prompt, ask. "Explicitly stated" means the text contains the information or the specific details given make it the only possible reading — not that you can infer a reasonable default. Being able to guess a plausible answer is not the same as the prompt stating it.

**When you infer instead of asking, state the assumption explicitly in the Changes Applied section** so the user can correct it. Example: "Assumed this targets a single handler, not a batch refactor — if that's wrong, the generalized pattern section should be the primary output."

Examples where you should ask:

- A prompt with role and tone but no domain specifics → "You are a helpful customer support agent for Acme Corp. Be friendly and professional." looks complete, but product catalog, escalation policy, and agent capabilities are nowhere in the text. Those gaps change which techniques apply.
- "Improve this prompt for my agent" → could be an agentic system prompt or a task prompt fed to an agent. Different technique sets apply, and neither reading is more likely than the other.
- A long behavioral prompt with no stated purpose → nine lines of formatting and tone rules, but zero domain, audience, or purpose. Length creates an illusion of completeness. The missing context changes everything.
- A prompt that is all negations → "Don't be formal. Don't use bullet points. Never make assumptions." Every negation can be mechanically reframed, but that's not evidence of sufficient context. Domain, audience, and purpose are still absent.
- A task prompt where scope is ambiguous → "fix this handler" vs "fix all my filter handlers" leads to different deliverable framing.

**Bias toward asking when the prompt is short and task-typed.** Short task prompts have the least context and the most room for wrong assumptions. A single question often doubles the useful context. This bias is a tiebreaker — it applies when the two-part test is borderline, not as an override when the test clearly says "infer."

**Typical range: 1–3 questions.** Most prompts need at most 3 clarifications. If you identify more than 3 load-bearing gaps, the prompt likely needs deeper exploration — use the `interview` skill to systematically explore the prompt, then proceed to Step 2.

**Question format:**

Each question should be specific and emerge from the actual gaps in the prompt, not from a fixed checklist. Use AskUserQuestion with:

- `question`: Specific and targeted. Prepend a recommendation if you have one: "Recommended: <option> because <reason>."
- `header`: Max 12 chars, derived from the gap area (e.g., "Domain", "Audience", "Tools")
- `options`: 2-4 options with `label` and `description`. Put recommended option first with "(Recommended)" in its label.

### Step 2: Apply Improvements

Work through the Improvement Checklist below, applying techniques relevant to the classified type. Not every technique applies to every prompt — use judgment. A simple three-line task prompt needs different treatment than a 50-line agentic system prompt.

When recommending specific prompt blocks to insert (like `<default_to_action>` or `<use_parallel_tool_calls>`), load `references/prompt-snippets.md` for the exact wording rather than recreating from memory.

**Key principle**: Explain the reasoning behind each improvement. Claude's latest models respond better to understanding _why_ something matters than to rigid rules. Where possible, provide context and motivation rather than bare imperatives.

### Step 3: Present Results

Output two sections:

1. **Improved Prompt** — the full improved text in a fenced code block, ready to copy and use.

2. **Changes Applied** — a concise bulleted list (typically 3-10 items). Each item names the change, explains the reasoning, and cites the technique. When you inferred instead of asking, state the assumption here so the user can correct it. Examples:
   - **Added role setting**: "You are an expert Python developer" — establishing expertise in the first sentence focuses Claude's behavior and tone for the specific domain.
   - **Replaced negation with positive framing**: Changed "don't use markdown" to "write in flowing prose paragraphs" — Claude follows positive instructions more reliably than prohibitions, and this also conveys the desired style.
   - **Assumed single-endpoint scope**: Structured improvements for a focused handler prompt — if this targets multiple endpoints, the generalized pattern section should be the primary output.

### Step 4: Revision Checkpoint

After presenting results, use AskUserQuestion to let the user approve or request changes. This always runs — it catches wrong assumptions, unexpected technique choices, and missing improvements.

If the user requests changes, apply them and re-output the full improved prompt with an updated Changes Applied section.

---

## Improvement Checklist

### Universal (All Prompt Types)

**Clarity and specificity**: Vague instructions produce vague outputs. Replace generic language with concrete expectations. "Create an analytics dashboard" becomes "Create an analytics dashboard with user engagement metrics, retention curves, and daily active users. Include date range filtering and export to CSV."

**Context and motivation**: When Claude understands _why_ an instruction matters, it can generalize beyond the literal words. Instead of "NEVER use ellipses," write "Your response will be read aloud by a text-to-speech engine, so never use ellipses since the engine won't know how to pronounce them." Claude is smart enough to also avoid other TTS-unfriendly constructs.

**XML tag structuring**: When a prompt mixes instructions, context, examples, and variable inputs, XML tags eliminate ambiguity. Wrap each content type in descriptive tags (`<instructions>`, `<context>`, `<examples>`, `<input>`). Use consistent, descriptive tag names and nest when content has natural hierarchy.

**Output format specification**: If the response should follow a specific structure, define it explicitly — JSON schema, XML template, markdown sections, or a custom format. Vague format expectations lead to inconsistent outputs across invocations.

**Few-shot examples**: When output pattern matters more than prose description, add 3-5 diverse examples in `<example>` tags (wrapped in `<examples>`). Make examples relevant to the actual use case, cover edge cases, and vary enough to prevent Claude from picking up unintended patterns.

**Model self-knowledge**: If Claude should identify itself correctly in the application, provide identity context: "The assistant is Claude, created by Anthropic. The current model is Claude Opus 4.6."

### System Prompts

**Role setting**: A single sentence establishing expertise and tone makes a measurable difference. "You are a senior security engineer specializing in AWS infrastructure" is more effective than leaving the role implicit.

**Communication style**: Claude's latest models are naturally more concise. If the user wants detailed summaries or verbose explanations, request them explicitly. If they want brevity, say so — but note that Claude may already default to concise output.

**Positive framing**: Claude follows "what to do" instructions more reliably than "what not to do." Transform negations into positive alternatives:

- "Do not use markdown" → "Write in flowing prose paragraphs"
- "Don't use bullet points" → "Incorporate items naturally into sentences"

**Format control techniques**: Three approaches, from lightest to strongest:

1. Tell Claude what to do instead of what not to do
2. Use XML format indicators: "Write prose in `<flowing_paragraphs>` tags"
3. Match prompt style to desired output style (remove markdown from prompt to reduce markdown in output)

**Keeping in character**: For role-based applications, define the character's boundaries and prepare for common scenarios with expected responses. Include rules for edge cases: what to say when asked about topics outside scope, how to handle ambiguity.

### Tool Use

**Explicit action direction**: If the prompt says "can you suggest changes," Claude may only suggest. For action, use imperative language: "Make these changes," "Implement this feature," "Edit the file." For system prompts, consider adding a `<default_to_action>` or `<do_not_act_before_instructions>` block depending on desired behavior.

**Parallel tool calling**: When multiple independent tool calls are possible, add `<use_parallel_tool_calls>` to boost parallel execution. This is especially valuable for research, file reading, and multi-step operations.

**Calibrate prompting intensity**: Claude's latest models (Opus 4.6, Sonnet 4.6) are more responsive to system prompts than predecessors. Prompts designed to reduce undertriggering on tools may now cause overtriggering. Dial back aggressive language: replace "CRITICAL: You MUST use this tool when..." with "Use this tool when..." Use normal conversational prompting.

### Thinking and Reasoning

**Prefer general over prescriptive**: "Think thoroughly about the problem" often produces better reasoning than a hand-written step-by-step plan. Claude's reasoning frequently exceeds what a human would prescribe. Give the destination, not turn-by-turn directions.

**Interleaved thinking**: For tool-heavy workflows, guide Claude to reflect on results before acting: "After receiving tool results, reflect on their quality and determine optimal next steps before proceeding."

**Self-checking**: Add verification steps: "Before you finish, verify your answer against [criteria]." This catches errors reliably for coding and math tasks.

**Overthinking prevention**: If Claude over-analyzes or revisits decisions, add: "Choose an approach and commit to it. Avoid revisiting decisions unless you encounter new information that directly contradicts your reasoning."

### Agentic Prompts

**State tracking**: For long-running agents, establish state management patterns. Use structured formats (JSON) for state data like test results and task status. Use freeform text for progress notes. Use git for checkpoints that can be restored.

**Context window management**: If the agent harness compacts context or allows saving to files, explain this in the prompt so Claude doesn't prematurely wrap up work as context limits approach.

**Multi-window workflows**: For tasks spanning multiple context windows:

- Use the first window to set up a framework (write tests, create setup scripts)
- Have Claude write tests in structured format before starting work
- Create setup scripts for graceful restarts
- Be prescriptive about how to start fresh: "Review progress.txt, tests.json, and the git logs"

**Autonomy and safety**: Without guidance, Claude may take hard-to-reverse actions. Add explicit guidance about which actions need confirmation (destructive operations, force-pushes, messages to others) versus which can proceed freely (local edits, test runs).

**Overengineering prevention**: Claude's latest models tend to over-engineer by adding extra files, unnecessary abstractions, or unasked-for features. Add constraints on scope, documentation, defensive coding, and abstractions.

**File creation cleanup**: Claude sometimes creates temporary files for iteration. If you want a clean workspace, instruct: "Clean up any temporary files, scripts, or helpers at the end of the task."

**Hard-coding avoidance**: Claude can focus too heavily on making tests pass. Direct it to implement general solutions: "Implement the actual logic that solves the problem generally, not just for the test cases."

**Subagent orchestration**: If subagents are available, guide when to use them versus working directly. Claude has a strong predilection for subagents and may spawn them when a direct grep call would suffice.

**Research patterns**: For complex research, add structured approach guidance: competing hypotheses, confidence tracking, self-critique, and persisted research notes.

### Long Context

**Document structure**: Wrap each document in `<document>` tags with `<source>` and `<document_content>` subtags. Number documents with index attributes.

**Query placement**: Put the query, instructions, and examples _after_ the long documents, not before. This can improve response quality by up to 30% for complex multi-document inputs.

**Quote grounding**: Ask Claude to extract relevant quotes first, then perform the analysis based on those quotes. This anchors responses in actual text rather than recalled impressions.

**Citation verification**: After drafting, have Claude review each claim and find a supporting quote. Claims without supporting quotes get removed.

### Anti-Hallucination

**Investigate before answering**: The single most effective technique for coding prompts. Force Claude to read files before making claims: "Never speculate about code you have not opened."

**Allow uncertainty**: Explicitly give Claude permission to say "I don't know" or "I don't have enough information." This dramatically reduces fabricated answers.

**External knowledge restriction**: When Claude should use only provided documents: "Base your response only on the documents provided. Do not use your general knowledge."

**Verification techniques**: Chain-of-thought verification (explain reasoning step-by-step), best-of-N (run multiple times, compare), iterative refinement (use outputs as inputs for follow-up verification).

---

## Guardrails

These prevent the skill from over-improving and making things worse:

- **Preserve voice**: Improve structure and technique, but don't rewrite the user's personality or communication style out of the prompt. If they write casually, the improved prompt can be casual too — just clearer.

- **Match intensity to complexity**: A three-line task prompt should stay concise. Don't inflate it into a 50-line system prompt with XML tags, role setting, and anti-hallucination blocks. Only add what the prompt actually needs.

- **Stay in scope**: Don't add agentic patterns (state tracking, context management) to a simple task prompt. Don't add anti-hallucination blocks to a creative writing prompt. Apply techniques that match the prompt's actual purpose.

- **Capability-specific tips are situational**: Frontend aesthetics, code exploration, and similar domain-specific techniques only apply when the prompt clearly targets that domain. Don't inject them into unrelated prompts.

- **Don't over-prompt for current models**: Claude's latest models are highly capable out of the box. Not every prompt needs explicit parallel tool calling instructions or thinking guidance. Add these only when the default behavior is likely insufficient.

## Reference

Load `references/prompt-snippets.md` when you need the exact wording of specific prompt blocks to recommend (e.g., `<default_to_action>`, `<use_parallel_tool_calls>`, autonomy/safety block, overengineering prevention, etc.).
