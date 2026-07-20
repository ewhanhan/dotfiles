# Research log: what the science says about note format

Running evidence document behind the `writing-notes` skill. Every
recommendation in [`../SKILL.md`](../SKILL.md), [`question-design.md`](question-design.md),
and [`formats.md`](formats.md) should trace to something here.

## How to read the confidence labels

- **VERIFIED**, the abstract or full text was retrieved and read during the
  research session that produced this document.
- **SECONDHAND**, the finding was read inside another source, not the original.
- **TRAINING-ONLY**, recalled, not retrieved. Kept because it’s useful, flagged
  because it isn’t checked.
- **NOT-FOUND**, searched for and not located; the searched scope is stated.

---

## TL;DR

The strongest finding is not about layout at all. **Note quality gates whether
reviewing notes helps: reviewing poor notes (g = 0.10) performed _worse_ than not
reviewing at all (g = 0.33), while reviewing notes taken with strategy
instruction reached g = 0.88** (Jin & Webb). More review is bad advice applied to
bad notes, which is the entire justification for a note-conversion skill.

Beyond that: capture is cheap and review is where the effect lives; the two
techniques rated High utility by Dunlosky et al. are practice testing and
distributed practice, both of which are properties of _how a note is re-entered_
rather than how it looks; handwriting versus typing is null (g = −0.008); and the
best-supported design move is to **supply a complete structure with the answers
withheld**, because provided scaffolds beat advice while generation beats
reading.

---

## Working positions, resolved

Two competing explanations for what makes notes work:

**P1, Format primacy:** the layout (Cornell, matrix, concept map) is what drives
retention. **Verdict: LOW confidence, largely rejected.** Where layout effects
exist they are small and inconsistent, and no study cleanly separates one named
layout from another (details under Is Cornell special).

**P2, Process primacy:** what matters is generative processing and whether the
note supports later retrieval. **Verdict: HIGH confidence, adopted as the
backbone.** Converging support from the Dunlosky utility ratings, the testing
effect meta-analyses, the generation effect (d = 0.40, 445 effects, N = 17,711),
Kobayashi’s encoding-versus-review decomposition, and Jin & Webb’s quality
moderator.

The refinement neither position anticipated: **format matters instrumentally, via
one specific mechanism, whether the layout creates a channel that can be covered
so the content must be recalled.** The 2025 RCT’s own reading is that the
retention benefit tracked “having a designated second channel (cue column or
elaboration column), not the Cornell layout specifically.” That is why this skill
treats the cue column as the load-bearing element and the rest of any named
system as convention.

---

## The evidence, by question

### Does taking notes help? Less than you’d think. Reviewing them helps more.

| Finding                                     | Effect        | Source               | Confidence |
| ------------------------------------------- | ------------- | -------------------- | ---------- |
| Note-taking alone (encoding only)           | d ≈ 0.22      | Kobayashi 2005       | SECONDHAND |
| One-shot procedural note-taking instruction | d = 0.02      | Kobayashi 2006 (JPR) | VERIFIED   |
| Multi-week note-taking instruction          | g = 0.54      | Reed 2016            | VERIFIED   |
| Note-taking **plus review**                 | “substantial” | Kobayashi 2006 (EP)  | VERIFIED   |
| Review **with** strategy instruction        | g = 0.88      | Jin & Webb           | VERIFIED   |
| **Review without instruction (poor notes)** | **g = 0.10**  | Jin & Webb           | VERIFIED   |
| **Not reviewing at all**                    | **g = 0.33**  | Jin & Webb           | VERIFIED   |

**Read that table with two caveats, both material.** First, the Jin & Webb rows
come from a meta-analysis of **second-language acquisition** (28 effect sizes,
21 studies, N = 1,992, overall g = 0.56 [0.24, 0.88]). Carrying the finding over
to general L1 study notes is an inference, not a demonstrated result, and the
same paper contains a moderator (linear notes g = 1.04 beating generative notes
g = 0.75) that is likely an artifact of language-form outcomes
and should not carry over to conceptual notes. Take the quality-gating result; don’t take the
whole paper uncritically. Second, no meta-analysis isolating **review vs. no
review** as a clean contrast appears to exist, Kobayashi 2006 (EP) bundles
capture and review together, and Jin & Webb treat review as a moderator inside an
L2 corpus. The review-dominates-encoding claim is well-supported directionally
and weakly supported quantitatively.

Note also that there are **three** Kobayashi syntheses, not two, and the two
issue-dated 2006 papers reach opposite-signed conclusions about interventions:
_Educational Psychology_ (k = 33) found the intervention advantage “modest but
significantly greater than zero,” while _Japanese Psychological Research_
(k = 17, 73 effect sizes) found d = 0.02, essentially nil. The likely
reconciliation is that the EP contrast included review and the JPR one did not.
The practical reading is that **procedural instruction alone does nothing;
handing over an artifact does something.**

Kiewra’s framework decomposes notes into three functions, encoding (take, don’t
review), encoding plus storage (take and review), and external storage (review
someone else’s). Henk & Stahl: the act of taking notes “does little,” while
reviewing them “clearly results in superior recall.”

**Implication:** design the note backwards from the review session. A note is a
retrieval instrument, not a transcript.

### Does the medium matter? No.

| Finding                                                                                                       | Effect                                                                                  | Source                           | Confidence |
| ------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------- | -------------------------------- | ---------- |
| Longhand vs. laptop, best-specified meta-analysis (77 effect sizes, multilevel + RVE, distraction-controlled) | **g = −0.008, 95% CI [−0.18, 0.16]**                                                    | Voyer 2022                       | VERIFIED   |
| Longhand advantage, alternative meta-analysis                                                                 | g = 0.144 [0.023, 0.265]                                                                | Lau 2022                         | VERIFIED   |
| Longhand advantage                                                                                            | g = 0.248                                                                               | Flanigan 2024                    | VERIFIED   |
| Direct replication + extension of Mueller & Oppenheimer                                                       | No consistent differences between any groups, including vs. a no-notes control          | Morehead, Dunlosky & Rawson 2019 | VERIFIED   |
| 80-author direct replication in the original journal                                                          | “results do not support the idea that longhand note taking improves immediate learning” | Urry et al. 2021                 | VERIFIED   |

Mueller & Oppenheimer (2014) is the most-cited claim in popular note-taking
advice and it did not hold. Within the original paper, Study 3 found no main
effect of medium, and without review the laptop condition numerically outscored
longhand. The headline ηp² values of .66 and .75 are artifacts of denominator
df of 4.09 and 6.60, not between-subject effect sizes. A corrigendum exists
(2018).

**Implication:** spend zero of a learner’s attention on handwriting versus
typing. Spend it on structure and distraction control.

### Does writing in your own words help? Yes, but cite the right thing.

The generation effect is solid: **d = 0.40, 95% CI [0.38, 0.42], 445 effects,
N = 17,711** (Bertsch et al. 2007). Bretzing & Kulhavy (1979) ordered
summary/paraphrase above verbatim with medium held constant.

But the specific claim that _verbatim overlap measurably hurts you_ is weaker
than commonly retold — that correlation “was not robust” in Urry et al.'s
replication, and failed to predict performance in Mueller & Oppenheimer’s own
Study 3 for participants who didn’t study their notes (β = 0.13, ns).

There’s also a genuine counter-current. Bui, Myerson & Hale (2012) found
instructed transcription produced the **best** immediate recall and better
delayed recall than organized notes when participants could study them. Flanigan
et al. (2023) found note _completeness_ predicted achievement, with revisers
gaining by **adding** ideas.

**Implication, and it’s a real refinement:** capture completely, then restructure.
A conversion pass should be additive and reorganizing, supplying missing
relationships, not primarily reductive. Cut redundancy and verbatim bloat, but
don’t mistake brevity for quality. Meanwhile Flanigan 2024 found typing produces
much more text (g = 0.919) with slightly worse achievement, so raw volume is an
anti-signal. Selection and compression operate on _redundancy_; addition operates
on _missing connective tissue_.

### What should be on the page to make re-reading work?

**Dunlosky et al. (2013), Table 4:**

| Technique                     | Utility                                       |
| ----------------------------- | --------------------------------------------- |
| **Practice testing**          | **High**                                      |
| **Distributed practice**      | **High**                                      |
| Elaborative interrogation     | Moderate                                      |
| Self-explanation              | Moderate                                      |
| Interleaved practice          | Moderate                                      |
| Summarization                 | Low                                           |
| Highlighting                  | Low (two **N**, largely ineffective, ratings) |
| The keyword mnemonic          | Low                                           |
| Imagery use for text learning | Low                                           |
| Rereading                     | Low                                           |

Ratings are qualitative author judgments, not pooled statistics. Low ≠ harmful;
it means benefits don’t generalize. The monograph is now 13 years old and
interleaving in particular has been researched substantially since.

Supporting numbers on retrieval practice:

| Finding                                                  | Effect               | Source                |
| -------------------------------------------------------- | -------------------- | --------------------- |
| Recall tests produce larger benefits than recognition    | ,                    | Rowland 2014          |
| Testing benefit at intervals beyond a day                | g = 0.69             | Rowland 2014          |
| Practice testing, same-day vs. 1–6 day delay             | +0.56 vs. **+0.82**  | Adesope 2017          |
| Retrieval practice vs. concept mapping                   | d = 1.50, 1.07, 1.01 | Karpicke & Blunt 2011 |
| Feedback vs. no feedback                                 | d = 0.57             | Agarwal et al.        |
| Pretesting beat posttesting across formats and intervals | N = 1,573            | Pan & Sana            |
| Self-explanation                                         | g = 0.55             | Bisra et al. 2018     |
| Interleaving, mathematics                                | g = 0.34             | Brunmair              |

**Embedded questions specifically**, the closest direct evidence, since that’s
what this skill produces. Hamaker’s (1986) meta-analytic review of adjunct
questions found questions strongly benefit the material they ask about, benefit
related material more weakly, and, critically, **factual questions negatively
affect retention of unrelated material** when study time is controlled.
Higher-order questions showed a broader facilitative effect, improving repeated,
related, _and_ unrelated higher-order performance. Effect sizes were moderated by
question density and format, but **not** by the distance between a question and
its relevant text, and **not** by whether learners could consult the text while
answering.

**Implication:** write higher-order prompts, cover the whole note (unquestioned
material is unprotected and can suffer), keep answers on the page but hidden, and
don’t worry about question adjacency. Open-book prompts remain legitimate
retrieval.

### Do visual formats help?

| Finding                                                        | Effect                             | Source                      |
| -------------------------------------------------------------- | ---------------------------------- | --------------------------- |
| Concept maps, overall (67 effect sizes, 55 studies, N = 5,818) | Small to large, high heterogeneity | Nesbit & Adesope 2006       |
| **Constructing** concept maps                                  | g = 0.72                           | Schroeder et al. 2018       |
| **Studying provided** concept maps                             | g = 0.43                           | Schroeder et al. 2018       |
| Instructor-provided graphic organizers, memory                 | g+ = 0.70                          | Ponce et al. 2025           |
| Instructor-provided graphic organizers, comprehension          | g+ = 0.53                          | Ponce et al. 2025           |
| Learner-generated organizers, memory                           | g+ = 0.59                          | Ponce et al. 2025           |
| Integrating text with its diagram                              | g = 0.63 (58 comparisons)          | Schroeder & Cenkci 2018     |
| Signaling structure                                            | d = 0.38 (44 effect sizes)         | Alpizar et al. 2020         |
| Adding interesting-but-irrelevant material                     | Hinders learning                   | Sundararajan & Adesope 2020 |

Note the correction to a common intuition: **provided visuals work well.** The
provided-organizer memory figure (0.70) actually _exceeds_ the learner-generated
one (0.59). “You must build it yourself or it doesn’t count” is not supported —
construction is a real but bounded advantage, not a precondition. This is what
licenses a skill that generates organizers for people.

On matrices, Kauffman & Kiewra dismantled the format to find the active
ingredient: signaling and extraction alone “was not helpful”; the benefit came
from **localization**, placing related information in both topical and
categorical adjacency. Their Experiment 2 found a matrix with arbitrarily ordered
topics underperforms the same content in a natural order. Row sequence is a
design decision, not a formatting detail.

**The Karpicke–Blunt reframe.** Retrieval practice beat concept mapping decisively
— winning even when the final test _was_ building a map. Mintzes, Cañas & Coffey
published a Comment disputing the design; Karpicke & Blunt responded. The
reconciliation both sides point toward: students in that study mapped **while
viewing the text**, and the authors state that mapping from memory “would involve
practicing retrieval of knowledge.” So the design move is to emit organizers with
cells to be filled **closed-book**, which converts a well-evidenced visual format
into a well-evidenced study activity instead of setting them against each other.

### Is Cornell special?

Honestly: not very, and the popular confidence outruns the evidence.

- **2025 four-arm RCT** (N = 134, Cornell / parallel two-column / digital /
  sentence control, retention test 4 weeks post-intervention): group main effect
  significant (η²p = 0.116) but the **time × group interaction was
  non-significant** (F(3,129) = 1.82, p = .146). Zero significant pairwise
  contrasts at post-test; at retention the only significant contrast was Cornell >
  Sentence, with **Cornell vs. Parallel non-significant**. The authors’ own
  reading: the benefit tracks having a second channel, not the Cornell layout.
  Caveats are serious — random assignment claimed in methods but “non-random
  purposive homogeneous sampling” conceded in limitations, no a priori power
  analysis, no note-quality coding.
- **Evans & Shively 2019** (N = 101, eighth grade): a direct null. Any notes beat
  no notes; “no significant differences were found between the note-taking
  groups.” Contaminated in the null-favoring direction, since all four groups
  received Cornell instruction.
- **Seo 2025** (N = 77, Korean EFL): the strongest pro-Cornell result, time ×
  group interaction F = 6.271, partial η² = .077, but not randomized, **no
  delayed retention test**, and the researcher was also the instructor and
  textbook author.

**Implication:** use the cue column because covering it forces retrieval. Don’t
claim the branded package is validated, and don’t spend effort on the summary
strip on the belief that it’s doing measurable work.

### How should review be scheduled?

Spacing is one of only two High-utility techniques. Cepeda et al. (2006)
established that the optimal gap scales with the retention interval; Cepeda et
al. (2008) quantified it at roughly 20–40% of a one-week retention interval and
5–10% of a one-year interval. Over-spacing also hurts, this is an optimum, not a
maximum. Jin & Webb found the number of note-taking sessions correlated with
outcome (r = 0.51, p < .001) while total instruction time did not (r = 0.21, ns).

**Implication:** a note should carry a first-review date, and be formatted for
repeated short re-entry rather than one long pass.

---

## The metacognitive trap

Every study here that measured learners’ judgments found the same inversion:

- Roediger & Karpicke: the restudy group was **more confident** and recalled
  **42% vs. 56%**.
- Karpicke & Roediger: students predicted ~50% regardless of an actual spread of
  80% vs. 33%.
- Karpicke & Blunt: **75% predicted the wrong winner**; 84% were individually
  better off with retrieval practice.
- Fowler & Barker: amount highlighted correlated **negatively** with performance
  (r = −.29, ns at n = 19).

Bjork’s storage-strength / retrieval-strength distinction explains it: fluency
raises retrieval strength without raising storage strength, so material that
feels known is not thereby known.

**Implication, and it’s the most counterintuitive one in this document:** “does
re-reading this note feel productive?” is an actively misleading quality signal.
A note that’s pleasant to skim is exhibiting the failure mode. Learners cannot be
trusted to self-select format by subjective feel, which is an argument for
building retrieval into the artifact rather than relying on intentions.

---

## Where popular advice outruns the evidence

- **Highlighting**, Low utility, and the only technique receiving **N**
  (largely ineffective) ratings, of which it receives two. Fowler & Barker found
  the benefit to highlighted text is “accompanied by a small cost on test
  questions probing information that had not been highlighted.” Highlighting
  redistributes attention rather than adding any, structurally the same failure
  mode as factual-only adjunct questions.
- **Rereading**, Low utility. Most of the benefit accrues from the second
  reading, and it is “consistently shown to be an inferior technique” against
  elaborative interrogation, self-explanation, and practice testing. Not useless;
  the indictment is opportunity cost.
- **Summarization**, Low utility, and this one is easy to overstate in the other
  direction. It’s _training-gated and dominated_: better than rereading, about
  equal to note-taking, worse than generating explanations or self-questioning.
  Trained summarizers do benefit.
- **Learning styles**, Pashler et al. found virtually no evidence for the
  meshing hypothesis, with several adequately designed studies flatly
  contradicting it. Never choose note format from a learner-type label.
- **Zettelkasten and PKM systems**, **NOT-FOUND**, scoped carefully. Searched:
  OpenAlex, ERIC, PubMed. **Not searched: Google Scholar** (blocked), Scopus, Web
  of Science, PsycINFO direct, ProQuest Dissertations, PsyArXiv, EdArXiv. One
  study was located that bundled Zettelkasten _with_ a spaced-repetition system
  and reported better scores, but the design cannot separate the High-utility
  ingredient (distributed practice) from the untested one, reports no N or effect
  size, and partly relies on self-reported metacognitive awareness. This is not
  evidence that Zettelkasten doesn’t work; it is a statement that the confident
  claims made for it outrun what has been tested, within the scope searched.

---

## Red team: where this synthesis could be wrong

- **The literature’s populations aren’t the likely user.** Every moderator
  touching academic level ran the same direction: younger and lower-proficiency
  learners gain most, university students least (Jin & Webb: university g = 0.33
  vs. language institute g = 1.13). An adult professional converting research
  notes should expect materially smaller gains than the headline effect sizes
  imply.
- **Retrieval-practice effects are weaker on transfer than on recall.** Pan &
  Rickard (d = 0.40, N = 10,382) found that after publication-bias correction
  there was “no positive transfer when none of the moderators are present.” If
  the goal is flexible understanding rather than recall, the case is softer than
  this document’s confident tone suggests.
- **Search coverage was incomplete and biased.** Google Scholar was never
  searched. Grey literature and preprints are underrepresented. Absence claims
  are correspondingly weak.
- **Several format studies are small, unblinded, or allegiance-affected.** The
  Cornell literature in particular is thin, and the strongest pro-Cornell study
  had the researcher as instructor and textbook author.
- **Dunlosky’s ratings are 13 years old and qualitative.** They’re author
  judgments, not pooled effect sizes, and the field has moved since, interleaving
  most notably.
- **The strongest claim here rests substantially on one study, in the wrong
  population.** The Jin & Webb quality-moderation result is load-bearing for this
  skill’s premise, comes from second-language acquisition rather than general
  study, and would benefit from independent replication. Best available evidence,
  not settled fact.
- **There is a publication-bias signal, and it points the same way twice.**
  Kobayashi found publication _source_ moderated effects in both the 2005 and the
  2006 (JPR) meta-analyses, with journal articles showing larger effects than
  dissertations and ERIC reports. The true effects across this literature are
  plausibly smaller than the pooled estimates quoted above. Most entries here
  report no funnel plot or trim-and-fill at all.
- **No synthesis-level evidence compares named note formats against each other.**
  Searches of ERIC and OpenAlex found no meta-analysis pooling Cornell vs. outline
  vs. matrix vs. mapping in one model. Reed 2016 breaks its corpus down by type
  (guided notes 7 studies, split-page 2, self-restructured 1) but k that small
  supports no format-vs-format comparison. **Any specific “use format X over
  format Y” recommendation in this skill rests on individual studies, not on
  synthesis.** This is the largest structural gap in the evidence base and the
  main reason the skill treats format selection as content-fit reasoning rather
  than as a ranking.
- **Tight confidence intervals here hide wide heterogeneity.** Reed 2016’s
  weighted g = 0.54 [0.47, 0.62] looks precise, but its individual effect sizes
  ranged from −0.35 to 2.11. Nesbit & Adesope reported significant heterogeneity
  in most subsets. Pooled means are poor summaries of these corpora.
- **A more rigorous re-analysis lands notably more sober.** Norouzian’s (2025)
  multivariate multilevel re-analysis of the note-taking corpus reports only “at
  least a 63% likelihood for note-taking treatments to produce a meaningfully
  positive benefit.” Expected returns are modest and uncertain, which argues for
  cheap, low-friction format choices over elaborate ones.

**Overall confidence: MEDIUM-HIGH** for the process-over-format conclusion, which
has convergent support across independent literatures. **MEDIUM** for the
specific format recommendations. **LOW** for anything about named systems.
