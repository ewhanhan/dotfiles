# Control Flow

Iteration, equality, exception handling, and control statement rules from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Braced Blocks](#braced-blocks)
- [Assignment in Control Statements](#assignment-in-control-statements)
- [Iteration](#iteration)
- [Equality](#equality)
- [Switch Statements](#switch-statements)
- [Exception Handling](#exception-handling)

## Braced Blocks

> "Control flow statements (`if`, `else`, `for`, `do`, `while`, etc) always use braced blocks for the containing code, even if the body contains only a single statement."

**Exception:**

> "`if` statements fitting on one line _may_ elide the block: `if (x) x.doFoo();`"

```typescript
// Correct
for (let i = 0; i < x; i++) {
  doSomethingWith(i);
}

// Correct - single line exception
if (x) x.doFoo();

// Wrong - no braces
for (let i = 0; i < x; i++) doSomethingWith(i);
```

## Assignment in Control Statements

> "Prefer to avoid assignment of variables inside control statements."

> "In cases where assignment inside the control statement is preferred, enclose the assignment in additional parenthesis."

```typescript
// Correct - extra parentheses
while ((x = someFunction())) {
  // ...
}
```

## Iteration

> "Prefer `for (... of someArr)` to iterate over arrays. `Array.prototype.forEach` and vanilla `for` loops are also allowed."

> "`for`-`in` loops may only be used on dict-style objects. Do not use `for (... in ...)` to iterate over arrays."

> "`Object.prototype.hasOwnProperty` should be used in `for`-`in` loops."

> "Prefer `for`-`of` with `Object.keys`, `Object.values`, or `Object.entries` over `for`-`in`."

```typescript
// Preferred for arrays
for (const item of items) {
  process(item);
}

// Also allowed
items.forEach(item => process(item));

// For objects - use Object.keys/values/entries
for (const key of Object.keys(obj)) {
  process(key, obj[key]);
}

// If using for-in, check hasOwnProperty
for (const key in obj) {
  if (Object.prototype.hasOwnProperty.call(obj, key)) {
    process(key);
  }
}
```

## Equality

> "Always use triple equals (`===`) and not equals (`!==`)."

**Exception:**

> "Comparisons to the literal `null` value _may_ use the `==` and `!=` operators to cover both `null` and `undefined` values."

```typescript
// Correct
if (foo === 'bar') {
}
if (foo !== undefined) {
}

// Allowed - null comparison covers both null and undefined
if (foo == null) {
}

// Wrong
if (foo == 'bar') {
}
```

## Switch Statements

> "All `switch` statements _must_ contain a `default` statement group, even if it contains no code."

> "The `default` statement group must be last."

> "Non-empty statement groups (`case ...`) _must not_ fall through."

> "Empty statement groups are allowed to fall through."

```typescript
switch (x) {
  case 'a':
  case 'b': // Empty fall-through allowed
    doSomething();
    break;
  case 'c':
    doSomethingElse();
    break;
  default:
  // Must be present and last
}
```

## Exception Handling

### Throwing Errors

> "Always use `new Error()` when instantiating exceptions, instead of just calling `Error()`."

> "Only throw (subclasses of) `Error`."

```typescript
// Correct
throw new Error('Something went wrong');

// Wrong
throw Error('Something went wrong');
throw 'Something went wrong';
```

### Catching Errors

> "When catching errors, code _should_ assume that all thrown errors are instances of `Error`."

> "Exception handlers _must not_ defensively handle non-`Error` types unless the called API is conclusively known to throw non-`Error`s."

```typescript
function assertIsError(e: unknown): asserts e is Error {
  if (!(e instanceof Error)) throw new Error('e is not an Error');
}

try {
  doSomething();
} catch (e: unknown) {
  assertIsError(e);
  displayError(e.message);
}
```

### Empty Catch Blocks

> "It is very rarely correct to do nothing in response to a caught exception."

> "When it truly is appropriate to take no action whatsoever in a catch block, the reason this is justified is explained in a comment."

### Try Block Focus

> "Limit the amount of code inside a try block, if this can be done without hurting readability."
