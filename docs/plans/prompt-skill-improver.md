# Plan: Add Source-Dependent Prompt Techniques to /prompt-improver

## Context

Through a conversation creating prompts that reference external source material (skill files), we discovered that /prompt-improver lacks techniques for prompts derived from or referencing source documents. Three gaps emerged:

1. **No source auditing** — prompts that claim "the grader does X" or "use field name Y" were never verified against the actual source. We found misattributed capabilities, paraphrased inaccuracies, and override contradictions.
2. **No Read + inline priorities pattern** — extracting rules from source material into a prompt resulted in partial, lossy coverage. Loading the full source + inlining key priorities was far more effective.
3. **No coverage classification** — no framework for deciding what to include vs omit when a prompt references source material.

These techniques apply to ANY source-dependent prompt — API documentation, specifications, codebase behavior, configuration references — not just skills.

---

## Changes

### File 1: `~/.claude/skills/prompt-improver/SKILL.md`

**Change 1a — Step 2 (line 66, after the "Key principle" paragraph):** Add workflow-level source auditing as a sub-step.

```markdown
**Source-dependent prompts**: When improving a prompt that references specific source material (documentation, skill files, specs), read the source files before applying the checklist. After drafting the improved prompt, audit each factual claim against the source — verify exact values, capability attributions, and technical details before presenting results. See the Source-Dependent Prompts checklist section for the full technique set.
```

This integrates source auditing into the workflow (Steps 2-3), not just the checklist. It makes auditing a mandatory process step for source-dependent prompts rather than an optional technique Claude may skip.

**Change 1b — New checklist section (insert between line 183 and 185, after Anti-Hallucination, before the `---`):**

```markdown
### Source-Dependent Prompts

Prompts derived from or referencing external source material — API documentation, specifications, skill files, codebase behavior. Applies whenever the prompt must accurately reference specific source documents.

**Read full source, inline priorities**: Extracting rules from source material into a prompt typically results in partial, lossy coverage. The better pattern: load the full source at runtime (via Read, file inclusion, or skill trigger), then inline only 3-7 key priorities as attention guides. The inlined items are not a replacement — they direct attention to what matters most in a long source file.

**Source auditing**: After drafting, audit each factual claim in the improved prompt against the source. Verify capability attributions — which component (main file vs helper vs script vs reference doc) provides each capability. Check technical details where exact values matter — JSON field names, CLI flags, script paths, schema nesting. A paraphrase that changes these breaks functionality.

**Coverage classification**: When the source material is loaded into Claude's context at runtime (via skill trigger, Read, or file inclusion), classify each prompt element against it:

- **Delegation** — the loaded source handles this; the prompt should not duplicate
- **Supplement** — the prompt adds guidance the source lacks
- **Reinforce** — the prompt strengthens areas the source covers but Claude commonly skips
- **Optional** — available on demand, not forced by default

When the source is referenced but not loaded into context, Delegation doesn't apply — the prompt must include the relevant guidance directly.

**Failure mode detection**: When the source material is available as files, scan for ALL CAPS instructions, text repeated 2+ times, and phrases like "This is important", "only opportunity", "do NOT skip". These mark behaviors Claude commonly deviates from despite instructions being present. Each detected failure mode becomes a Reinforce item in the prompt.
```

### File 2: `~/.claude/skills/prompt-improver/references/prompt-snippets.md`

**Add two snippets** after the Code Exploration section (after line 188).

**Snippet 1 — Source Audit (for insertion into end-user prompts that need self-auditing):**

````markdown
## Source Audit

Use when the improved prompt instructs Claude to work with source material and accuracy of generated claims matters. This block goes into the end-user's prompt so their Claude audits its own output. Note: prompt-improver also performs its own source audit during Step 2 (see the Source-Dependent Prompts workflow note) — this snippet is for the output prompt, not for prompt-improver's own process.

```text
<source_audit>
After drafting, audit each factual claim against the source material:
1. Verify exact values — field names, paths, command syntax, capability names
2. Check capability attributions — is this from the source or inference?
3. Flag any claim not traceable to a specific source passage
Remove unverifiable claims rather than leaving them as stated fact.
</source_audit>
```
````

````

**Snippet 2 — Read and Supplement (for prompts that load source material at runtime):**

```markdown
## Read and Supplement

Use when the improved prompt should load source material at runtime rather than extracting rules inline.

```text
<read_and_supplement>
Read the full source file rather than working from extracted rules or memory.
After reading, focus on these key priorities that the source may not emphasize
sufficiently:
- [Priority 1: specific area Claude commonly underperforms]
- [Priority 2: ...]
- [Priority 3: ...]
These priorities supplement the source — they do not replace it. Defer to the
source file's instructions when in doubt.
</read_and_supplement>
````

```

---

## Issues Fixed in This Revision

| # | Issue | Fix |
|---|---|---|
| 1 | Source auditing was checklist-only, not a workflow step | Added Change 1a: workflow-level note in Step 2 making source auditing a mandatory process step |
| 2 | `<source_audit>` snippet conflated two audiences | Added clarifying note: "This block goes into the end-user's prompt... prompt-improver also performs its own source audit during Step 2" |
| 3 | Coverage classification assumed loaded source | Added qualifier: "When the source material is loaded into Claude's context at runtime... When the source is referenced but not loaded, Delegation doesn't apply" |
| 4 | "~40% coverage" was anecdotal | Replaced with "partial, lossy coverage" |
| 5 | Failure mode detection assumed readable source | Added qualifier: "When the source material is available as files, scan for..." |

---

## Files to modify

1. `~/.claude/skills/prompt-improver/SKILL.md` — insert Step 2 workflow note (after line 66) + Source-Dependent Prompts checklist section (lines 183-185)
2. `~/.claude/skills/prompt-improver/references/prompt-snippets.md` — append two snippets with audience clarification (after line 188)

## Verification

1. **Workflow test**: Give prompt-improver a prompt referencing a local file — it should read the source file BEFORE applying the checklist, and audit claims BEFORE presenting results
2. **Checklist test**: The improved prompt should apply coverage classification, Read + inline priorities, and failure mode detection where relevant
3. **Audience test**: The `<source_audit>` snippet should only be inserted when the end-user's prompt needs self-auditing, not confused with prompt-improver's own audit process
4. **Non-loaded source test**: Give prompt-improver a prompt referencing external docs (not local files) — coverage classification should skip Delegation and note that the source isn't loaded
5. **Standard test**: A regular task prompt should NOT trigger source-dependent techniques
```
