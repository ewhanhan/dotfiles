# JavaScript Documentation (No TypeScript Compiler)

The same tags apply, but a plain `.js` file has no native type syntax for
the compiler to read -- every type has to live inside the JSDoc comment
itself. TypeScript's own docs draw this as a one-way split: "Only
documentation tags are supported in TypeScript files. The rest of the tags
are only supported in JavaScript files" -- so `@type`, `@typedef`,
`@callback`, `@enum`, a constrained `@template`, `@extends`/`@augments`,
`@implements`, `@constructor`, `@this`, and `@satisfies` do nothing in a
`.ts` file (the syntax already says it) and are how a `.js` file gets the
same power.

VS Code's built-in JS language service reads these for hover/IntelliSense
with zero config. Add `// @ts-check` to the top of the file (or
`"checkJs": true` in `jsconfig.json`/`tsconfig.json` for the whole project)
to also turn JSDoc type mismatches into editor errors -- the enforcement a
`.ts` file gets for free from the compiler.

## Function (Plain JS)

````javascript
/**
 * Calculates the total price including tax.
 *
 * @param {number} price - The base price before tax
 * @param {number} taxRate - The tax rate as a decimal (e.g., 0.08 for 8%)
 * @returns {number} The total price including tax
 *
 * @example
 * ```javascript
 * const total = calculateTotal(100, 0.08);
 * console.log(total); // 108
 * ```
 */
function calculateTotal(price, taxRate) {
  return price * (1 + taxRate);
}
````

Optional and default-valued parameters are written in the tag, not the
signature: `@param {string} [name]` for optional, `@param {string}
[name="default"]` for a default value.

## Generic Function (Plain JS)

```javascript
/**
 * Filters an array based on a predicate function.
 *
 * @template T - The type of elements in the array
 * @param {T[]} array - The array to filter
 * @param {(item: T, index: number) => boolean} predicate - A function that returns true for elements to keep
 * @returns {T[]} A new array containing only elements that pass the predicate
 */
function filterArray(array, predicate) {
  return array.filter(predicate);
}
```

A type parameter can be constrained (`@template {string} K`) or given a
default (`@template [T=object]`), the same as TypeScript's own `<K extends
string>` and `<T = object>` syntax.

## Object Shape (interface/type equivalent)

`@typedef` plus `@property` is the JS equivalent of a TypeScript
`interface`:

```javascript
/**
 * Represents a user in the system.
 *
 * @typedef {Object} User
 * @property {string} id - The unique identifier for the user
 * @property {string} email - The user's email address
 * @property {string} name - The user's display name
 * @property {'admin' | 'user' | 'guest'} role - The user's role in the system
 * @property {Date} createdAt - When the user account was created
 * @property {Date} [updatedAt] - When the user account was last updated
 */
```

## Referencing a Type From Another File

Without a real `import` statement, a type from another module is either
inlined with `import()` or pulled in with `@import` (same effect; `@import`
is the newer, less noisy form):

```javascript
/**
 * @param {import('./types').Pet} pet
 */
function walk(pet) {}

/**
 * @import {Pet} from './types'
 * @param {Pet} pet
 */
function walk(pet) {}
```

## Narrowing a Value Without Widening Its Type (`@satisfies`)

`@satisfies` checks a value against a type without changing the value's
own inferred type -- unlike `@type`, which would widen it to that type.
Useful for a config object where the literal value should stay checked
but not lose its specific type:

```javascript
/** @typedef {'primary' | 'secondary' | 'outline'} Variant */

/** @satisfies {Variant} */
const defaultVariant = 'primary';
// stays the literal type 'primary', not widened to Variant
```

## Enum (Plain JS)

`@enum` applied to an object literal is the JS equivalent of a TypeScript
`enum`. Unlike a TS enum it can hold any single type, but the object itself
is closed -- no members beyond what's declared:

```javascript
/**
 * Status codes for order processing.
 *
 * @enum {string}
 */
const OrderStatus = {
  /** Order has been created but not yet processed */
  Pending: 'pending',

  /** Payment has been received and order is being prepared */
  Processing: 'processing',

  /** Order has been shipped to the customer */
  Shipped: 'shipped',
};
```

## Class (Plain JS)

ES6 class fields have no annotation syntax, so each one gets its own
`@type` comment above it; the class and its methods keep the same shape as
the TypeScript version. Unlike the TypeScript version, `@readonly`/
`@private`/`@protected` earn their keep here -- a plain JS class has no
real access-modifier keyword, so the tag is the only way to say it, the
opposite of the redundancy the TypeScript examples avoid:

```javascript
/**
 * A client for interacting with the API.
 */
class ApiClient {
  /**
   * Creates a new ApiClient instance.
   * @param {ApiClientConfig} config - The client configuration
   */
  constructor(config) {
    /**
     * @type {string}
     * @readonly
     */
    this.baseUrl = config.baseUrl;
  }

  /**
   * Performs a GET request.
   * @template T
   * @param {string} endpoint - The API endpoint (relative to baseUrl)
   * @param {RequestOptions} [options] - Optional request configuration
   * @returns {Promise<T>} A promise that resolves to the response data
   */
  async get(endpoint, options) {
    return this.request('GET', endpoint, options);
  }
}
```

A generic base class uses `@template` on the class plus `@extends`:

```javascript
/**
 * @template T
 * @extends {Array<T>}
 */
class SortableList extends Array {
  // ...
}
```

## React Component (Plain JS/JSX)

Without a TS `interface` for props, destructure with a `@param {object}`
block and one `@param` entry per prop (dotted `props.name` form):

```javascript
/**
 * A customizable button component.
 *
 * @param {object} props
 * @param {'primary' | 'secondary' | 'outline' | 'ghost'} [props.variant='primary'] - The visual style variant
 * @param {'sm' | 'md' | 'lg'} [props.size='md'] - The size of the button
 * @param {boolean} [props.loading=false] - Whether the button is in a loading state
 * @returns {JSX.Element} The rendered button element
 */
function Button({
  variant = 'primary',
  size = 'md',
  loading,
  children,
  ...props
}) {
  // Implementation
}
```

## Syntax That Looks Right But Isn't

- `{{ a: string, b: number= }}` -- postfix `=` for an optional property
  inside an inline object-literal type doesn't work; use `?` on the
  property name instead: `{{ a: string, b?: number }}`. (`=` _is_ valid on
  a standalone `@property {number=} prop` line -- just not inside `{{ }}`.)
- `@type {?number}` / `@type {!number}` -- `!Type` has no effect at all;
  `?Type` means `Type | null` only when `strictNullChecks` is on, and is
  just `Type` when it's off. Write the union directly instead:
  `number | null`.

## JavaScript-only tags

Same TypeScript parser as `.ts` files, but these only carry meaning in
`.js`/`.jsx` -- a `.ts` file already expresses this through its own
syntax, so they render as inert no-ops there:

```javascript
/**
 * @type {string}
 *
 * @typedef {Object} Name
 * @property {string} field - Field description
 *
 * @callback CallbackName
 * @param {string} arg
 * @returns {boolean}
 *
 * @enum {string}
 * @extends {Base<T>}
 * @implements {Interface}
 * @constructor
 * @this {Context}
 * @satisfies {Type}
 */
```
