# Designing retrieval prompts

The questions do most of the work in a note. This page covers why question type changes outcomes, how to choose between factual and higher-order prompts, how much of the note to cover, where to place prompts, how to handle answers, and how to strengthen a weak draft. Evidence citations point into [`research-log.md`](research-log.md).

## Why question type is not a stylistic choice

The meta-analytic work on adjunct questions, meaning questions embedded directly in a document, found something that should change how you write them.

Questions strongly benefit the material they ask about, and benefit related material more weakly. Purely factual questions can also reduce retention of material they do not cover, when study time stays constant. A narrow factual question focuses attention on that fact at the expense of the surrounding material.

Higher-order questions avoid that penalty. They improved performance on repeated, related, and unrelated higher-order material, which is a broader benefit than factual questions produce.

The practical consequence: a note peppered with “what year did X happen?” style questions can leave the reader worse off on everything those questions skip. Question type and question coverage are correctness issues rather than polish.

## Higher-order over factual

Default to questions that require the reader to reason rather than to name:

| Weak (factual, narrow)                    | Strong (higher-order, generalizing)                                                                                                          |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| What is the activation energy?            | Why does raising temperature speed up a reaction more than raising concentration does?                                                       |
| When was the Treaty of Versailles signed? | Which provisions of Versailles most directly enabled the political conditions of the 1930s, and why those rather than the territorial terms? |
| What does `useMemo` do?                   | You have a component re-rendering on every keystroke. How would you decide whether `useMemo` is the right fix or a distraction?              |
| Define opportunity cost.                  | A firm has spare factory capacity. Explain why “we already own the factory, so using it is free” is wrong.                                   |

Factual questions are not banned. Some material is a body of facts that must be known cold, such as anatomy, vocabulary, and drug dosages, and factual questions fit that content. The rule is to avoid defaulting to them for conceptual material out of habit, because they are the easier kind to write.

## Open-ended over recognition

Free-recall prompts produce stronger retention than recognition. A prompt the reader can satisfy by recognizing a correct option does less work than one requiring them to produce the answer from memory.

So use no multiple choice in generated notes, no fill-in-the-blank where the surrounding sentence gives it away, and no questions whose answer sits visible in a heading two lines above.

Watch for accidental recognition. This prompt is weak:

> **Q:** Is the testing effect stronger for recall or recognition tests?

The answer is one of two named options. This version is better:

> **Q:** Two students revise the same chapter. One does multiple-choice quizzes, the other writes answers from a blank page. Who retains more a month later, and what is the mechanism?

## Coverage and density

Questioned material gains while unquestioned material can lose, so uneven coverage does more than miss opportunities: it distorts what gets learned. Cover every load-bearing idea in the note.

Density moderates the size of the effect, so decide it rather than defaulting. A workable heuristic is one prompt per distinct idea. If a section has no prompt, ask whether that section belongs in the note at all, since a section not worth testing is rarely worth keeping.

Do not pad to hit a number, and do not under-cover either. Treat “quality over quantity” as a standard for each prompt rather than licence to write three prompts for a twelve-idea note. Coverage is the constraint, and quality is how you satisfy it. Three excellent prompts beat twelve that restate headings, and twelve real ones beat three when there are twelve load-bearing ideas. If twelve feels like too many for one note, the note is too long, so split it as described in step 2 of the skill rather than dropping coverage.

## Placement: before and after

Both positions do useful and different work.

Pre-questions come before the content. Attempting retrieval before you know the answer improves learning even when the attempt fails, because the failed attempt primes the encoding. This is why the default template opens with questions the note has not yet answered. Keep these broad, since narrow factual pre-questions are the case most likely to depress learning of everything else.

Post-questions come after the content and carry the main retrieval load. Put them in a dedicated section so a review pass can run through them without re-reading the body.

The distance between a question and its relevant content did not moderate the effect, so you have real freedom in layout. Group questions where they are most usable rather than agonizing over adjacency.

## Answers and feedback

Retrieval without feedback leaves errors intact and can cement them. Every prompt needs a retrievable answer. The answer must not be free.

This holds for both artifacts the skill produces. In a complete note, the answer sits collapsed behind the prompt. In a blanked scaffold, the learner fills the blank and the answer key goes at the bottom of the document. Either way the answer exists somewhere, hidden rather than absent. A scaffold shipped with no key is the one variant to avoid.

Allowing readers to consult the source while answering did not reduce the benefit in the meta-analytic evidence. An open-book prompt that sends the reader back into the note to construct an answer is therefore legitimate, and still counts as retrieval. That licenses prompts such as “using the table above, work out what happens if X.”

Use this format for hidden answers, which is the most portable:

```markdown
<details><summary><strong>Q: Why does X follow from Y?</strong></summary>

Because Y establishes …, which means … The common mistake is to assume …
</details>
```

For renderers without `<details>`, fall back to a cue column, which is the mechanism the Cornell layout implements:

```markdown
| Cue                       | Content                                                     |
| ------------------------- | ----------------------------------------------------------- |
| Why does X follow from Y? | (cover this column while reviewing) Because Y establishes … |
```

An answers section at the end, with numbered prompts, also works.

Write answers that explain rather than assert. Use one to three sentences, including the why and, where useful, the mistake the question catches.

## Question patterns that work

Reach for these shapes when you are stuck:

- **Mechanism**: “why does X cause Y?” or “what is the step between X and Y?”
- **Contrast**: “X and Y look similar. What is the real difference, and when does it matter?”
- **Boundary**: “when does this stop being true?” or “what would break this?”
- **Counterfactual**: “what happens if we remove Z?”
- **Diagnosis**: “you observe symptom S. What are the candidate causes, and how would you tell them apart?”
- **Justify the alternative**: “why not do it the other way?”
- **Application**: a concrete scenario that requires applying the principle.
- **Error-catching**: “a classmate says [plausible wrong statement]. What is wrong with it?” This shape suits known misconceptions.

## Rewriting weak questions

Run a short pass over each draft prompt:

1. **Does pattern-matching a heading answer it?** Rewrite so it needs the content rather than the layout.
2. **Is the answer one word?** Either it is a fact worth knowing cold, or the prompt should ask why that word is the answer.
3. **Would a reader who understood the material and one who memorized it answer differently?** If not, the question does not discriminate.
4. **Does it cover something the note establishes?** Do not ask what the source never addressed, unless you are flagging it as a gap, in which case put it under “Gaps and things to check” rather than among the prompts.
