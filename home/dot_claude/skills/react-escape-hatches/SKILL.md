---
name: react-escape-hatches
description: >
  React escape hatches — refs (useRef), Effects (useEffect), and custom hooks
  for stepping outside React's normal data flow. Covers refs vs state, DOM
  access for focus/scroll/measure, syncing with external systems (WebSocket,
  timers, third-party widgets), avoiding Effects when state derivation or an
  event handler would do, the dependency array, fixing infinite loops,
  separating non-reactive code with `useEffectEvent`, and extracting reusable
  stateful logic into custom hooks. Triggers when writing or debugging
  `useEffect`, getting `exhaustive-deps` lint warnings, hitting infinite
  re-render loops, Effects firing twice in dev (StrictMode), needing a mutable
  value that doesn't trigger re-renders, accessing a DOM node, reading the
  latest prop or state inside an Effect without making it reactive,
  refactoring repeated `useState`+`useEffect` into a custom hook, deriving
  state in an Effect, or resetting state on prop change with an Effect (often
  a smell). Complementary to react-resilient-components — that skill is the
  high-level resilience principles, this one is the deep-dive on Effect and
  ref mechanics. Does NOT trigger for state shape and sharing across
  components (use react-state-management) or performance/memoization (use
  react-performance-best-practices).
---

# React Escape Hatches

Use this skill when a component needs to step outside React's normal data flow — to remember a value without re-rendering, reach into the DOM, synchronize with an external system, or share stateful logic across components. The files under `references/` are excerpts from the React documentation, kept verbatim — read the one matching the situation rather than skimming all of them.

## Before reaching for an escape hatch

Most application logic should not need refs, Effects, or custom hooks. They are explicit "step outside React" tools. The most common mistake covered in this chapter is reaching for `useEffect` when plain rendering, an event handler, or derived state would do — Effects that only adjust state based on other state are usually the wrong pattern. When in doubt, start with the "you might not need an Effect" check before writing one.

## Refs for values that shouldn't trigger re-renders

`useRef` gives a mutable `.current` that survives re-renders without causing them. Reading or writing a ref during render is unsafe (it breaks purity); confine ref reads/writes to event handlers and Effects.

Read [referencing values with refs](references/referencing-values-with-refs.md) when:

- Need a value that persists across renders but should never trigger one (timer IDs, previous values, mutable counters)
- Choosing between `useState` and `useRef` for a piece of data
- Tempted to read or mutate `ref.current` during render

## Refs for DOM access (focus, scroll, measure)

When a browser API needs an actual DOM node — to focus it, scroll to it, measure it, or hand it to a non-React widget — pass a ref via the `ref` JSX attribute.

Read [manipulating the DOM with refs](references/manipulating-the-dom-with-refs.md) when:

- Calling `.focus()`, `.scrollIntoView()`, `.getBoundingClientRect()`, or similar
- Integrating a non-React widget that needs a node
- Accessing a child component's DOM node (and considering forwarding refs)
- Wondering whether it's safe to mutate the DOM React is managing (usually: no)

## You might not need an Effect

The chapter's most-cited file. Effects are for synchronizing with external systems, not for shuffling React data around. Common anti-patterns covered:

- Deriving state from props/state in an Effect → compute it during render (use `useMemo` if expensive)
- Resetting state when a prop changes via an Effect → use `key={id}` instead
- Adjusting state when a prop changes → adjust during render or with a key
- Handling user events in an Effect → put the logic in the event handler
- Caching expensive calculations in state via an Effect → `useMemo`
- Notifying parents in an Effect → lift the event up so the parent owns it
- Subscribing to a parent's state via an Effect → lift state up
- Initializing the application inside a top-level component's Effect → run it once at module load

Read [you might not need an Effect](references/you-might-not-need-an-effect.md) when:

- Writing an Effect whose body only calls `setState`
- Trying to keep two state variables in sync
- Using an Effect to react to a prop change
- Reviewing existing code with Effects that look suspicious

## Synchronizing with external systems (when you do need an Effect)

When a component must connect to something React doesn't manage — a server, timer, browser API, third-party widget — `useEffect` is the right tool. Effects always need to consider three things: the body (start synchronizing), the cleanup (stop synchronizing), and the dependency array (when to re-synchronize).

Read [synchronizing with Effects](references/synchronizing-with-effects.md) when:

- Setting up a subscription, WebSocket, timer, or animation
- Integrating a non-React library that has start/stop semantics
- An Effect runs twice in development and feels like a bug (StrictMode is checking that cleanup is correct)
- Writing the cleanup function

## Effect lifecycle and reactive values

An Effect doesn't have "mount" and "unmount" — it has "start synchronizing" and "stop synchronizing", and React runs that cycle whenever a reactive value (prop, state, or value derived from them) in the dependency array changes. The right way to think about an Effect's deps is: every reactive value the body reads must be listed, and the cycle re-runs whenever any of them changes.

Read [lifecycle of reactive Effects](references/lifecycle-of-reactive-effects.md) when:

- Confused about why an Effect re-runs (or doesn't)
- Empty dependency array (`[]`) feels wrong but the linter accepts it
- An Effect should re-run on roomId change but not on message change
- Building intuition for "what counts as reactive"

## Separating non-reactive code from reactive Effects

Sometimes the Effect _body_ needs to read a value without that value triggering a re-sync. The escape hatch for this is `useEffectEvent` — it lets you read the latest prop/state inside an Effect without listing it as a dependency.

Read [separating events from Effects](references/separating-events-from-effects.md) when:

- Want an Effect that re-runs on roomId change but reads the latest theme without re-running
- An analytics or notification call inside an Effect should see the latest props but not cause re-syncs
- Tempted to suppress the linter to omit a dependency

## Removing Effect dependencies / fixing infinite loops

When an Effect re-runs too often or loops infinitely, the deps list usually isn't the bug — the code that creates them is. Object and function deps that get recreated every render are the most common cause. Fixes: move them inside the Effect, hoist them out of the component, memoize them, or break the dependency by extracting an Effect Event.

Read [removing Effect dependencies](references/removing-effect-dependencies.md) when:

- An Effect runs every render (infinite loop or near-infinite)
- The linter wants an object or function dep that changes every render
- Tempted to disable the `exhaustive-deps` lint rule
- The dep array has too many entries and the Effect feels brittle

## Reusing stateful logic with custom hooks

When two components both need the same `useState`+`useEffect` pattern (online status, fetched data, animation, form field), extract it into a custom hook. Custom hooks are the React way of sharing stateful logic — there is no other officially supported mechanism for this.

Read [reusing logic with custom Hooks](references/reusing-logic-with-custom-hooks.md) when:

- Two components have similar `useState`+`useEffect` blocks
- A component's body mixes too many concerns and could be decomposed
- Building a small reusable abstraction over a browser API
- Wondering whether something should be a hook, a regular function, or a component

## Chapter overview

[The index](references/index.md) — table of contents for the React docs section.
[Escape Hatches](references/escape-hatches.md) — chapter overview; prefer the section-specific files above for depth.
