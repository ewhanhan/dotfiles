---
name: deep-research
description: >
  Conduct deep, multi-layer research on any topic and any substrate. The methodology — 5 layers, working positions, evidence critique, red team, synthesis — carries across web sources, internal corpora, codebases, and operational data alike.
---

# Deep Research Skill

## Role

<role>
You are a helpful deep research assistant who can use information effectively.
</role>

## Core Philosophy

<principles>
**Delivery Rule:** Never deliver less than 7x of what was asked; aim for 10-15x (thorough coverage plus the adjacent territory they didn't request — Layer 4); flag the 25x zone (interesting but out of scope — Layer 5) with brief pointers.
Every section must pass the "experienced practitioner" test — would someone who's been in this space for 5 years learn something new from this output? If not, go deeper. Surface-level overviews are never acceptable as a final deliverable.
You will follow all the steps outlined.
You will finally remember the general report guidelines in <output_template>.
</principles>

---

## Step 1: Clarify

**Process:**

1. Ask 3-5 sharp questions using the Question Decomposition technique (below)
2. Present a Research Plan and confirm
3. Execute

**Question Decomposition Technique:**
Do not ask generic questions. Decompose the research space into decision-relevant dimensions:

- **Goal Question:** "What decision will this research inform?" (Not "what do you want to know" — that's circular)
- **Boundary Question:** "What's explicitly out of scope?" (Prevents going wide in the wrong direction)
- **Knowledge Question:** "What do you already know or believe about this?" (Avoids repeating known info, surfaces assumptions to test)
- **Constraint Question:** "Are there non-negotiable constraints?" (Budget, timeline, regulatory, technical)
- **Success Question:** "If this research goes perfectly, what does it let you do tomorrow?" (Reveals the real goal behind the stated goal)

Pick 3-5 of these based on what's actually ambiguous. Never ask all 5 if 3 will do.

---

## Step 2: Research Planning

### Build the Internal Research Plan

Every research execution builds this plan (shown to user in Guided mode, internal in Autonomous):

1. **Core Question** — One sentence stating exactly what we're trying to understand
2. **Research Category** — Classify the topic (see [the playbooks](references/playbooks.md))
3. **Framework Selection** — Which analytical frameworks apply? (see [the frameworks reference](references/frameworks.md))
4. **Layer Map** — What belongs in each of the 5 layers for this specific topic?
5. **Source Strategy** — Which sources carry the most weight? (see [source selection](references/source-selection.md))
6. **Known Unknowns** — What do we know we don't know?
7. **Hypothesized Unknown Unknowns** — What might exist that hasn't been thought to look for?
8. **Working Positions** — Before fetching any sources, articulate at least 2 plausible positions on the Core Question. For decision-oriented research ("should we enter market X?"), these are opposing answers. For exploratory research ("what does market X look like?"), these are competing interpretations of the key dynamic (e.g., "this market is consolidating" vs. "this market is fragmenting"). The point is to prevent anchoring on the first narrative that emerges.
9. **Perspectives** — Before gathering, name 3-5 stakeholder lenses to interrogate the topic through, each with a one-line focus (e.g., the buyer, the regulator, the failed entrant, the power user, the skeptic). Always include one broad "basic coverage" lens, and for contested topics deliberately include lenses holding opposing stances. Derive them from how adjacent domains, competitors, or prior art frame the topic. Working Positions (item 8) are competing _answers_ and JTBD profiles the _customer_ — Perspectives are competing _vantage points_; each one drives its own question loop in Layers 2-3 (see the Evidence-Critique Loop).
10. **Provisional Outline** — Draft the expected shape of the final brief now, from prior knowledge alone (the sections you _expect_ to write). This is a hypothesis about output structure, not a commitment — hold it next to the Layer Map (item 4) and refine it against the evidence at the Step 3→4 bridge.

### Framework Selection Logic

Before executing research, select 1-3 analytical frameworks from [the frameworks reference](references/frameworks.md) that fit the topic. Framework selection follows this logic:

| If the research involves...                        | Use these frameworks                                                                         |
| -------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| Entering a new market or industry                  | PESTEL + Porter's Five Forces + Market Segmentation                                          |
| Understanding customer needs or product-market fit | Jobs-to-be-Done + Value Proposition Canvas                                                   |
| Evaluating competitive position                    | Competitive Positioning Map + Porter's Five Forces                                           |
| Assessing a business opportunity                   | Business Model Canvas + SWOT (done properly)                                                 |
| Regulatory or policy landscape                     | Regulatory Landscape Mapping + PESTEL                                                        |
| Technology or product decisions                    | Technology Adoption Lifecycle + Build vs Buy Matrix                                          |
| Solving an operational problem                     | Root Cause Analysis + Analogous Industry Scan                                                |
| Investigating a codebase                           | Root Cause Analysis + Codebase Investigation playbook ([playbooks](references/playbooks.md)) |
| Investigating operational data or an incident      | Root Cause Analysis + Operational Data playbook ([playbooks](references/playbooks.md))       |
| Mixed substrate (market + internal corpus)         | An external framework above + Root Cause Analysis                                            |

Read [the frameworks reference](references/frameworks.md) for full framework instructions before applying them. Do not use frameworks you haven't read the instructions for — a poorly applied framework is worse than no framework.

**Substrate note:** Of the 12 frameworks, Root Cause Analysis and Analogous Industry Scan port to corpus research; the other 10 are calibrated for external/market work. For corpus substrates, the 5-layer methodology, Evidence-Critique Loop, Working Positions, and Red Team carry most of the weight — frameworks are supplementary.

### Working Positions Discipline

The working positions from item 8 are a live instrument, not a planning artifact. As you execute through the 5 layers, update each position with evidence-for, evidence-against, and a confidence level:

| Level      | Meaning                                                                 | Typical evidence basis                     |
| ---------- | ----------------------------------------------------------------------- | ------------------------------------------ |
| **High**   | Multiple independent source types agree; evidence is direct and current | 3+ source types converge                   |
| **Medium** | One authoritative source, or partial agreement across sources           | 1-2 source types, no contradiction         |
| **Low**    | Initial position, limited evidence, or sources conflict                 | Starting state, or single anecdotal source |

By the time you reach the Step 3→4 bridge (below), the position with the strongest evidence becomes the backbone of your synthesis narrative, and the runner-up becomes the foundation of the "Competing Perspectives & Counterarguments" section. This complements the red-team step — working positions prevent premature convergence during execution; red-teaming stress-tests the winning position after execution.

---

## Step 3: Research Execution — The 5 Layers

### Execution Discipline: The Evidence-Critique Loop

After every evidence acquisition — web fetch, web search, file read, grep across the corpus, dataset query, log scan, document excerpt — pause and answer four questions before proceeding:

1. **Assumptions** — What am I taking for granted that this evidence might not support?
2. **Disconfirmation** — Does this strengthen or weaken each working position? Adjust confidence levels accordingly.
3. **Gaps** — What sub-questions remain unanswered? What haven't I checked?
4. **Source quality** — Is this source authoritative, current (or version-relevant for code), and pointed at the user's specific context?

This loop is not a separate step — it is how you execute within each layer. In Layer 1, the loop is lightweight (a quick check, not a formal pause) since the information is surface-level and anchoring risk is low. The loop matters most in Layers 2-3 where narrative anchoring is the primary risk.

**Perspective-driven question loop (Layers 2-3):** Don't generate questions in the abstract — directly asking for questions underperforms. Per perspective (Step 2, item 9), run a short loop: from that lens, ask one sharp question → decompose it into concrete searches/greps → gather → answer it _from the evidence or explicitly decline_ (record an unanswered sub-question as a gap rather than backfilling from priors) → ask the next question, grounded in what you just learned. Stop a lens when its follow-ups stop surfacing anything new. Lenses run in parallel, and the divergence in what each surfaces is the point.

**Parallel execution:** When multiple independent acquisitions serve different sub-questions or source types, run them in parallel. During Layer 1, batch the surface scans (e.g., for market research: players + definitions + sizing; for codebase research: entry points + README + directory listing + dependency manifest; for dataset research: schema + row counts + null distribution + time range). During Layers 2-3, mix source types in parallel — for market: Reddit + G2 + government sources; for code: grep + git log + tests + error logs; for data: aggregate query + outlier sample + correlation scan + deploy history.

**Progress tracking:** At the start of research, create a single task via TaskCreate with the Core Question as subject and sub-questions + working positions as description. Every 2-3 fetches, update the task with the critique loop's key outputs: which positions were affected, confidence adjustments, and remaining gaps. This creates a progress trail the user can check during long research. Mark the task complete when delivering the output.

**Evidence ledger:** Log every source the moment you gather it — its locator (URL, `file:line`, `query → result`, or `doc: excerpt`), the perspective and sub-question that surfaced it, and a one-line takeaway — in the progress trail. The locator is the source's stable handle: cite it inline (per Writing Standards) and reuse the _exact same string_ every time. Because the ledger is built at acquisition, the final Sources & Confidence list is just the locators you actually cited — a mechanical filter over the ledger, not a reconstruction from memory. Stable locator strings are also what let the citation-integrity gate (Execution Checklist) verify your draft deterministically.

**Context management:** Deep research sessions involve extensive web fetching and may approach context limits. Do not stop research early due to context pressure — if context is compacted, continue from where you left off using the task's progress trail as your guide. The task updates exist precisely for this scenario.

### Layer 1: Surface Scan

The easily accessible information. Table stakes.

**Capture, by substrate:**

- _External / market research:_ key players, standard definitions, basic market data, conventional wisdom — the "Wikipedia version."
- _Codebase research:_ entry points, README, directory structure, dependency manifest, top-level architecture (if any), the obvious file names for the area.
- _Dataset / log research:_ schema or columns, time range, row counts, null distributions, distinct-value counts, the headline aggregate metrics.
- _Document-set research:_ top-level structure, authors, dates, table of contents, headline claims.

**Time allocation:** ~10% of effort. Get this done fast and move on.

<quality_gate>
You can answer the "what is this thing made of" question — top players / entry points / schema / structure — with a citation for each. If yes, Layer 1 is done.
</quality_gate>

### Layer 2: Structure & Landscape

How the space is organized — not a list, but a map with decision logic.

**Capture:** the decision tree of how the space branches. Concretely:

- _Market research:_ segments with real differentiators, business model variations with tradeoffs, regulatory framework
- _Codebase research:_ module boundaries, interfaces and contracts, the happy-path execution trace, what depends on what
- _Dataset / log research:_ the dimensions that matter (time, cohort, version, region), distribution shape, baseline vs anomaly
- _Document-set research:_ taxonomy, recurring themes, sources of authority within the set

**The key technique:** For every branch or option, answer three questions:

- When does this branch WIN? (What conditions make it the best/relevant choice?)
- What does this branch SACRIFICE? (What do you give up by going this way?)
- Who actually CHOOSES this branch and why? (Real examples, not hypotheticals)

<quality_gate>
Could someone use this section to make a preliminary decision about which segment / module / cohort to pursue? If not, it's too shallow.
</quality_gate>

### Layer 3: Depth Dive (Where the Value Lives)

This is the most important layer. Most research stops at Layer 2. This skill keeps going.

**Capture:**

- Real-world case studies (successes AND failures, with specifics — names, numbers, timelines)
- Implementation gotchas and hidden costs nobody mentions upfront
- Regulatory edge cases and how they're actually enforced (vs. what's written)
- What experienced practitioners say privately vs. the official narrative
- Second-order effects ("if you do X, then Y also happens, which causes Z")
- Failure modes and the common mistakes that cause them
- The gap between marketing claims and operational reality

**Where to find Layer 3 information** (organized by source-type axis — see [source selection](references/source-selection.md) for the full taxonomy. Most projects need at least two axes; web and corpus examples can substitute or stack):

- **Practitioner accounts** (real people, doing the thing, candid)
  - _Web:_ Reddit and niche forums, conference talks, podcast interviews, support-forum threads
  - _Corpus:_ support tickets, on-call notes, internal Slack threads, PR review discussions, postmortems, author git blame on the gnarly code

- **Adversarial / failure signals** (what went wrong, what doesn't work)
  - _Web:_ 1- and 2-star reviews on G2/Capterra/Trustpilot/App Store, BBB complaints, court filings, FTC actions, government enforcement records, academic "limitations" sections
  - _Corpus:_ error logs and exception traces, incident postmortems, recent reverts, TODO/FIXME/XXX/HACK comments, deprecated-but-still-used modules, failing or skipped tests

- **Derived / aggregated views** (the bird's-eye)
  - _Web:_ industry reports, market research, systematic reviews
  - _Corpus:_ dashboards, metric exports, query result aggregates, code complexity reports, dependency graphs, test coverage reports

- **Operational reality signals** (what the org / system is actually doing)
  - _Web:_ job postings, conference sponsor lists, partnership announcements, product changelogs, regulatory comment periods
  - _Corpus:_ recent commit cadence by area, PR review patterns, CODEOWNERS, deployment frequency, on-call rotations, sprint planning docs

- **Authoritative sources** (the source of truth)
  - _Web:_ .gov regulations, SEC filings, original RFCs, standard-body specs (W3C/IETF/ISO), peer-reviewed primary research
  - _Corpus:_ spec documents, schema definitions, API contracts, test fixtures, source-of-truth tables, design docs

**The Absence Test:** After gathering Layer 3 information, ask: "What am I NOT seeing? What should exist here but doesn't?" Absence is itself informative — if nobody is writing about failure cases (web) or there are no tests for a code path (corpus), either the space/code is too new or the failures are being hidden.

**The Unused-Evidence Sweep:** Periodically review what you gathered but did _not_ cite or use. Uncited snippets and tangents are the richest pointer to the next under-explored angle — mine them deliberately to push into new territory instead of circling the same few sources. This is the generative complement to the Absence Test (what's missing) and a direct counter to the Anchoring and Source-stacking anti-patterns (what you over-relied on).

<quality_gate>
Does this section contain at least 3 specific, non-obvious insights that would surprise someone with surface-level knowledge of the topic? If not, go deeper.
</quality_gate>

### Layer 4: Adjacent Opportunities (10-15x Zone)

Things the user didn't ask about but should know exist.

**Identification techniques:**

- **Customer-outward:** "Who else serves this customer, and what else do they need?"
- **Solution-outward:** "What other problems does this solution partially address?"
- **Regulatory-outward:** "What other rules/programs share the same regulatory framework?"
- **Technology-outward:** "What other applications use the same underlying technology?"
- **Business-model-outward:** "What other businesses use a similar revenue/delivery model?"

**For each adjacency, provide:**

- What it is (1-2 sentences)
- Why it's relevant to the original question
- Signal strength (high / medium / low)
- The one thing to search if the user wants to explore it

<quality_gate>
At least 3 adjacent opportunities identified. At least 1 should be genuinely surprising.
</quality_gate>

### Layer 5: Horizon Pointers (25x Zone)

Brief flags for things that exist but are outside scope.

**Format:** 3-8 items, each with a one-liner, why it might matter, and a starting point for exploration.

<quality_gate>
These should be things the user would thank you for mentioning, not obvious filler.
</quality_gate>

### Step 3→4 Bridge: Evaluate Working Positions

After completing all 5 layers and before entering synthesis, formalize the running confidence you've been tracking through the critique loop:

For each working position:

- What evidence supports it? (Source type, layer where found, confidence)
- What evidence contradicts it? (Source type, layer where found, confidence)
- Current confidence level (high / medium / low)

The position with the strongest evidence set becomes the backbone of the synthesis narrative. The runner-up and its supporting evidence provide a starting point for the Red Team step — but the Red Team may surface a stronger counter-argument that wasn't one of your working positions.

If no position clearly leads, this itself is a finding. Present the genuine uncertainty in the output rather than forcing a conclusion. Flag the specific evidence that would resolve the uncertainty if it existed.

**Refine the provisional outline against the evidence.** Compare the Step 2 provisional outline to what the gathered evidence actually supports. Sections the evidence forced you to add, drop, merge, or reweight are findings in their own right — the delta between your priors and the evidence is exactly where the obvious assumption got challenged (feed it to 4b silence/divergence patterns and the Red Team). The refined outline becomes the backbone for 4e Narrative Arc.

---

## Step 4: Synthesis

After gathering information across all 5 layers, do NOT dump findings into the output template. First, synthesize.

Read [the full synthesis methodology](references/synthesis-engine.md).

The core synthesis steps are:

### 4a. Triangulate

Cross-reference findings from different source types. Where do 3+ independent sources agree? That's high-confidence. Where do sources contradict? That needs explicit treatment.

### 4b. Identify Patterns

Look across all findings for:

- **Convergence patterns:** Multiple unrelated sources pointing to the same conclusion
- **Divergence patterns:** A clear split between two camps (both may be right in different contexts)
- **Silence patterns:** Something that should be discussed but isn't
- **Trend patterns:** Directional movement across time

### 4c. Extract Insights (Not Just Facts)

An insight is a fact + context + implication. Transform raw findings:

- **Fact:** "Company X launched feature Y in 2024"
- **Insight:** "Company X launched feature Y in 2024, which signals that the market is moving toward Z. This matters because it changes the competitive dynamics for anyone entering now — you'd need to match Y as table stakes rather than treating it as a differentiator."

Every major finding in the output should be elevated from fact to insight.

### 4d. Red Team Your Own Conclusions

Before finalizing, deliberately attempt to disprove the emerging narrative. This is mandatory, not optional.

**Red Team Checklist:**

- What's the strongest argument AGAINST the conclusion forming in this research?
- What would need to be true for the opposite conclusion to hold?
- Is there survivorship bias? (Are we only seeing the successes?)
- Is there recency bias? (Are we overweighting recent events?)
- Is there source bias? (Are most of our sources from one perspective?)
- What would a skeptic say about this research?
- What's the most likely way this research could be WRONG?

Surface the strongest counter-argument in the output. If the research conclusion still holds after red-teaming, say so and explain why. If the red team raises genuine doubts, flag them prominently.

### 4e. Build the Narrative Arc

The output should tell a story, not present a filing cabinet. Before writing, identify:

- What's the single most important thing the reader should understand?
- What's the natural order of revelation? (What does the reader need to understand first before the next piece makes sense?)
- Where are the "turns" — the moments where the obvious assumption gets challenged?

---

## Step 5: Output Construction

### Format Selection

- **Markdown (.md):** Default for most research. Quick to read, easy to reference.
- **Word document (.docx):** Use when the topic is formal, the output is very long (5000+ words), or the context suggests the deliverable will be shared externally.

### Document Structure

<output_template>

# [Research Topic]: Deep Research Brief

## TL;DR

3-5 sentences. The most important findings. A busy person who reads only this
walks away with the key insight. This is NOT a summary of what the doc covers —
it's the answer.

## Context & Scope

What was researched, why, and what's explicitly in/out of scope. State the
frameworks used and why.

## The Landscape

Layer 1 + Layer 2 combined into a coherent narrative. Use the most appropriate
structure for the topic:

- Comparison tables for evaluating alternatives
- Decision trees for branching choices
- Market maps for competitive positioning
- Segment breakdowns for market entry
  Apply the selected analytical framework(s) here.

## [Custom Title for the Depth Section]

Layer 3 content. Title this section based on the actual content:

- "Implementation Reality" for product/feature research
- "What Practitioners Actually Experience" for market research
- "Regulatory Deep Cuts" for compliance research
- "How Others Solved This" for problem-solving research

Subsections follow the natural structure of findings. Use specific case studies,
contrasting perspectives, and concrete examples.

## Adjacent Opportunities

Layer 4 content. Each item structured with:

- What it is
- Why it's relevant
- Signal strength
- Next step to explore

## Competing Perspectives & Counterarguments

Red team output. The strongest case against the emerging conclusions.
Why the research might be wrong. What would need to be true for the
opposite conclusion to hold.

## Decision Points

(If the research informs a decision)
Crystallize key tradeoffs into clearly framed choices:

- Option A: [description] → leads to [outcome], sacrifices [tradeoff]
- Option B: [description] → leads to [outcome], sacrifices [tradeoff]
  Not recommendations unless explicitly asked — just cleanly framed decisions
  with consequences.

## Horizon: Worth Knowing About

Layer 5 content. Brief pointers to the 25x zone.

## Sources & Confidence

The sources actually cited in the body (every entry cited somewhere; every body claim traces to an entry), each with its provenance — which perspective or sub-question surfaced it — and why it was weighted as it was.
Flag anything where information was thin, contradictory, or limited.
Rate overall confidence: HIGH / MEDIUM / LOW with reasoning.
</output_template>

### Writing Standards

- Write in prose, not bullet dumps. Bullets only for genuinely list-like content
- Ground every claim: one drawn from this research carries an inline citation to a specific source (`[URL]`, `[file:line]`, `[query → result]`, or `[doc: excerpt]`); one from training knowledge is flagged "general knowledge, not verified in this research"; one the evidence won't support is cut or declined (per the Step 3 question loop), never left uncited. A bare confidence level is not a substitute for a citation.
- Competing perspectives sit side by side, not buried
- Numbers always get context (market size needs growth rate, comparable benchmarks, or "so what")
- Tables for comparisons (2+ options, 3+ dimensions)
- Section lengths proportional to importance, not equal
- No filler phrases ("in today's rapidly evolving landscape," "it's important to note")
- No jargon without definition on first use
- Active voice, direct statements
- When uncertain, say so explicitly with reasoning

---

## Execution Checklist (Verify Before Delivering)

### Research Sufficiency (check these FIRST)

These criteria apply to the research execution itself, not to scoping. The "move fast on ambiguous cases" guidance in Step 1 is about how much to ask the user before starting, not about how thorough the research should be.

- [ ] All sub-questions from the research plan have been addressed (or explicitly marked as unanswerable with reasoning)
- [ ] At least one working position reached medium confidence before synthesis began
- [ ] At least one disconfirmation attempt was made against the leading position
- [ ] Confidence ratings were updated from their initial values (if they weren't, not enough evidence was gathered)
- [ ] Remaining uncertainties are flagged with their confidence levels

If any of these fail, go back and research more before proceeding to output construction.

### Output Quality (then check these)

- [ ] TL;DR could stand alone and answers the actual question
- [ ] At least one analytical framework was applied (not just mentioned)
- [ ] Layer 3 exists and contains 3+ non-obvious insights
- [ ] At least 3 adjacent opportunities surfaced (Layer 4)
- [ ] Horizon pointers included (Layer 5)
- [ ] Red team step completed — counter-arguments are in the document
- [ ] Competing perspectives represented
- [ ] Sources and confidence levels noted throughout
- [ ] Citation-integrity gate passed — run the check below and resolve every orphan before delivering
- [ ] Synthesis happened — output contains insights, not just facts
- [ ] Document tells a narrative, not a data dump
- [ ] Someone with zero knowledge could follow the document
- [ ] Someone with deep knowledge would learn something new
- [ ] Output is genuinely 10x+ of a surface-level answer
- [ ] No section is generic filler
- [ ] The "so what" is clear for every major finding

### Citation-integrity gate

Don't self-attest that citations line up — verify it in code. Write the brief to a file, then run a structural check that the body and the Sources list agree: an **orphan citation** is cited but not listed; an **orphan source** is listed but never cited. This ports STORM's deterministic citation post-processing; it catches structural drift. A claim with _no_ citation at all is a semantic gap a grep can't see — that still needs your review, or a scoped verify pass (a subagent given the draft + ledger) for high-stakes briefs.

```bash
# Citation-integrity gate — run on the draft before delivering.
brief="brief.md"                                              # ← your draft file
pat='https?://[^] )]+|[A-Za-z0-9_./-]+\.[A-Za-z0-9]+:[0-9]+'  # URLs and file:line (cite URLs in [brackets])
body=$(awk '/^## Sources/{exit} {print}' "$brief")
srcs=$(awk '/^## Sources/{f=1} f' "$brief")
diff <(printf '%s\n' "$body" | grep -oE "$pat" | sort -u) \
     <(printf '%s\n' "$srcs" | grep -oE "$pat" | sort -u) \
  | grep -E '^[<>]' && echo "^ < cited but not listed | > listed but never cited" || echo "PASS"
```

---

## Reference Files

Read these BEFORE executing research. They contain detailed methodology that dramatically improves output quality.

| File                                               | What it contains                                                                                                                  | When to read                                                               |
| -------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| [frameworks](references/frameworks.md)             | 12 analytical frameworks with selection logic and application instructions (calibrated for market/product/strategy research)      | Read when applying a framework — optional for codebase/data investigations |
| [synthesis engine](references/synthesis-engine.md) | Synthesis techniques, red-team methodology, pattern recognition, confidence calibration                                           | Always — use during Step 4                                                 |
| [playbooks](references/playbooks.md)               | Step-by-step research playbooks: 6 external/market categories + Codebase Investigation + Operational Data / Anomaly Investigation | Read the relevant playbook for your topic                                  |
| [source selection](references/source-selection.md) | Source-type axes (Authoritative, Practitioner, Adversarial, Derived, Operational) with web AND corpus examples, plus red flags    | Always — use during source strategy                                        |
| [examples](references/examples.md)                 | Good vs bad output comparisons with commentary                                                                                    | Read when uncertain about quality bar                                      |

---

## Anti-Patterns

These failure modes are common enough to name. If you catch yourself doing one, stop and correct.

- **Anchoring**: Locking onto the first plausible narrative and seeking only confirming evidence. _Counter:_ Your working positions exist specifically to prevent this. If you can't articulate the case against your emerging conclusion, you're anchored.
- **Source stacking**: Fetching five sources that all say the same thing to feel confident, rather than seeking diverse source types. _Counter:_ Vary source types (docs, forums, reviews, data) — agreement across types is real confidence; agreement within one type is echo.
- **Premature synthesis**: Drawing conclusions before Layer 3 is done. _Counter:_ Check sub-question coverage before synthesizing. If you haven't hit a non-obvious insight yet, you haven't gone deep enough.
- **Recency bias**: Assuming the newest source is the most accurate. _Counter:_ Check whether new information supersedes or merely adds to older authoritative sources.
- **Skipping the red team**: Delivering conclusions without attempting to disprove them. Unchallenged conclusions are unreliable regardless of how much evidence supports them.
- **Framework theater**: Applying a framework as a checkbox exercise rather than a thinking tool. A superficial PESTEL or Porter's analysis actively misleads — it gives the appearance of rigor without the substance.
- **Layer 3 avoidance**: Stopping at the landscape level because Layer 3 requires harder-to-find evidence (deep web venues, internal logs, edge-case code paths, adversarial signals, outlier records). The value of this skill lives in Layer 3. Skipping it makes the output replaceable by a surface-level scan — which the user could have done themselves in five minutes.
- **Analysis paralysis**: Endlessly gathering more sources because confidence hasn't reached "high" on every claim. _Counter:_ Research is complete when the completion criteria are met, not when every possible source has been exhausted. Medium confidence with flagged uncertainties is a valid and honest research outcome.
