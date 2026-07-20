# Choosing and building note formats

Format is a means rather than the point. Pick the structure that matches the shape of the content, then make sure it supports retrieval. Evidence citations point into [`research-log.md`](research-log.md).

## The selection rule

Ask what the content is, then pick. Mix formats within one document, since most real material contains more than one shape:

| Content shape                                                 | Use                                                      | Notes                                            |
| ------------------------------------------------------------- | -------------------------------------------------------- | ------------------------------------------------ |
| Multiple items compared across shared dimensions              | [Comparison matrix](#comparison-matrix)                  | Best-supported structure for relational material |
| A process, causal chain, or ordered procedure                 | [Sequence](#sequence-and-causal-chain)                   | Order is the information, so preserve it         |
| A hierarchy or taxonomy                                       | [Nested outline](#nested-outline)                        | Cheap, familiar, adequate                        |
| A web of interlinked concepts where the links are the content | [Concept map](#concept-map)                              | Give a partial map to complete closed-book       |
| Independent facts with no structure to preserve               | [Q&A pairs](#question-and-answer-pairs)                  | Skip straight to retrieval format                |
| A procedure the learner must execute                          | [Worked example and fading](#worked-example-with-fading) | Fading forces generation                         |
| Anything you are revising for an exam                         | Add a [cue column](#cue-column-cornell-style)            | Converts any layout into a self-testing one      |

## Comparison matrix

When you compare two or more things on the same dimensions, a table works better than prose. It forces you to name the dimensions, and empty cells expose gaps in the source or in your understanding, which is diagnostic information you would otherwise miss.

This has the best comparative support of any note structure, though the comparative literature is thin and no meta-analysis ranks named formats against each other. Say so if a user pushes.

```markdown
|              | Mechanism | When it wins | Fails when | Typical cost |
| ------------ | --------- | ------------ | ---------- | ------------ |
| **Option A** |           |              |            |              |
| **Option B** |           |              |            |              |
```

Build it by naming the dimensions first, then filling cells. If a cell is empty because the source never said, write an em-rule placeholder and log it under gaps. Do not guess.

Row order is not cosmetic. Put related rows next to each other and group columns that answer the same kind of question, because a matrix earns its benefit from placing things worth comparing in adjacency; the same content in an arbitrary order underperforms.

Pair the matrix with a relational prompt, such as “cover the Fails when column, then reconstruct it for each option.”

## Cue column (Cornell-style)

The Cornell layout’s real mechanism is the cue column: questions on the left, content on the right, so the reader can cover the content and self-test. The retrieval function does the work, so treat the specific page geometry as one implementation of it rather than the point.

The Cornell system as a branded package is not specially validated, so do not oversell it. What carries the benefit is having a second channel you can cover, not the layout. So use a cue column because covering it forces retrieval, and do not spend effort on the summary strip believing it does measurable work. Keep the strip if the user likes it, since it costs little and writing it is generative. (Evidence in [`research-log.md`](research-log.md#is-cornell-special).)

```markdown
| Cue                                       | Content                                                                                                                       |
| ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------- |
| Why does the effect reverse for experts?  | Expertise reversal: guidance that helps novices becomes redundant once schemas exist, so it adds load instead of reducing it. |
| What predicts whether interleaving helps? |                                                                                                                               |

**Summary:** [2-3 sentences, written from memory after covering the content column]
```

## Question-and-answer pairs

For material with no internal structure worth preserving, go straight to retrieval using the collapsible-answer format in [`question-design.md`](question-design.md#answers-and-feedback).

Keep answers explanatory rather than bare. A bare answer teaches recognition of the answer, while an explained answer teaches the reasoning that generates it.

## Sequence and causal chain

When order determines meaning, make each step name its consequence. That is what turns a list into something reconstructable:

```markdown
1. **Trigger**: receptor binds ligand, producing a conformational change
2. **Transduction**: [what the change causes]
3. **Amplification**: [what that in turn causes]

> Reconstruct this chain from step 1 without looking. Where does it break if
> step 2's kinase is inhibited?
```

Naming the consequence at each step forces you to state the link, which is the connective tissue that sources omit.

## Nested outline

Outlines suit genuine hierarchies. Their weakness is that they represent only parent-child relationships, so cross-links between branches disappear. If the material has meaningful lateral relationships, an outline hides them, so use a matrix or a map instead.

Keep depth shallow. At three levels an outline starts concealing structure rather than showing it.

## Concept map

A concept map is a node-link diagram whose labelled edges state the relationships. It suits material where the relationships between concepts are themselves the content.

Two findings shape how to use it:

- **Constructing beats studying, but studying still works.** Building a map helps more than reading a finished one, yet a provided map is not worthless, and provided organizers can match or beat learner-made ones. So do not refuse to hand someone a map. Hand them an incomplete one.
- **Closed-book beats open-book.** Retrieval practice outperforms mapping done while looking at the source, because mapping from memory is itself retrieval. That is the whole reason to leave gaps.

So give the learner a partial map to complete closed-book rather than a finished one. That single change converts the format into a retrieval activity instead of a copying one:

```markdown
Complete the missing edges and nodes:

    [Cognitive load] --increases with--> [Element interactivity]
           |                                      |
      reduced by                              [ ? ]
           v                                      v
    [Worked examples] --stops helping when--> [ ? ]
```

Mermaid renders in tools that support it, if you want a rendered diagram:

````markdown
```mermaid
graph TD
  A[Retrieval practice] -->|strengthens| B[Long-term retention]
  A -->|requires| C[Effortful recall]
  C -->|reduced by| D[Answer visible on page]
```
````

## Worked example with fading

Worked examples suit procedures. Show one fully worked instance, then progressively remove steps so the learner supplies them. Fading converts a passive example into a generative one:

```markdown
**Worked:** [complete solution, every step shown with reasoning]

**Faded:** [same problem type, steps 1-2 given, step 3 blank, answer hidden below]

**Solo:** [problem statement only]
```

Mind the expertise reversal caveat: heavy worked-example scaffolding helps novices and becomes counterproductive for people who already hold the schema. If the user is already competent in the area, skip to faded or solo.

## Visuals: when they help and when they cost

Add a visual when it shows information prose cannot, such as spatial relationships, topology, or simultaneous comparison. A picture added to make a note look thorough costs the reader attention and returns nothing.

Two layout rules have direct evidence behind them:

- **Keep labels adjacent to what they label**: forcing the reader to hold a legend in mind while looking elsewhere on the page splits attention and wastes working memory.
- **Do not narrate the diagram in prose as well**: redundant text alongside a self-explanatory visual competes with it rather than reinforcing it.

Choose visual formats from the content’s shape and the task, never from a learner-type label. See the “learning style” entry in the skill’s stop-doing list.

## On named systems

Users may ask for Cornell, Zettelkasten, PARA, or similar. Be useful rather than purist:

- Build what they asked for, since it is their system and familiarity has real value.
- Where the named system has an evidence-backed component, such as Cornell’s cue column or Zettelkasten’s requirement to restate an idea in your own words, lean into that component.
- Where it does not, do not manufacture a justification. The popular personal knowledge management systems are untested as packages. That is not proof they fail; it means the confident claims made for them outrun the evidence.
- Watch for the failure mode where a system absorbs effort into organizing, tagging, and linking rather than into retrieval. If someone’s notes are immaculately structured and they still cannot recall the content, that is the diagnosis.
