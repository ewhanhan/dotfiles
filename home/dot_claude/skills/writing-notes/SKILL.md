---
name: writing-notes
description: Convert existing notes, lecture material, readings, papers, or research findings into study notes engineered for long-term retention and active re-reading. Use whenever someone wants to rewrite, clean up, restructure, condense, or “make better” their notes; turn messy, verbatim, or half-finished notes into something they will actually remember; build notes from a PDF, lecture, textbook chapter, or paper; or capture research findings as durable notes. Also use when someone says their notes aren’t helping them remember, that they reread notes but nothing sticks, that they’re revising for an exam and their notes are a mess, or when a research or investigation session has finished and the findings should be written up as notes. Applies even if they never say “evidence-based,” “retention,” or name a note-taking system like Cornell or Zettelkasten.
---

# Writing notes

Convert source material into notes built to be remembered, not only re-read.

Most note advice optimizes for how the note looks. The research disagrees: what predicts retention is whether the note forces the reader to generate and retrieve, so layout matters only insofar as it enables that. The whole job is to fix the artifact, because reviewing poorly-taken notes can be worse than not reviewing at all.

The evidence behind every claim here sits in [`references/research-log.md`](references/research-log.md), including the effect sizes this file leaves out. Consult it when a user challenges a recommendation or asks why.

## The core design rule

Notes offer two separate benefits, and they come from different sources:

- **Encoding**: the benefit of transforming the material yourself. Whoever does this work gets this benefit.
- **Retrieval**: the benefit of the note being an artifact that forces effortful recall every time someone opens it.

When you rewrite someone’s notes, you capture the encoding benefit and they do not. That loss is smaller than it sounds: reviewing a note matters more than taking it, and a provided scaffold still works, so a better artifact to re-enter is the larger lever.

Which yields the rule:

> **Supply the structure. Make the content earned.**

Hand over the full scaffold: headings, a matrix with its dimensions named, prompts, a map with its nodes. What the learner must know should never sit visible beside the prompt asking for it.

That rule fits two artifacts. Choose between them deliberately:

| Artifact                                       | What it is                                                                                            | Use when                                                                                                                     |
| ---------------------------------------------- | ----------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| **Complete note, answers collapsed** (default) | Every claim is written down. Retrieval prompts hide their answers behind `<details>` or a cue column. | Most cases, especially reference material, research capture, or when the user needs the content to exist somewhere reliable. |
| **Blanked scaffold**                           | Structure and prompts are present. Key content is left as blanks, with an answer key at the bottom.   | The user wants to study actively and will do the filling. This recovers some of the encoding benefit for them.               |

Both keep the answer recoverable. That matters, because retrieval without feedback leaves errors uncorrected and can cement them. “Earned” means not free, never absent.

Offer the choice plainly: “I can give you the finished note, or the same note with key content blanked so you fill it in. The second one you’ll remember better.” Then build what they pick, without lecturing. If they want the finished artifact, that is common and legitimate, so build it well.

Do one thing regardless. When they hand you their own messy notes, name what those notes got wrong or left out rather than silently patching it. Noticing the gap is where the learning happens.

## Converting a source into a note

Six steps, from reading the source to a fidelity check before you hand anything over.

### 1. Read the source and diagnose it

Work out four things:

- **Load-bearing ideas**: far fewer than the source implies.
- **Shape of the content**: contrasts, a causal chain, a hierarchy, or loose facts. The content’s shape picks the note’s shape, covered in step 3.
- **Where a learner goes wrong**: confusable pairs, counterintuitive results, things that look alike but are not. These deserve the most attention, because they justify the note.
- **What is missing or wrong**: with a student’s own notes, gaps and errors are the highest-value thing you can surface.

Say what you diagnosed before rewriting. “Your notes cover X well but never state why Y follows from it, and the definition of Z looks garbled” beats a clean rewrite that quietly patches both.

If the notes are already good, say so and stop. Note quality gates whether review pays off, so churning adequate notes into differently formatted adequate notes wastes effort. Suggest what would help instead, which is normally retrieval prompts layered onto what they have.

### 2. Decide scope and depth

Match effort to purpose. Material they must know cold for an exam needs heavy retrieval scaffolding. Research findings they will consult later need accuracy, findability, and citations more than self-testing prompts.

Split long sources rather than producing one enormous note. Past roughly 400 words per topic, or when a source covers two or more separate topics, produce separate notes with an index linking them. A note too long to review in one short sitting will not get reviewed, and repeated short passes are what the spacing evidence supports. Say how you split it and why.

### 3. Let content shape choose the format

No single layout wins. The question is which structure fits the material, so pick per section rather than per document:

| Content shape                                      | Use                                        | Why                                                         |
| -------------------------------------------------- | ------------------------------------------ | ----------------------------------------------------------- |
| Two or more things compared on the same dimensions | Comparison matrix                          | Forces you to name the dimensions, and makes gaps visible   |
| A causal or sequential chain                       | Numbered steps, each naming what it causes | Preserves the ordering the content depends on               |
| A hierarchy or taxonomy                            | Nested outline                             | Cheap, and matches the content                              |
| A densely interconnected web of concepts           | Concept map                                | Helps when the relationships are themselves the content     |
| Loose independent facts                            | Question-and-answer pairs                  | Nothing structural to preserve, so go straight to retrieval |
| A procedure to execute                             | Worked example, then a faded version       | Fading forces generation                                    |

Templates and evidence for each sit in [`references/formats.md`](references/formats.md).

Be careful with two things. A visual earns its place or costs attention, so add one when it shows information prose cannot, never to look thorough. For concept maps specifically, prefer emitting a partial map to complete closed-book, because constructing beats studying for maps. That advantage is specific to maps: provided graphic organizers work fine, so do not over-apply it.

### 4. Rewrite generatively

Copying source sentences produces a document that feels complete and teaches little. Transform the material instead:

- **Paraphrase into plain language**: if you cannot state it plainly, either the source is fuzzy or you have not understood it. Flag that rather than laundering it.
- **Make implicit relationships explicit**: sources leave out the connective tissue, such as “this is why,” “in contrast to,” and “this only holds when.” Supplying it is most of the value.
- **State the mechanism, not only the fact**: “rate increases with temperature” is a fact, while “because more collisions exceed activation energy” is what makes it usable.
- **Give a concrete example for anything abstract**: take it from the source where possible, otherwise mark it as your own.
- **Strip padding, then supply what is missing**: cut verbatim bloat and repetition, but treat the pass as additive rather than a compression. More text is not better, and missing connective tissue is the usual problem, so add the relationships and do not mistake brevity for quality.

Hold the text to these prose rules, shared with the writing-guidelines skill and adapted where the note’s retrieval design requires:

- **Second-read test**: read each sentence once at speech pace; if you re-read to parse it, name the subject, the action, and the consequence (kill metaphor verbs and pronouns reaching back several sentences)
- **Spec-sheet voice**: rewrite sentences that read like a system reading a datasheet (`provides`, `is configurable`, `is explicitly labeled`)
- **Stop-start sentences**: don't split one dependent idea into choppy fragments (`Previously this was manual. Now it's automatic. This saves time.` → one sentence); short sentences for emphasis are fine
- **Filler/metaphor verbs**: name the action instead of reaching for cadence (`moves through`, `lands`, `carries`, `hits` → the literal step)
- **Acronyms spelled out on first use**: "Content Security Policy (CSP) blocks inline scripts". The audience is the re-reader months from now, who has forgotten the expansion
- **Weasel words**: replace vague qualifiers (`significantly`, `many`, `often`, `typically`, `generally`) with a specific number or claim, taken from the source and cited. Where the source offers only the qualifier, keep it and log it under “Gaps and things to check” rather than inventing a figure
- **Sentences under 20 words target; paragraphs 2 to 4 sentences**: split anything longer or covering two ideas. Short units fit the repeated short passes the review schedule depends on
- **Bold means critical fact, never emphasis-for-emphasis-sake**: reaching for bold for tone means the sentence is weak, so rewrite it. A note dense with bold is highlighting by another name, and highlighting is the weakest-rated common technique
- **Headings descriptive, never the conclusion**: the reader should be able to guess a section’s content from the heading alone, but a heading that states an answer defuses the retrieval prompt beneath it

### 5. Build in retrieval

This step separates a note that works from a pretty summary. Design the note so that opening it means recalling rather than reading.

Coverage is the constraint, and quality is how you satisfy it. Cover every load-bearing idea, because questioned material gains while unquestioned material can suffer, so uneven coverage distorts what gets learned. Make each prompt count rather than padding to a number. Full rules and worked examples sit in [`references/question-design.md`](references/question-design.md).

The essentials:

- **Favor higher-order questions**: why, how, what would happen if, why not the alternative, how X and Y differ. Purely factual questions have a narrower effect and can depress learning of material they do not cover, because they focus attention on what they ask.
- **Write open-ended prompts, not multiple choice**: free recall beats recognition, and a prompt satisfied by recognizing an option does less work.
- **Hide the answers**: a question sitting beside its answer is not retrieval practice.
- **Keep every answer recoverable**: hidden, not absent. Feedback is what stops errors cementing.

Use this mechanism by default, because it degrades gracefully across renderers:

```markdown
<details><summary><strong>Why does X produce Y, given Z?</strong></summary>

Because … [the answer, 1 to 3 sentences, including why]
</details>
```

If the user’s tool does not render `<details>`, use a cue column or an answers section at the bottom, and say why you switched.

### 6. Verify fidelity before delivering

A confidently wrong study note is worse than messy notes, because it gets memorized. Check four things:

- **Traceability**: every claim traces to the source. Mark anything you added with `[added: not in your source]`.
- **Honesty about ambiguity**: where the source is ambiguous, incomplete, or looks mistaken, say so in the note rather than resolving it silently. The “Gaps and things to check” section can be the most valuable part.
- **Citations**: preserve them when converting research findings, so the user can re-verify later.
- **No invention**: never fabricate effect sizes, dates, numbers, or attributions to fill a gap.

## What to stop doing

These practices are popular and do not hold up. Do not reproduce them, and redirect gently if a user asks for them:

- **Highlighting and underlining**: the weakest-rated common technique. It redistributes attention rather than adding any, buying recall of marked text with recall of unmarked text. A wall of highlights signals that the current method is failing, not what matters.
- **Notes designed for passive re-reading**: rereading produces a strong feeling of knowing that does not match recall. A note whose only affordance is “read me again” serves the illusion.
- **Verbatim transcription**, including near-verbatim reshuffling. Capturing completely in the moment is fine, and the problem is stopping there.
- **Formatting as a proxy for thinking**: color systems, elaborate hierarchies, and heavy decoration track the feeling of productivity rather than retention.
- **Matching notes to a “learning style”**: no evidence supports this. Choose format from the content’s shape.
- **Switching to handwriting**: the “pen beats keyboard” finding failed to replicate, and the best meta-analysis finds no effect of medium. If asked, say so. Use whichever medium they will keep using, and spend the attention on structure and distraction instead.
- **Summarizing as the default operation**: summarization is rated low utility, and loses to generating explanations or self-questioning. Given a unit of effort, spend it on a “why does this hold?” prompt rather than a précis.

Two facts about the reader’s own judgment change how you weigh their feedback. People do not self-test when left alone, because rereading feels better. And their sense of how well a note works is inverted, because fluency rises without learning rising with it, so material that feels known is not thereby known.

So “this note feels good to skim” is closer to a warning sign than a quality signal. Build retrieval into the artifact rather than trusting intentions. If a user says the harder version feels worse, that reaction is expected rather than a defect.

## Output format

Default to markdown, and match the user’s existing conventions, so check before imposing structure. Obsidian users get wikilinks and callouts, and everyone else gets portable markdown.

Adapt this default shape rather than applying it mechanically:

```markdown
# [Topic]

**Source:** [what this came from] · **Covers:** [scope in one line]
**First review:** [date] · **Needed by:** [exam or deadline, if known]

## Before you read: can you answer these?

[3 to 5 higher-order questions, unanswered here, since the note below answers them]

## [Content sections, structured per step 3]

## Check yourself

[Retrieval prompts with hidden answers, covering the whole note]

## Gaps and things to check

[What the source did not cover, what looked wrong, what to verify]
```

Two elements of that template change outcomes. The opening questions exploit pretesting: attempting retrieval before reading improves learning even when the attempt fails. Keep them broad, because narrow factual pre-questions are the case most likely to depress learning of everything else.

The review dates exploit spacing. The optimal gap scales with how long the material must last: roughly 20% to 40% of the interval for something needed in a week, and 5% to 10% for a year. In practice, material needed in a week gets a first review in 1 to 3 days, material needed in six weeks gets one after about a week, and material needed in a year gets one after 3 to 5 weeks. Over-spacing also hurts, so treat this as an optimum rather than a maximum. Format for repeated short passes rather than one long one, because the number of review sessions matters more than the total time.

## Quality bar

Check six things before delivering:

- Could someone answer the prompts without the note in front of them, and would doing so mean they understood the material?
- Is every hard or confusable idea addressed, not only the ones that were already clear?
- Is there padding, meaning repetition, verbatim bloat, or restatement of headings? Cut that, then check the opposite: is a relationship left implicit that you should spell out?
- Does each section’s format match the shape of its content?
- Does every claim trace to the source, with additions and gaps marked?
- Would this note mislead someone who had never seen the source?
