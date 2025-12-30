# Imports & Exports

Module organization rules from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Import Variants](#import-variants)
- [Import Paths](#import-paths)
- [Named vs Namespace Imports](#named-vs-namespace-imports)
- [Export Rules](#export-rules)
- [Type Imports](#type-imports)
- [Module Organization](#module-organization)
- [Container Classes](#container-classes)
- [Renaming Imports](#renaming-imports)

## Import Variants

| Type        | Example                         | Usage                                |
| ----------- | ------------------------------- | ------------------------------------ |
| Module      | `import * as foo from '...'`    | TypeScript imports                   |
| Named       | `import {SomeThing} from '...'` | TypeScript imports                   |
| Default     | `import SomeThing from '...'`   | External code requiring it only      |
| Side-effect | `import '...'`                  | Libraries for initialization effects |

## Import Paths

> "TypeScript code _must_ use paths to import other TypeScript code. Paths _may_ be relative, i.e. starting with `.` or `..`, or rooted at the base directory."

> "Code _should_ use relative imports (`./foo`) rather than absolute imports `path/to/foo` when referring to files within the same (logical) project."

> "Consider limiting the number of parent steps (`../../../`) as those can make module and path structures hard to understand."

## Named vs Namespace Imports

> "Prefer named imports for symbols used frequently in a file or for symbols that have clear names."

> "Prefer namespace imports when using many different symbols from large APIs."

```typescript
// Named - for frequently used, clear symbols
import { Component, OnInit } from '@angular/core';

// Namespace - for many symbols from large APIs
import * as rxjs from 'rxjs';
```

## Export Rules

> "Use named exports in all code: `export class Foo { ... }`"

> "Do not use default exports. This ensures that all imports follow a uniform pattern."

> "Only export symbols that are used outside of the module. Generally minimize the exported API surface of modules."

> "Mutable exports can create hard to understand and debug code...`export let` is not allowed."

```typescript
// Correct
export class Foo {}
export function bar() {}
export const FOO = 1;

// Wrong - default export
export default class Foo {}

// Wrong - mutable export
export let counter = 0;
```

## Type Imports

> "You may use `import type {...}` when you use the imported symbol only as a type. Use regular imports for values."

```typescript
import type { Foo } from './foo';
import { Bar } from './foo';
```

> "Use `export type` when re-exporting a type, e.g.: `export type {AnInterface} from './foo';`"

## Module Organization

> "Your code _must_ refer to code in other files using imports and exports of the form `import {foo} from 'bar';`"

> "Your code _must not_ use the `namespace Foo { ... }` construct."

> "Code _must not_ use `require` (as in `import x = require('...');`) for imports. Use ES6 module syntax."

## Container Classes

> "Do not create container classes with static methods or properties for the sake of namespacing."

```typescript
// Wrong
export class Container {
  static FOO = 1;
  static bar() {
    return 1;
  }
}

// Correct
export const FOO = 1;
export function bar() {
  return 1;
}
```

## Renaming Imports

Use renaming to:

- Avoid collisions
- Handle generated names
- Improve clarity for unclear symbol names
