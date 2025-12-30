# Disallowed Features

Prohibited patterns and features from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Wrapper Objects](#wrapper-objects)
- [Automatic Semicolon Insertion](#automatic-semicolon-insertion)
- [const enums](#const-enums)
- [Debugger Statements](#debugger-statements)
- [with Statement](#with-statement)
- [Dynamic Code Evaluation](#dynamic-code-evaluation)
- [Non-standard Features](#non-standard-features)
- [Modifying Builtins](#modifying-builtins)
- [Private Fields](#private-fields)
- [Namespaces](#namespaces)
- [require() for Imports](#require-for-imports)
- [@ts-ignore](#ts-ignore)

## Wrapper Objects

> "TypeScript code _must not_ instantiate the wrapper classes for the primitive types `String`, `Boolean`, and `Number`."

> "The wrappers may be called as functions for coercing...but not instantiated."

```typescript
// Correct - function call for coercion
const str = String(value);
const num = Number(input);
const bool = Boolean(flag);

// Wrong - instantiation
const str = new String('hello');
const num = new Number(42);
const bool = new Boolean(true);
```

## Automatic Semicolon Insertion

> "Do not rely on Automatic Semicolon Insertion (ASI). Explicitly end all statements using a semicolon."

```typescript
// Correct
const x = 1;
doSomething();

// Wrong - relying on ASI
const x = 1;
doSomething();
```

## const enums

> "Code _must not_ use `const enum`; use plain `enum` instead."

```typescript
// Correct
enum Status {
  Active,
  Inactive,
}

// Wrong
const enum Status {
  Active,
  Inactive,
}
```

## Debugger Statements

> "Debugger statements _must not_ be included in production code."

```typescript
// Wrong in production
debugger;
```

## with Statement

> "Do not use the `with` keyword. It makes your code harder to understand."

## Dynamic Code Evaluation

> "Do not use `eval` or the `Function(...string)` constructor (except for code loaders)."

```typescript
// Wrong
eval('doSomething()');
const fn = new Function('return 42');
```

## Non-standard Features

> "Do not use non-standard ECMAScript or Web Platform features."

> "Use only ECMAScript features defined in the current ECMA-262 specification."

## Modifying Builtins

> "Never modify builtin types, either by adding methods to their constructors or to their prototypes."

> "Avoid depending on libraries that do this."

> "Do not add symbols to the global object unless absolutely necessary."

```typescript
// Wrong - modifying prototypes
Array.prototype.customMethod = function () {};
String.prototype.trim = function () {};

// Wrong - global pollution
(window as any).myGlobal = 'value';
```

## Private Fields

> "Do not use private fields (also known as private identifiers): `class Clazz { #ident = 1; }`"

Use TypeScript's `private` modifier instead.

## Namespaces

> "Your code _must not_ use the `namespace Foo { ... }` construct."

Use ES6 modules instead.

## require() for Imports

> "Code _must not_ use `require` (as in `import x = require('...');`) for imports. Use ES6 module syntax."

```typescript
// Correct
import { foo } from './module';

// Wrong
import foo = require('./module');
const foo = require('./module');
```

## @ts-ignore

> "Do not use `@ts-ignore` nor the variants `@ts-expect-error` or `@ts-nocheck`."

Fix the underlying type issue instead.
