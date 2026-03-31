# Writing Resilient Components

When people start learning React, they often ask for a style guide. While it's a good idea to have some consistent rules applied across a project, a lot of them are arbitrary — and so React doesn't have a strong opinion about them.

You can use different type systems, prefer function declarations or arrow functions, sort your props in alphabetical order or in an order you find pleasing.

This flexibility allows [integrating React](https://react.dev/learn/add-react-to-an-existing-project) into projects with existing conventions. But it also invites endless debates.

**There _are_ important design principles that every component should strive to follow. But I don't think style guides capture those principles well. We'll talk about style guides first, and then [look at the principles that really _are_ useful](#writing-resilient-components).**

---

## Don't Get Distracted by Imaginary Problems

Before we talk about component design principles, I want to say a few words about style guides. This isn't a popular opinion but someone needs to say it!

In the JavaScript community, there are a few strict opinionated style guides enforced by a linter. My personal observation is that they tend to create more friction than they're worth. I can't count how many times somebody showed me some absolutely valid code and said "React complains about this", but it was their lint config complaining! This leads to three issues:

- People get used to seeing the linter as an **overzealous noisy gatekeeper** rather than a helpful tool. Useful warnings are drowned out by a sea of style nits. As a result, people don't scan the linter messages while debugging, and miss helpful tips. Additionally, people who are less used to writing JavaScript (for example, designers) have a harder time working with the code.

- People don't learn to **differentiate between valid and invalid uses** of a certain pattern. For example, there is a popular rule that forbids calling `setState` inside `useEffect`. But if it was always "bad", React simply wouldn't allow it! There is a legitimate use case for it — e.g. measuring a DOM node layout to position a tooltip. I've seen people "work around" this rule in ways that completely miss the point.

- Eventually, people adopt the "enforcer mindset" and get opinionated about things that **don't bring a meaningful difference** but are easy to scan for in the code. "You used a function declaration, but _our_ project uses arrow functions." Whenever I have a strong feeling about enforcing a rule like this, looking deeper reveals that I invested emotional effort into this rule — and struggle to let it go. It lulls me into a false sense of accomplishment without improving my code.

Am I saying that we should stop linting? Not at all!

**With a good config, a linter is a great tool to catch bugs before they happen.** It's focusing on the _style_ too much that turns it into a distraction.

---

## Marie Kondo Your Lint Config

Here's what I suggest you to do on Monday. Gather your team for half an hour, go through every lint rule enabled in your project's config, and ask yourself: _"Has this rule ever helped us catch a bug?"_ If not, _turn it off._ (You can also start from a clean slate with the default ESLint config from [Vite](https://vitejs.dev/) or [Next.js](https://nextjs.org/docs/app/building-your-application/configuring/eslint) — they ship sensible defaults without opinionated styling rules.)

At the very least, your team should have a process for removing rules that cause friction. Don't assume that whatever you or something somebody else added to your lint config a year ago is a "best practice". Question it and look for answers. Don't let anyone tell you you're not smart enough to pick your lint rules.

**But what about formatting?** Use [Prettier](https://prettier.io/) and forget about the "style nits". You don't need a tool to shout at you for putting an extra space if another tool can fix it for you. Use the linter to find _bugs_, not enforcing the _a e s t h e t i c s_.

Of course, there are aspects of the coding style that aren't directly related to formatting but can still be annoying when inconsistent across the project.

However, many of them are too subtle to catch with a lint rule anyway. This is why it's important to **build trust** between the team members, and to share useful learnings in the form of a wiki page or a short design guide.

Not everything is worth automating! The insights gained from _actually reading_ the rationale in such a guide can be more valuable than following the "rules".

**But if following a strict style guide is a distraction, what's actually important?**

That's the topic of this post.

---

## Writing Resilient Components

No amount of indentation or sorting imports alphabetically can fix a broken design. So instead of focusing on how some code _looks_, I will focus on how it _works_. There's a few component design principles that I find very helpful:

1. **[Don't stop the data flow](#principle-1-dont-stop-the-data-flow)**
2. **[Always be ready to render](#principle-2-always-be-ready-to-render)**
3. **[No component is a singleton](#principle-3-no-component-is-a-singleton)**
4. **[Keep the local state isolated](#principle-4-keep-the-local-state-isolated)**

Even if you don't use React, you'll likely discover the same principles by trial and error for any UI component model with unidirectional data flow.

---

## Principle 1: Don't Stop the Data Flow

### Don't Stop the Data Flow in Rendering

When somebody uses your component, they expect that they can pass different props to it over time, and that the component will reflect those changes:

```jsx
// isOk might be driven by state and can change at any time
<Button color={isOk ? 'blue' : 'red'} />
```

In general, this is how React works by default. If you use a `color` prop inside a `Button` component, you'll see the value provided from above for that render:

```jsx
function Button({ color, children }) {
  return (
    // ✅ `color` is always fresh!
    <button className={'Button-' + color}>{children}</button>
  );
}
```

However, a common mistake when learning React is to copy props into state:

```jsx
function Button({ color, children }) {
  const [localColor] = useState(color); // 🔴 `localColor` is stale!
  return <button className={'Button-' + localColor}>{children}</button>;
}
```

This might seem intuitive — you "initialize" the color once. **However, by copying a prop into state you're ignoring all updates to it.** The `useState` initializer only runs on the first render.

```jsx
// 🔴 No longer works for updates with the above implementation
<Button color={isOk ? 'blue' : 'red'} />
```

In the rare case that this behavior _is_ intentional, make sure to call that prop `initialColor` or `defaultColor` to clarify that changes to it are ignored.

But usually you'll want to **read the props directly in your component** and avoid copying props (or anything computed from the props) into state:

```jsx
function Button({ color, children }) {
  return (
    // ✅ `color` is always fresh!
    <button className={'Button-' + color}>{children}</button>
  );
}
```

---

Computed values are another reason people sometimes attempt to copy props into state. For example, imagine determining the _button text_ color based on an expensive computation with background `color` as an argument:

```jsx
function Button({ color, children }) {
  const [textColor] = useState(
    () => slowlyCalculateTextColor(color), // 🔴 Stale on `color` prop updates
  );
  return (
    <button className={'Button-' + color + ' Button-text-' + textColor}>
      {children}
    </button>
  );
}
```

This component is buggy because it doesn't recalculate `textColor` when the `color` prop changes — `useState` only runs its initializer once.

You might be tempted to add a `useEffect` to sync the derived value when props change:

```jsx
function Button({ color, children }) {
  const [textColor, setTextColor] = useState(() =>
    slowlyCalculateTextColor(color),
  );

  useEffect(() => {
    // 😔 Extra re-render for every color change
    setTextColor(slowlyCalculateTextColor(color));
  }, [color]);

  return (
    <button className={'Button-' + color + ' Button-text-' + textColor}>
      {children}
    </button>
  );
}
```

But this causes an extra re-render after every `color` change. That's not ideal.

Effectively, we want [_memoization_](https://en.wikipedia.org/wiki/Memoization). We have some inputs, and we don't want to recalculate the output unless the inputs change. The `useMemo` Hook gives you exactly that:

```jsx
function Button({ color, children }) {
  const textColor = useMemo(
    () => slowlyCalculateTextColor(color),
    [color], // ✅ Don't recalculate until `color` changes
  );
  return (
    <button className={'Button-' + color + ' Button-text-' + textColor}>
      {children}
    </button>
  );
}
```

That's all the code you need!

> **Note on React Compiler:** [React Compiler](https://react.dev/learn/react-compiler) (stable, compatible with React 17+) can auto-memoize computations like this when enabled. It's an opt-in build tool — without it, `useMemo` remains the recommended pattern. Either way, understanding _why_ you shouldn't copy props into state matters regardless.

Now we see that **even optimizing expensive computations isn't a good reason to copy props into state.** Our rendering result should respect changes to props.

---

### Don't Stop the Data Flow in Side Effects

So far, we've talked about how to keep the rendering result consistent with prop changes. Avoiding copying props into state is a part of that. However, it is important that **side effects (e.g. data fetching) are also a part of the data flow**.

Consider this React component:

```jsx
function SearchResults({ query }) {
  const [data, setData] = useState(null);

  useEffect(() => {
    const url = 'http://myapi/results?query=' + query;
    fetch(url)
      .then(r => r.json())
      .then(setData);
  }, []); // 🔴 Bug: `query` is missing from dependencies

  return <div>{/* render data */}</div>;
}
```

The `useEffect` fetches results when the component mounts, but `query` is missing from the dependency array. **If `query` changes, nothing will happen.** This means our component's side effects don't respect changes to its props — a very common source of bugs in React applications.

The fix is straightforward — include `query` in the dependency array:

```jsx
function SearchResults({ query }) {
  const [data, setData] = useState(null);

  useEffect(() => {
    const url = 'http://myapi/results?query=' + query;
    fetch(url)
      .then(r => r.json())
      .then(setData);
  }, [query]); // ✅ Refetch when query changes

  return <div>{/* render data */}</div>;
}
```

Now what if we add pagination with local state?

```jsx
function SearchResults({ query }) {
  const [data, setData] = useState(null);
  const [currentPage, setCurrentPage] = useState(0);

  useEffect(() => {
    const url = 'http://myapi/results?query=' + query + '&page=' + currentPage;
    fetch(url)
      .then(r => r.json())
      .then(setData);
  }, [query]); // 🔴 Bug: `currentPage` is missing from dependencies

  return <div>{/* render data */}</div>;
}
```

Alas, our code is buggy again because the effect doesn't respect changes to `currentPage`.

**Props and state are a part of the React data flow. Both rendering and side effects should reflect changes in that data flow, not ignore them!**

To fix our code, we add `currentPage` to the dependency array:

```jsx
function SearchResults({ query }) {
  const [data, setData] = useState(null);
  const [currentPage, setCurrentPage] = useState(0);

  useEffect(() => {
    const url = 'http://myapi/results?query=' + query + '&page=' + currentPage;
    fetch(url)
      .then(r => r.json())
      .then(setData);
  }, [currentPage, query]); // ✅ Refetch on change

  return <div>{/* render data */}</div>;
}
```

Because `useEffect` makes dependencies explicit, tools can verify them automatically. The [`exhaustive-deps`](https://www.npmjs.com/package/eslint-plugin-react-hooks) lint rule catches missing dependencies at dev time. (If you use [React Compiler](https://react.dev/learn/react-compiler), it handles dependency tracking automatically — but the lint rule is still recommended for projects without the Compiler.)

> **A note on Effects:** React's documentation emphasizes [using Effects selectively](https://react.dev/learn/you-might-not-need-an-effect). Many things people put in Effects — derived state, event handling, data transformations — are better handled without them. However, synchronizing with external systems remains a legitimate use case for `useEffect`. Data fetching is one example, though the React docs recommend using framework-provided data fetching mechanisms when available.

**Note that it is important to respect all prop and state updates for effects.**

**The `useEffect` API encourages consistency by making dependencies explicit.** This [might feel unfamiliar at first](https://overreacted.io/a-complete-guide-to-useeffect/), but as a result your component becomes more resilient to changes in the logic. And since the "dependencies" are now explicit, we can _verify_ the effect is consistent using a lint rule. We're using a linter to catch bugs!

---

### Don't Stop the Data Flow in Optimizations

There's one more case where you might accidentally ignore changes to props. This mistake can occur when you're manually optimizing your components.

Note that optimization approaches that use shallow equality like `React.memo` with the default comparison are safe.

**However, if you try to "optimize" a component by writing a custom comparison for `React.memo`, you may mistakenly forget to compare function props:**

```jsx
const Button = React.memo(
  function Button({ onClick, color, children }) {
    const textColor = slowlyCalculateTextColor(color);
    return (
      <button
        onClick={onClick}
        className={'Button-' + color + ' Button-text-' + textColor}
      >
        {children}
      </button>
    );
  },
  (prevProps, nextProps) => {
    // 🔴 Doesn't compare onClick
    return prevProps.color === nextProps.color;
  },
);
```

It is easy to miss this mistake at first because function identity is often stable — a `useCallback`-wrapped handler or a module-level function won't change between renders:

```jsx
function MyForm() {
  const handleClick = useCallback(() => {
    // ✅ Always the same function identity
    // Do something
  }, []);

  return (
    <>
      <h1>Hello!</h1>
      <Button color="green" onClick={handleClick}>
        Press me
      </Button>
    </>
  );
}
```

So our optimization doesn't break _immediately_. However, it will keep "seeing" the old `onClick` value if it changes over time but other props don't:

```jsx
function MyForm() {
  const [isEnabled, setIsEnabled] = useState(true);

  const handleClick = useCallback(() => {
    setIsEnabled(false);
    // Do something
  }, []);

  return (
    <>
      <h1>Hello!</h1>
      <Button
        color="green"
        onClick={
          // 🔴 Button ignores updates to the onClick prop
          isEnabled ? handleClick : null
        }
      >
        Press me
      </Button>
    </>
  );
}
```

In this example, clicking the button should disable it — but this doesn't happen because the `Button` component ignores any updates to the `onClick` prop.

This could get even more confusing if the function identity itself depends on something that could change over time, like `draft.content` in this example:

```jsx
drafts.map(draft => (
  <Button
    color="blue"
    key={draft.id}
    onClick={
      // 🔴 Button ignores updates to the onClick prop
      () => handlePublish(draft.content)
    }
  >
    Publish
  </Button>
));
```

While `draft.content` could change over time, our `Button` component ignored the change to the `onClick` prop so it continues to see the "first version" of the bound callback with the original `draft.content`.

**So how do we avoid this problem?**

I recommend avoiding custom comparisons in `React.memo()`. The default shallow comparison will respect changing function identity:

```jsx
function Button({ onClick, color, children }) {
  const textColor = slowlyCalculateTextColor(color);
  return (
    <button
      onClick={onClick}
      className={'Button-' + color + ' Button-text-' + textColor}
    >
      {children}
    </button>
  );
}
export default React.memo(Button); // ✅ Uses shallow comparison
```

This ensures that passing a different function as a prop will always work.

If you insist on a custom comparison, **make sure that you don't skip functions:**

```jsx
export default React.memo(Button, (prevProps, nextProps) => {
  // ✅ Compares onClick
  return (
    prevProps.color === nextProps.color &&
    prevProps.onClick === nextProps.onClick
  );
});
```

With Hooks, functions are different _on every render_ by default so you discover this problem [right away](https://github.com/facebook/react/issues/14972#issuecomment-468280039). With `useCallback` and `useContext` (or the newer [`use()`](https://react.dev/reference/react/use) API), you can [avoid passing functions deep down altogether](https://react.dev/reference/react/useContext#passing-data-deeply-into-the-tree). This lets you optimize rendering without worrying about functions.

> **Note on React Compiler:** When enabled, React Compiler auto-memoizes components and values, making manual `React.memo` wrapping unnecessary in most cases. But it's an opt-in build tool, not a default. Without it, `React.memo` remains the recommended pattern for expensive components.

---

To sum up this section, **don't stop the data flow!**

Whenever you use props and state, consider what should happen if they change. In most cases, a component shouldn't treat the initial render and updates differently. That makes it resilient to changes in the logic.

With `useEffect`, dependencies are explicit and statically verifiable. But the principle applies to any code that reads props or state — make sure changes are reflected.

---

## Principle 2: Always Be Ready to Render

React components let you write rendering code without worrying too much about time. You describe how the UI _should_ look at any given moment, and React makes it happen. Take advantage of that model!

Don't try to introduce unnecessary timing assumptions into your component behavior. **Your component should be ready to re-render at any time.**

How can one violate this principle? By syncing props into state via an Effect:

```jsx
function TextInput({ value: propValue, onChange }) {
  const [value, setValue] = useState('');

  // 🔴 Resets local state whenever propValue changes
  useEffect(() => {
    setValue(propValue);
  }, [propValue]);

  const handleChange = e => {
    setValue(e.target.value);
    onChange?.(e.target.value);
  };

  return <input value={value} onChange={handleChange} />;
}
```

In this example, we keep `value` in the local state, but we _also_ receive `value` from props. Whenever the prop changes, we reset the state.

**The problem with this pattern is that it entirely relies on accidental timing.**

Maybe today this component's parent updates rarely, and so our `TextInput` only receives new props when something important happens, like saving a form.

But tomorrow you might add some animation to the parent of `TextInput`. If its parent re-renders more often, it will keep ["blowing away"](https://codesandbox.io/s/m3w9zn1z8x) the child state! You can read more about this problem in ["You Probably Don't Need Derived State"](https://legacy.reactjs.org/blog/2018/06/07/you-probably-dont-need-derived-state.html).

**So how can we fix this?**

First of all, we need to fix our mental model. We need to stop thinking of "receiving props" as something different from just "rendering". A re-render caused by a parent shouldn't behave differently from a re-render caused by our own local state change. **Components should be resilient to rendering less or more often because otherwise they're too coupled to their particular parents.**

While there are a few [different](https://legacy.reactjs.org/blog/2018/06/07/you-probably-dont-need-derived-state.html#preferred-solutions) [solutions](https://react.dev/reference/react/useState#resetting-state-with-a-key) for when you _truly_ want to derive state from props, usually you should use either a fully controlled component:

```jsx
// Option 1: Fully controlled component.
function TextInput({ value, onChange }) {
  return <input value={value} onChange={onChange} />;
}
```

Or you can use an uncontrolled component with a key to reset it:

```jsx
// Option 2: Fully uncontrolled component.
function TextInput() {
  const [value, setValue] = useState('');
  return <input value={value} onChange={e => setValue(e.target.value)} />;
}

// We can reset its internal state later by changing the key:
<TextInput key={formId} />;
```

The takeaway from this section is that your component shouldn't break just because it or its parent re-renders more often. The React API design makes it easy if you avoid syncing props into state.

To stress-test your component, you can temporarily add this code to its parent:

```jsx
function Parent() {
  const [, setTick] = useState(0);

  useEffect(() => {
    // Don't forget to remove this immediately!
    const id = setInterval(() => setTick(t => t + 1), 100);
    return () => clearInterval(id);
  }, []);

  return <TextInput /* ... */ />;
}
```

**Don't leave this code in** — it's just a quick way to check what happens when a parent re-renders more often than you expected. It shouldn't break the child!

> **Tip:** In development, React's [StrictMode](https://react.dev/reference/react/StrictMode) double-renders components to help surface these kinds of timing issues automatically.

---

You might be thinking: "I'll keep syncing state from props, but prevent unnecessary re-renders with `React.memo`".

This should work, right?

```jsx
// 🤔 Should prevent unnecessary re-renders... right?
const TextInput = React.memo(function TextInput({
  value: propValue,
  onChange,
}) {
  const [value, setValue] = useState('');

  // 🔴 Resets local state when propValue changes
  useEffect(() => {
    setValue(propValue);
  }, [propValue]);

  const handleChange = e => {
    setValue(e.target.value);
    onChange?.(e.target.value);
  };

  return <input value={value} onChange={handleChange} />;
});
```

At first, it might seem like this component solves the problem of "blowing away" the state on parent re-render. After all, if the props are the same, `React.memo` skips the re-render — and so the Effect doesn't run.

However, this gives us a false sense of security. **This component is still not resilient to _actual_ prop changes.** For example, if we added _another_ often-changing prop, like an animated `style`, we would still "lose" the internal state:

```jsx
<TextInput
  style={{ opacity: someValueFromState }}
  value={
    // 🔴 Effect in TextInput resets to this value
    // whenever style changes trigger a re-render.
    value
  }
/>
```

So this approach is still flawed. We can see that various optimizations like `React.memo` shouldn't be used for controlling _behavior_. Only use them to improve _performance_ where it helps. If removing an optimization _breaks_ a component, it was too fragile to begin with.

The solution here is the same as we described earlier. Don't treat "receiving props" as a special event. Avoid "syncing" props and state. In most cases, every value should either be fully controlled (through props), or fully uncontrolled (in local state). Avoid derived state [when you can](https://legacy.reactjs.org/blog/2018/06/07/you-probably-dont-need-derived-state.html#preferred-solutions). **And always be ready to render!**

---

## Principle 3: No Component Is a Singleton

Sometimes we assume a certain component is only ever displayed once. Such as a navigation bar. This might be true for some time. However, this assumption often causes design problems that only surface much later.

For example, maybe you need to implement an animation _between_ two `Page` components on a route change — the previous `Page` and the next `Page`. Both of them need to be mounted during the animation. However, you might discover that each of those components assumes it's the only `Page` on the screen.

It's easy to check for these problems. Just for fun, try to render your app twice:

```jsx
import { createRoot } from 'react-dom/client';

const root = createRoot(document.getElementById('root'));
root.render(
  <>
    <MyApp />
    <MyApp />
  </>,
);
```

Click around. (You might need to tweak some CSS for this experiment.)

**Does your app still behave as expected?** Or do you see strange crashes and errors? It's a good idea to do this stress test on complex components once in a while, and ensure that multiple copies of them don't conflict with one another.

An example of a problematic pattern is performing global state "cleanup" when a component unmounts:

```jsx
function FormManager({ resetForm }) {
  useEffect(() => {
    return () => {
      // 🔴 Resets something in a global store on unmount
      resetForm();
    };
  }, [resetForm]);

  // ...
}
```

Of course, if there are two such components on the page, unmounting one of them can break the other one. Resetting "global" state on _mount_ is no better:

```jsx
function FormManager({ resetForm }) {
  useEffect(() => {
    // 🔴 Resets something in a global store on mount
    resetForm();
  }, [resetForm]);

  // ...
}
```

In that case _mounting_ a second form will break the first one.

These patterns are good indicators of where our components are fragile. **_Showing_ or _hiding_ a tree shouldn't break components outside of that tree.**

Whether you plan to render this component twice or not, solving these issues pays off in the longer term. It leads you to a more resilient design.

---

## Principle 4: Keep the Local State Isolated

Consider a social media `Post` component. It has a list of `Comment` threads (that can be expanded) and a `NewComment` input.

React components may have local state. But what state is truly local? Is the post content itself local state or not? What about the list of comments? Or the record of which comment threads are expanded? Or the value of the comment input?

If you're used to putting everything into a "state manager", answering this question can be challenging. So here's a simple way to decide.

**If you're not sure whether some state is local, ask yourself: "If this component was rendered twice, should this interaction reflect in the other copy?" Whenever the answer is "no", you found some local state.**

For example, imagine we rendered the same `Post` twice. Let's look at different things inside of it that can change.

- _Post content._ We'd want editing the post in one tree to update it in another tree. Therefore, it probably **should not** be the local state of a `Post` component. (Instead, the post content could live in some cache like Apollo, Relay, or Redux.)

- _List of comments._ This is similar to post content. We'd want adding a new comment in one tree to be reflected in the other tree too. So ideally we would use some kind of a cache for it, and it **should not** be a local state of our `Post`.

- _Which comments are expanded._ It would be weird if expanding a comment in one tree would also expand it in another tree. In this case we're interacting with a particular `Comment` _UI representation_ rather than an abstract "comment entity". Therefore, an "expanded" flag **should** be a local state of the `Comment`.

- _The value of new comment input._ It would be odd if typing a comment in one input would also update an input in another tree. Unless inputs are clearly grouped together, usually people expect them to be independent. So the input value **should** be a local state of the `NewComment` component.

I don't suggest a dogmatic interpretation of these rules. Of course, in a simpler app you might want to use local state for everything, including those "caches". I'm only talking about the ideal user experience [from the first principles](https://overreacted.io/the-elements-of-ui-engineering/).

**Avoid making truly local state global.** This plays into our topic of "resilience": there's fewer surprising synchronization happening between components. As a bonus, this _also_ fixes a large class of performance issues. "Over-rendering" is much less of an issue when your state is in the right place.

---

## Recap

Let's recap these principles one more time:

1. **[Don't stop the data flow.](#principle-1-dont-stop-the-data-flow)** Props and state can change, and components should handle those changes whenever they happen.
2. **[Always be ready to render.](#principle-2-always-be-ready-to-render)** A component shouldn't break because it's rendered more or less often.
3. **[No component is a singleton.](#principle-3-no-component-is-a-singleton)** Even if a component is rendered just once, your design will improve if rendering twice doesn't break it.
4. **[Keep the local state isolated.](#principle-4-keep-the-local-state-isolated)** Think about which state is local to a particular UI representation — and don't hoist that state higher than necessary.
