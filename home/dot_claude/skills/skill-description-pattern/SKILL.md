---
name: skill-description-pattern
description: >-
  INVOKE THIS SKILL when writing a new skill's frontmatter description,
  naming a skill, or fixing a skill that triggers on the wrong queries.
  Covers the TRIGGER + SCOPE sentence structure, "when <condition>"
  subject framing, or-enumerated triggers, and concrete API/class scope
  lists.
---

# Skill description pattern

The `description` field is the only signal a dispatcher sees when
deciding whether to invoke a skill. Write it as two sentences with two
distinct jobs: sentence 1 routes (does this match user intent?),
sentence 2 disambiguates (is this the right skill among similar ones?).

## Sentence 1 — Trigger

`INVOKE THIS SKILL when <condition>.`

- Start with the literal imperative `INVOKE THIS SKILL` — it addresses
  the dispatcher, not the end user.
- Conjunction is always `when`. Not `if`, `whenever`, `during` — these
  read narrower or softer and don't appear in working examples.
- 1–4 alternatives joined by `or`, never `and` — each alone is
  sufficient to trigger; they are not co-requirements. Three is typical.
- Each alternative is verb + concrete object: `remember conversations`,
  not `conversational memory`. `persist state`, not `persistence work`.
  Abstract nouns don't pattern-match against how users actually phrase
  requests.
- Subject framing, pick one:
  - **Framework-as-subject** — `your <Framework> needs [to] X`. Use
    when the framework name is itself the disambiguator (this skill vs.
    a same-topic skill for a different framework).
  - **User-as-subject** — `you need X`. Use when the framework is
    already implied by context.
  - **Gerund list** — `<verb>ing X, <verb>ing Y, or <verb>ing Z`. Use
    when the triggers are tasks, not capabilities.
- `ANY`/`EVERY` emphasis: only for a single trigger that must read as
  broad, not narrow. A deliberate widening move, not decoration —
  reach for it rarely.

## Sentence 2 — Scope

`Covers <X, Y, Z, and W>.`

- Name the concrete surface: APIs, classes, decorators, file types,
  specific patterns. Not a restatement of sentence 1's abstractions.
- Disambiguate near-synonyms with short parentheticals: `StateBackend
(ephemeral)`, `vector stores (Chroma, FAISS, Pinecone)`. This is what
  lets a dispatcher pick between two skills that both mention "state"
  or "memory."
- Opposite job from sentence 1: sentence 1 casts a net over plausible
  intents; sentence 2 narrows to what this skill concretely handles, so
  a query matching the trigger but not the scope can route elsewhere.

## Density, not brevity

The ~200–280 character range in working examples isn't a target to
write toward — it's what falls out when every word is load-bearing.
Don't cut a word to shorten the description if cutting it removes
signal the dispatcher needs. Don't keep a word that isn't a trigger, a
disambiguator, or a named scope item, regardless of length.

Test per word: does removing it make the agent match a query it
shouldn't, or miss one it should catch? If no, cut it. If yes, keep it.

## Example

Bad — abstract, no scope, wrong conjunction:

> Use this if you're working with agent memory or persistence.

Good — TRIGGER + SCOPE, every word doing something:

> INVOKE THIS SKILL when your Deep Agent needs memory, persistence, or
> filesystem access. Covers StateBackend (ephemeral), StoreBackend
> (durable), and FilesystemMiddleware.

## Checklist

- [ ] Sentence 1 starts `INVOKE THIS SKILL when`
- [ ] Conjunction is `when`
- [ ] 1–4 `or`-joined alternatives, not `and`
- [ ] Subject framing matches whether the framework name disambiguates
- [ ] Each trigger is verb + concrete object, not an abstract noun
- [ ] Sentence 2 starts `Covers`
- [ ] Scope list names concrete APIs/classes/patterns
- [ ] Ambiguous scope items carry a disambiguating parenthetical
- [ ] Every word passes the density test above
- [ ] `ANY`/`EVERY` used only to deliberately widen a single trigger

## Reference

[Agent Skills specification § frontmatter](https://agentskills.io/specification#frontmatter)
