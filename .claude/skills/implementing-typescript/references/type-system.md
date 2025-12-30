# Type System

Type annotations, inference, and type-related rules from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Type Inference](#type-inference)
- [Interfaces vs Type Aliases](#interfaces-vs-type-aliases)
- [Null & Undefined](#null--undefined)
- [The any Type](#the-any-type)
- [Type Assertions](#type-assertions)
- [Array Types](#array-types)
- [Wrapper Types](#wrapper-types)
- [@ts-ignore](#ts-ignore)

## Type Inference

> "Code _may_ rely on type inference as implemented by the TypeScript compiler for all type expressions."

> "Leave out type annotations for trivially inferred types: variables or parameters initialized to a `string`, `number`, `boolean`, `RegExp` literal or `new` expression."

```typescript
const x = 15; // Type inferred as number - no annotation needed
```

Explicitly specify types for:

- Complex expressions where type clarity aids readability
- Generic types initialized empty (arrays, objects, Map, Set)
- Cases where generic type parameters would be inferred as `unknown`

### Return Types

> "Whether to include return type annotations for functions and methods is up to the code author. Reviewers _may_ ask for annotations to clarify complex return types."

## Interfaces vs Type Aliases

> "When declaring types for objects, use interfaces instead of a type alias for the object literal expression."

```typescript
// Correct
interface User {
  firstName: string;
  lastName: string;
}

// Wrong
type User = {
  firstName: string;
  lastName: string;
};
```

Benefits: better IDE support, performance, display in tools.

## Null & Undefined

### Type Aliases

> "Type aliases _must not_ include `|null` or `|undefined` in a union type."

> "Code _must_ only add `|null` or `|undefined` when the alias is actually used."

```typescript
// Correct
type CoffeeResponse = Latte | Americano;

class CoffeeService {
  getLatte(): CoffeeResponse | undefined {}
}

// Wrong
type CoffeeResponse = Latte | Americano | undefined;
```

### Optional Fields & Parameters

> "Use optional fields (on interfaces or classes) and parameters rather than a `|undefined` type."

> "Optional parameters implicitly include `|undefined` in their type."

```typescript
// Correct
interface CoffeeOrder {
  milk?: Whole | LowFat | HalfHalf;
}

function pourCoffee(volume?: Milliliter) {}

// Wrong
interface CoffeeOrder {
  milk: Whole | LowFat | HalfHalf | undefined;
}
```

### Nullable Comparisons

> "Comparisons to the literal `null` value _may_ use the `==` and `!=` operators to cover both `null` and `undefined` values."

## The any Type

> "Consider _not_ to use `any`. In circumstances where you want to use `any`, consider one of: Provide a more specific type, Use `unknown`, or Suppress the lint warning and document why."

### Use unknown Instead

> "Use the built-in type `unknown` in that situation - it expresses the concept and is much safer as it does not allow dereferencing arbitrary properties."

> "To safely use `unknown` values, narrow the type using a type guard."

### Suppressing any Warnings

> "Add a comment that suppresses the lint warning, and document why it is legitimate."

```typescript
// This test only needs partial BookService
// tslint:disable-next-line:no-any
const mockBookService = {
  get() {
    return mockBook;
  },
} as any as BookService;
```

## Type Assertions

> "Type assertions _must_ use the `as` syntax (as opposed to the angle brackets syntax)."

> "Type assertions (`x as SomeType`) and non-nullability assertions (`y!`) are unsafe. Both only silence the TypeScript compiler, but do not insert any runtime checks."

> "When you want to assert a type or non-nullability the best answer is to explicitly write a runtime check that performs that check."

```typescript
// Preferred - runtime check
if (x instanceof Foo) {
  x.foo();
}

// Assertion with explanation
// x is Foo because of initialization in constructor
(x as Foo).foo();
```

### Double Assertions

> "If you are sure an assertion is safe, you can perform a _double assertion_. This involves casting through `unknown`."

> "Use `unknown` (instead of `any` or `{}`) as the intermediate type."

```typescript
(x as unknown as Foo).fooMethod();
```

### Object Literals

> "Use type annotations (`: Foo`) instead of type assertions (`as Foo`) to specify the type of an object literal."

## Array Types

> "For simple types...use the syntax sugar for arrays, `T[]` or `readonly T[]`, rather than the longer form `Array<T>`."

> "For multi-dimensional non-`readonly` arrays of simple types, use the syntax sugar form."

> "For anything more complex, use the longer form `Array<T>`."

```typescript
let a: string[];
let b: readonly string[];
let d: string[][];
let e: Array<{ n: number; s: string }>;
```

## Wrapper Types

> "There are a few types related to JavaScript primitives that _should not_ ever be used: `String`, `Boolean`, and `Number`...Always use the lowercase version."

> "Never invoke the wrapper types as constructors (with `new`)."

## @ts-ignore

> "Do not use `@ts-ignore` nor the variants `@ts-expect-error` or `@ts-nocheck`."

> "You may use `@ts-expect-error` in unit tests, though you generally _should not_."
