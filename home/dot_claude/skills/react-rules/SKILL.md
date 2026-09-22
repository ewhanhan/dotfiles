---
name: react-rules
description: >
  The Rules of React — purity, idempotence, and where side effects may run.
  Covers non-idempotent calls in render (`new Date()`, `Math.random()`),
  mutating props or state directly, mutating hook arguments or return values,
  mutating a value after passing it to JSX, local vs non-local mutation,
  calling component functions directly instead of via JSX, higher-order hooks
  or hooks passed as values, and the two Rules of Hooks (top level only,
  React functions only). Triggers when reviewing a component for correctness,
  diagnosing stale or duplicated render output, hitting a `react-hooks` or
  React Compiler lint error, writing a custom hook, deciding whether code
  belongs in render, or touching anything created outside the component.
  Also triggers when behavior changes under StrictMode double-rendering.
  Does NOT trigger for Effect mechanics and dependency arrays (use
  react-escape-hatches), state shape and sharing (use react-state-management),
  or memoization and performance (use react-performance-best-practices).
---

# The Rules of React

React assumes components and hooks are pure. That assumption lets it pause,
resume, re-run, or skip rendering. Break it and you get bugs React cannot
warn you about.

Files under `references/` are verbatim React documentation excerpts. Read the
one matching the situation.

## What "pure" means

| Property                      | Meaning                                                                                             |
| ----------------------------- | --------------------------------------------------------------------------------------------------- |
| **Idempotent**                | Same inputs, same output. Inputs are props, state, and context for components; arguments for hooks. |
| **No side effects in render** | Anything observable beyond the return value runs in an event handler or Effect.                     |
| **No non-local mutation**     | Render never modifies a value it did not create.                                                    |

## What counts as render

Top-level code in a component or hook body runs during render. Event handlers
and `useEffect` callbacks do not.

```js
function Dropdown() {
  const selectedItems = new Set(); // render
  const onSelect = item => {
    selectedItems.add(item); // user interaction
  };
  useEffect(() => {
    logForAnalytics(selectedItems); // after render
  }, [selectedItems]);
}
```

Read [components and hooks must be pure](references/components-and-hooks-must-be-pure.md)
for the render / commit / effect phase breakdown.

## The five purity rules

### 1. Components and hooks must be idempotent

`new Date()` and `Math.random()` return a different value each call. In
render, the display freezes at whatever the first render produced.

```js
function Clock() {
  const time = new Date(); // 🔴 different result every call
  return <span>{time.toLocaleString()}</span>;
}
```

Move the call into a state initializer plus an Effect — or an event handler,
if it only changes on interaction.

### 2. Side effects must run outside render

Event handlers first. Effects as a last resort. Two mutations are still fine:

- **Local mutation — fine.** Pushing into an array you created this render is
  not a side effect. It is recreated each render, so output stays the same.
- **Lazy initialization — fine.** `SuperCalculator.initializeIfNotReady()`
  passes if it does not affect other components.
- **Non-local mutation — not fine.** An array declared outside the component
  accumulates across renders, duplicating output. Writing `document.title` in
  render changes the screen just because React called your function.

### 3. Props and state are immutable

Props and state are snapshots. Assigning directly gives inconsistent output —
and for state, no re-render.

```js
item.url = new Url(item.url, base); // 🔴 mutating a prop
count = count + 1; // 🔴 mutating state; no re-render
```

Copy the prop. Use the `useState` setter.

### 4. Hook arguments and return values are immutable

Treat any value passed to a hook as frozen. Hooks are black boxes that may
have memoized on it:

```js
style = useIconStyle(icon); // memoized on `icon`
icon.enabled = false; // 🔴 memo key unchanged
style = useIconStyle(icon); // stale result returned
```

Replace the object instead of mutating it. Same for hook return values.

### 5. Values are immutable after being passed to JSX

React may evaluate JSX before the component finishes rendering. A value
mutated after it reaches JSX may never hit the screen.

```js
const header = <Header styles={styles} />;
styles.size = 'small'; // 🔴 already used above
const footer = <Footer styles={styles} />;
```

Build a second object.

## Calling components and hooks

Read [React calls components and hooks](references/react-calls-components-and-hooks.md)
for the reasoning.

- **Never call a component function directly.** `<Article />`, not
  `{Article()}`. Direct calls detach it from reconciliation, local state, and
  DevTools, and invite Rules of Hooks violations.
- **Never pass a hook as a value.** No `<Button useData={useData} />`, no
  `withLogging(useData)`. Inline the call where it is needed. Passing hooks
  blocks React's automatic optimization and destroys local reasoning.

## Rules of Hooks

Read [Rules of Hooks](references/rules-of-hooks.md) for every violation with
examples.

**Only call hooks at the top level.** Not in loops, conditions, nested
functions, event handlers, class components, callbacks passed to `useMemo` /
`useReducer` / `useEffect`, `try`/`catch`/`finally`, or after a conditional
`return`.

**Only call hooks from React functions.** Function components and custom
hooks only.

`eslint-plugin-react-hooks` catches both.

## What tooling catches

React Compiler lint flags these statically: mutating props, state, hook
arguments, or values already in JSX; calling a component directly;
higher-order hooks; hooks as props. An error on one of those lines marks a
real violation — fix the mutation, do not silence it.

Rules 1 and 2 are not statically detectable. They need review.

## Prerequisite

[Keeping components pure](references/keeping-components-pure.md) — the Learn
chapter these rules build on. Read it to explain the why, not to apply the
rules.
