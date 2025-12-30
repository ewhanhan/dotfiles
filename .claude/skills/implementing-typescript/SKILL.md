---
name: implementing-typescript
description: |
  Enforce TypeScript Style Guide conventions when writing, reviewing, or refactoring TypeScript code. Use when: (1) Writing new TypeScript code, (2) Reviewing TypeScript for style compliance, (3) Refactoring existing TypeScript, (4) Creating TypeScript classes, functions, interfaces, or modules, Covers naming, imports/exports, type annotations, null handling, classes, functions, and formatting rules from Google's official guide.
---

# Google TypeScript Style Guide

Apply these rules when writing or reviewing TypeScript code. Rules are quoted directly from [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Quick Reference: Core Rules

### Exports & Imports

> "Use named exports in all code: `export class Foo { ... }`"

> "Do not use default exports. This ensures that all imports follow a uniform pattern."

> "`export let` is not allowed."

> "Your code _must not_ use the `namespace Foo { ... }` construct."

> "Code _must not_ use `require` (as in `import x = require('...');`) for imports. Use ES6 module syntax."

### Naming Conventions

| Style            | Category                                                           |
| ---------------- | ------------------------------------------------------------------ |
| `UpperCamelCase` | class / interface / type / enum / decorator / type parameters      |
| `lowerCamelCase` | variable / parameter / function / method / property / module alias |
| `CONSTANT_CASE`  | global constant values, including enum values                      |

> "Treat abbreviations like acronyms in names as whole words, i.e. use `loadHttpUrl`, not `loadHTTPURL`"

> "Do not use trailing or leading underscores for private properties or methods."

> "Names _must_ be descriptive and clear to a new reader. Do not use abbreviations that are ambiguous or unfamiliar to readers outside your project."

### Type System

**Interfaces over type aliases:**

> "When declaring types for objects, use interfaces instead of a type alias for the object literal expression."

**Type assertions:**

> "Type assertions _must_ use the `as` syntax (as opposed to the angle brackets syntax)."

**Avoiding `any`:**

> "Consider _not_ to use `any`. In circumstances where you want to use `any`, consider one of: Provide a more specific type, Use `unknown`, or Suppress the lint warning and document why."

**No @ts-ignore:**

> "Do not use `@ts-ignore` nor the variants `@ts-expect-error` or `@ts-nocheck`."

### Null & Undefined

> "Use optional fields (on interfaces or classes) and parameters rather than a `|undefined` type."

> "Type aliases _must not_ include `|null` or `|undefined` in a union type."

> "Comparisons to the literal `null` value _may_ use the `==` and `!=` operators to cover both `null` and `undefined` values."

### Classes

**No private fields (#):**

> "Do not use private fields (also known as private identifiers): `class Clazz { #ident = 1; }`"
> "Instead, use TypeScript's visibility annotations: `class Clazz { private ident = 1; }`"

**No public modifier:**

> "Never use the `public` modifier except when declaring non-readonly public parameter properties (in constructors)."

**Parameter properties:**

> "Rather than plumbing an obvious initializer through to a class member, use a TypeScript parameter property."

```typescript
// Wrong
class Foo {
  private readonly barService: BarService;
  constructor(barService: BarService) {
    this.barService = barService;
  }
}

// Correct
class Foo {
  constructor(private readonly barService: BarService) {}
}
```

**readonly modifier:**

> "Mark properties that are never reassigned outside of the constructor with the `readonly` modifier."

### Functions

> "Prefer function declarations over arrow functions or function expressions when defining named functions."

> "Do not use function expressions. Use arrow functions instead."

```typescript
// Wrong
bar(function() { ... });

// Correct
bar(() => { ... });
```

### Variables

> "Always use `const` or `let` to declare variables. Use `const` by default, unless a variable needs to be reassigned."

> "Never use `var`."

> "Every local variable declaration declares only one variable: declarations such as `let a = 1, b = 2;` are not used."

### Strings

> "Ordinary string literals are delimited with single quotes (`'`), rather than double quotes (`\"`)."

> "Use template literals (delimited with `` ` ``) over complex string concatenation, particularly if multiple string literals are involved."

### Equality

> "Always use triple equals (`===`) and not equals (`!==`)."

**Exception:** null comparison may use `==` and `!=`.

### Arrays

> "For simple types...use the syntax sugar for arrays, `T[]` or `readonly T[]`, rather than the longer form `Array<T>`."

> "For anything more complex, use the longer form `Array<T>`."

### Disallowed Features

> "TypeScript code _must not_ instantiate the wrapper classes for the primitive types `String`, `Boolean`, and `Number`."

> "Code _must not_ use `const enum`; use plain `enum` instead."

> "Do not use `eval` or the `Function(...string)` constructor (except for code loaders)."

> "Debugger statements _must not_ be included in production code."

## Detailed References

For complete rules organized by topic, see:

- **[Naming Conventions](references/naming.md)** - Identifiers, casing, constants, abbreviations
- **[Imports & Exports](references/imports-exports.md)** - Module organization, named vs namespace imports
- **[Type System](references/type-system.md)** - Annotations, inference, interfaces vs types, any, null handling
- **[Classes](references/classes.md)** - Visibility, properties, constructors, getters/setters
- **[Functions](references/functions.md)** - Declarations, arrow functions, this binding, parameters
- **[Control Flow](references/control-flow.md)** - Iteration, equality, switch, exception handling
- **[Formatting](references/formatting.md)** - Variables, strings, comments, whitespace
- **[Disallowed Features](references/disallowed.md)** - Prohibited patterns and features
