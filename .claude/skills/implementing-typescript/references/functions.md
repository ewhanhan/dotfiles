# Functions

Function declaration, arrow function, and parameter rules from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Terminology](#terminology)
- [Function Declarations vs Expressions](#function-declarations-vs-expressions)
- [Arrow Function Bodies](#arrow-function-bodies)
- [Arrow Functions as Properties](#arrow-functions-as-properties)
- [Rebinding this](#rebinding-this)
- [Callbacks](#callbacks)
- [Parameter Initializers](#parameter-initializers)
- [Rest and Spread](#rest-and-spread)
- [Formatting](#formatting)

## Terminology

- **Function declaration**: `function foo() {}`
- **Function expression**: `const foo = function() {}`
- **Arrow function**: `() => {}`
- **Block body**: `() => { ... }`
- **Concise body**: `() => expression`

## Function Declarations vs Expressions

> "Prefer function declarations over arrow functions or function expressions when defining named functions."

> "Do not use function expressions. Use arrow functions instead."

> "Function expressions _may_ be used _only if_ code has to dynamically rebind `this` or for generator functions."

```typescript
// Correct - named function declaration
function processItems(items: string[]) {
  return items.map(item => item.toUpperCase());
}

// Correct - arrow function for anonymous
bar(() => {
  doSomething();
});

// Wrong - function expression
bar(function () {
  doSomething();
});
```

## Arrow Function Bodies

> "Use arrow functions with concise bodies (i.e. expressions) or block bodies as appropriate."

> "Only use a concise body if the return value of the function is actually used."

> "The `void` operator can be used to ensure an arrow function with an expression body returns `undefined`."

```typescript
// Concise body - return value used
const doubled = items.map(x => x * 2);

// Block body - return value not needed
items.forEach(x => {
  console.log(x);
});

// Suppress return with void
promise.then(() => void client.send());
```

## Arrow Functions as Properties

> "Classes usually _should not_ contain properties initialized to arrow functions."

> "Code _should_ always use arrow functions to call instance methods."

```typescript
// Wrong - arrow function as property
class Foo {
  bar = () => {
    this.doSomething();
  };
}

// Correct - regular method, called with arrow
class Foo {
  bar() {
    this.doSomething();
  }
}
button.addEventListener('click', () => foo.bar());
```

## Rebinding this

> "Function expressions and function declarations _must not_ use `this` unless they specifically exist to rebind the `this` pointer."

> "Prefer arrow functions over other approaches to binding `this`, such as `f.bind(this)`."

## Callbacks

> "Avoid passing a named callback to a higher-order function, unless you are sure of the stability of both functions' call signatures."

> "Prefer passing an arrow-function that explicitly forwards parameters to the named callback."

```typescript
// Safer - explicit parameter forwarding
items.map(item => processItem(item));

// Risky - direct reference
items.map(processItem);
```

## Parameter Initializers

> "Optional function parameters _may_ be given a default initializer to use when the argument is omitted."

> "Initializers _must not_ have any observable side effects."

> "Initializers _should_ be kept as simple as possible."

```typescript
function greet(name = 'World') {
  return `Hello, ${name}!`;
}
```

## Rest and Spread

> "Use a _rest_ parameter instead of accessing `arguments`."

> "Never name a local variable or parameter `arguments`."

> "Use function spread syntax instead of `Function.prototype.apply`."

> "Do not put a space after the `...` in rest or spread syntax."

```typescript
// Correct - rest parameter
function sum(...numbers: number[]) {
  return numbers.reduce((a, b) => a + b, 0);
}

// Correct - spread syntax
const combined = [...arr1, ...arr2];

// Wrong - using arguments
function sum() {
  return Array.from(arguments).reduce((a, b) => a + b, 0);
}
```

## Formatting

> "Blank lines at the start or end of the function body are not allowed."

> "A single blank line _may_ be used within function bodies sparingly to create _logical groupings_."

> "Generators should attach the `*` to the `function` and `yield` keywords."

> "Parentheses around the left-hand side of a single-argument arrow function are recommended but not required."

```typescript
// Generator syntax
function* gen() {
  yield* other();
}
```
