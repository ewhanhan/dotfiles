# Naming Conventions

Rules for identifiers, casing, and naming patterns from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Identifier Rules

> "Identifiers _must_ use only ASCII letters, digits, underscores (for constants and structured test method names), and (rarely) the '$' sign."

> "Do not use trailing or leading underscores for private properties or methods."

> "Do not use the `opt_` prefix for optional parameters."

> "Identifiers _should not_ generally use `$`, except when required by naming conventions for third party frameworks."

## Casing by Type

| Style            | Category                                                           |
| ---------------- | ------------------------------------------------------------------ |
| `UpperCamelCase` | class / interface / type / enum / decorator / type parameters      |
| `lowerCamelCase` | variable / parameter / function / method / property / module alias |
| `CONSTANT_CASE`  | global constant values, including enum values                      |

### Type Parameters

> Single uppercase character (`T`) or `UpperCamelCase`.

## Abbreviations

> "Treat abbreviations like acronyms in names as whole words, i.e. use `loadHttpUrl`, not `loadHTTPURL`"

**Exception:** Platform names like `XMLHttpRequest`.

## Descriptive Names

> "Names _must_ be descriptive and clear to a new reader. Do not use abbreviations that are ambiguous or unfamiliar to readers outside your project, and do not abbreviate by deleting letters within a word."

> "Variables that are in scope for 10 lines or fewer...may use short (e.g. single letter) variable names."

```typescript
// Good
errorCount; // No abbreviation
dnsConnectionIndex; // Known acronym

// Bad
nErr; // Ambiguous
wgcConnections; // Project-specific abbreviation
```

## Constants

> "**Immutable**: `CONSTANT_CASE` indicates that a value is _intended_ to not be changed"

> "Only symbols declared on the module level, static fields of module level classes, and values of module level enums, _may_ use `CONST_CASE`."

```typescript
const UNIT_SUFFIXES = {
  milliseconds: 'ms',
  seconds: 's',
};
```

Local variables always use `lowerCamelCase`, even if they are `const`.

## Test Names

> "Test method names in xUnit-style test frameworks _may_ be structured with `_` separators, e.g. `testX_whenY_doesZ()`."

## Module Aliases

> Module namespaces are `lowerCamelCase`; files are `snake_case`.

```typescript
import * as fooBar from './foo_bar';
```

**Exceptions:** jQuery (`$`) and Three.js (`THREE`).

## Aliases

Match source identifier format:

```typescript
const { BrewStateEnum } = SomeType;

class Teapot {
  readonly BrewStateEnum = BrewStateEnum;
}
```
