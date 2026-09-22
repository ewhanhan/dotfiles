---
name: react-state-management
description: >
  React state management — choosing state shape, lifting state up to share
  between components, when to reach for useReducer over useState, eliminating
  prop drilling with Context, preserving and resetting state via keys, and
  modeling UI as a state machine rather than imperative DOM commands. Triggers
  when designing component state structure, deciding between one
  `useState({x,y})` and multiple `useState` calls, sharing state across
  siblings, refactoring scattered setState calls into a reducer, resetting
  state when an item ID changes, modeling loading/error/success flows, or
  removing prop drilling with Context. Does NOT trigger for re-render
  correctness or stale-closure/stale-prop bugs (use react-resilient-components)
  or performance/memoization (use react-performance-best-practices).
---

# React State Management

Use this skill when designing or refactoring how React state is structured and shared across components. The files under `references/` are excerpts from the React documentation, kept verbatim — read the one matching the situation rather than skimming all of them. Each section below names the situations that warrant pulling up that reference.

The patterns compose. Non-trivial screens usually mix several: a state machine inside a component, lifted state across siblings, a reducer for the trickiest update logic, and context to expose state where it is needed.

## Modeling UI as state, not commands

Enumerate the visual states (e.g., `typing | submitting | success | error`) and drive rendering off a single `status` value. Stacking booleans (`isLoading`, `isError`, `isSuccess`) creates impossible combinations and bugs.

Read [reacting to input with state](references/reacting-to-input-with-state.md) when:

- Translating a design or spec into a stateful component
- Existing code reads imperatively (`disable(button)`, `show(spinner)`, `hide(error)`)
- A bug stems from two flags being true at the same time

## Structuring state well

Five guiding principles: **group related state**, **avoid contradictions**, **avoid redundant state** (do not store what is derivable from props or other state), **avoid duplication**, **avoid deep nesting**. The goal is to make state easy to update without introducing mistakes.

Read [choosing the state structure](references/choosing-the-state-structure.md) when:

- Deciding between `useState({x, y})` and two separate `useState` calls
- A bug stems from two state values that should stay in sync drifting apart
- State has booleans that can never be true together (`isSending` + `isSent`)
- State holds something derivable from props or other state
- Deeply nested objects make immutable updates painful

## Sharing state between components ("lift state up")

To coordinate two components, remove their local state, hold it in their closest common parent, and pass it down via props. This is the most common cross-component refactor in React, and the basis of the controlled/uncontrolled distinction in component APIs.

Read [sharing state between components](references/sharing-state-between-components.md) when:

- Two siblings need to coordinate (accordion with one panel open at a time, linked filters, a wizard)
- Designing a component API — controlled (parent owns state) vs. uncontrolled (component owns local state)
- Local state in a child needs to be observed or written by a sibling

## Preserving or resetting state

State is tied to a position in the render tree, not to the JSX tag. The same component at the same position keeps state across re-renders; a different component type at that position, or a different `key`, resets it.

Read [preserving and resetting state](references/preserving-and-resetting-state.md) when:

- A form keeps stale data when switching between items — usually fixed by `key={id}`
- A conditional like `cond ? <Form/> : <Form/>` preserves state where a reset was wanted
- Two visually different components at the same position unexpectedly share state
- Need to force-reset a subtree when a prop changes

## Consolidating scattered state logic with useReducer

When several event handlers all manipulate the same state in different ways, extract the update logic into a reducer. Handlers dispatch named actions; the reducer holds all transitions in one place.

Read [extracting state logic into a reducer](references/extracting-state-logic-into-a-reducer.md) when:

- A component has 3+ event handlers that all call `setSomething`
- State update logic is spread out and hard to reason about as a whole
- Migrating `useState` to `useReducer`
- Want named, testable state transitions instead of ad-hoc setter calls

## Avoiding prop drilling with Context

Context lets a parent expose a value to its entire subtree, so intermediate components don't have to forward props they never read.

Read [passing data deeply with context](references/passing-data-deeply-with-context.md) when:

- A prop is threaded through 3+ intermediate components that don't read it
- Many disparate components in a subtree need the same value (theme, locale, current user)
- Considering whether a third-party state library is needed — Context may be enough

## Combining reducer and context for screen-wide state

When state managed by a reducer needs to be readable and dispatchable from anywhere in a subtree, expose both `state` and `dispatch` through context. This keeps update logic centralized while removing prop drilling.

Read [scaling up with reducer and context](references/scaling-up-with-reducer-and-context.md) when:

- A `useReducer` at the top of a screen needs to be reached by deep descendants without prop drilling
- Setting up structure for a screen with rich shared state (kanban, chat, editor)
- Refactoring a "value + setter" context pair into a "state + dispatch" pattern

## Chapter overview

[The index](references/index.md) — table of contents for the React docs section.
[Managing State](references/managing-state.md) — chapter overview; prefer the section-specific files above for depth.
