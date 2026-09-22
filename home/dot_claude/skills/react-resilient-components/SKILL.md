---
name: react-resilient-components
description: >
  React component resilience patterns — data flow, re-render safety, singleton
  avoidance, and state locality. Triggers when designing component prop/state
  interfaces, deciding between controlled vs uncontrolled components, reviewing
  useEffect dependency arrays, copying props into state, syncing derived state,
  diagnosing stale-prop or stale-closure bugs, or testing component resilience
  to re-renders. Also triggers when reviewing React components for correctness
  issues beyond performance. Does NOT trigger for general React performance
  optimization (use react-performance-best-practices for that).
---

# Writing Resilient Components

Four principles for React components that don't break when props change, parents re-render, or instances multiply. These apply to any unidirectional data flow UI model.

Load [the resilient-components guide](references/writing-resilient-components.md) for full examples and explanations of each principle.

## Principle 1: Don't Stop the Data Flow

Components should reflect changes to props and state in rendering, side effects, and optimizations.

### Rendering

- **Read props directly** — never copy them into state. `useState(prop)` ignores all future updates.
- If copying is intentional, name the prop `initialX` or `defaultX` to signal updates are ignored.
- For expensive derived values, use `useMemo` with the prop in the dependency array — not `useState` + `useEffect` to sync (causes extra re-renders).

### Side Effects

- Every prop and state value used inside `useEffect` must appear in the dependency array.
- The `exhaustive-deps` lint rule catches this automatically. If using React Compiler, it handles dependency tracking — but the lint rule is still recommended without it.
- React docs recommend [using Effects selectively](https://react.dev/learn/you-might-not-need-an-effect) — data fetching is a legitimate use case, but prefer framework-provided mechanisms when available.

### Optimizations

- Prefer `React.memo` with default shallow comparison over custom comparators.
- Custom `React.memo` comparators that skip function props (like `onClick`) will silently ignore updates. This is the most common source of stale-handler bugs.
- With hooks, functions change identity on every render by default — so stale-handler bugs surface immediately (unlike class components where method identity was stable).

**Anti-patterns to flag:**

- `const [x] = useState(prop)` — stale after first render
- `useEffect(() => setState(prop), [prop])` — unnecessary re-render; use `useMemo` or compute inline
- `React.memo(Component, (prev, next) => prev.color === next.color)` — skips `onClick` comparison

## Principle 2: Always Be Ready to Render

A component should work correctly regardless of how often it renders. No timing assumptions.

- **Don't sync props to state via `useEffect`** — this pattern breaks when the parent re-renders more often than expected (e.g., an animated `style` prop triggers the effect).
- Use **fully controlled** (`<Input value={v} onChange={fn} />`) or **fully uncontrolled with key** (`<Input key={id} />`) — not a mix.
- `React.memo` controls _performance_, not _behavior_. If removing `React.memo` breaks a component, the component itself is fragile.
- **Stress test**: React StrictMode double-renders in dev. Use it.

**Anti-pattern to flag:**

```jsx
function TextInput({ value: propValue }) {
  const [value, setValue] = useState('');
  useEffect(() => setValue(propValue), [propValue]); // 🔴 Fragile
}
```

Fix: fully controlled, or fully uncontrolled + key reset.

## Principle 3: No Component Is a Singleton

Even if a component renders once today, design it to survive rendering twice.

- **Don't reset global state in effect mount or cleanup** — mounting a second instance breaks the first.
- Showing/hiding a component tree should never break components outside that tree.
- **Stress test**: Render `<App /><App />` and click around. Does it still work?

**Anti-patterns to flag:**

```jsx
// Cleanup variant — unmounting one instance breaks the other:
useEffect(() => {
  return () => resetForm(); // 🔴
}, [resetForm]);

// Mount variant — mounting a second instance breaks the first:
useEffect(() => {
  resetForm(); // 🔴
}, [resetForm]);
```

## Principle 4: Keep the Local State Isolated

**Litmus test**: "If this component rendered twice, should this interaction reflect in the other copy?"

| Answer | Where state belongs                           | Examples                               |
| ------ | --------------------------------------------- | -------------------------------------- |
| Yes    | External cache/store (Apollo, Redux, Zustand) | Post content, comment list             |
| No     | Local state (`useState`)                      | Which comment is expanded, input value |

Don't hoist UI-specific state (expanded flags, input values, scroll positions) to global stores. Over-rendering becomes much less of an issue when state lives in the right place.

---

## React Compiler Note

[React Compiler](https://react.dev/learn/react-compiler) (stable, compatible with React 17+) auto-memoizes when enabled — making manual `useMemo`, `useCallback`, and `React.memo` less necessary. But it's an opt-in build tool, not a default. Without it, manual memoization remains the recommended pattern. Either way, these four principles apply regardless of whether the Compiler is enabled.
