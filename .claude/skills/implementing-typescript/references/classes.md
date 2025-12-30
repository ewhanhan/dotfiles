# Classes

Class declaration, visibility, and member rules from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Declaration Syntax](#declaration-syntax)
- [Constructors](#constructors)
- [Private Fields](#private-fields)
- [Visibility Modifiers](#visibility-modifiers)
- [Parameter Properties](#parameter-properties)
- [Field Initializers](#field-initializers)
- [readonly Modifier](#readonly-modifier)
- [Getters & Setters](#getters--setters)
- [Static Methods](#static-methods)
- [Disallowed Patterns](#disallowed-patterns)

## Declaration Syntax

> "Class declarations _must not_ be terminated with semicolons"

> "Class method declarations _must not_ use a semicolon to separate individual method declarations."

> "Method declarations should be separated from surrounding code by a single blank line."

## Constructors

> "Constructor calls _must_ use parentheses, even when no arguments are passed: `const x = new Foo();`"

> "It is unnecessary to provide an empty constructor or one that simply delegates into its parent class."

> "Constructors with parameter properties, visibility modifiers or parameter decorators _should not_ be omitted even if the body is empty."

## Private Fields

> "Do not use private fields (also known as private identifiers): `class Clazz { #ident = 1; }`"

> "Instead, use TypeScript's visibility annotations: `class Clazz { private ident = 1; }`"

```typescript
// Wrong - JavaScript private field
class Clazz {
  #ident = 1;
}

// Correct - TypeScript visibility
class Clazz {
  private ident = 1;
}
```

## Visibility Modifiers

> "Never use the `public` modifier except when declaring non-readonly public parameter properties (in constructors)."

> "Properties used from outside the lexical scope of their containing class...must not use `private` visibility."

Default to no visibility modifier (implicitly public).

```typescript
// Wrong
class Foo {
  public bar: string; // Unnecessary public
}

// Correct
class Foo {
  bar: string;
}
```

## Parameter Properties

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

## Field Initializers

> "If a class member is not a parameter, initialize it where it's declared, which sometimes lets you drop the constructor entirely."

```typescript
class Foo {
  private readonly users: User[] = [];
}
```

## readonly Modifier

> "Mark properties that are never reassigned outside of the constructor with the `readonly` modifier."

## Getters & Setters

> "Getters and setters...for class members _may_ be used. The getter method _must_ be a pure function."

> "Getters _must not_ change observable state."

> "At least one accessor for a property _must_ be non-trivial: do not define pass-through accessors only for the purpose of hiding a property."

> "Getters and setters _must not_ be defined using `Object.defineProperty`."

## Static Methods

> "Where it does not interfere with readability, prefer module-local functions over private static methods."

> "Code _should not_ rely on dynamic dispatch of static methods."

> "Code _must not_ use `this` in a static context."

## Disallowed Patterns

> "The `class` keyword allows clearer and more readable class definitions than defining `prototype` properties. Ordinary implementation code has no business manipulating these objects."

> "Do not create container classes with static methods or properties for the sake of namespacing."

> "Do not use `obj['foo']` to bypass visibility."
