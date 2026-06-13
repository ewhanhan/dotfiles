---
name: ts-styleguide
description: >
  Provide TypeScript and React conventions, best practices, and style guidance for
  writing consistent, type-safe code. Use when users are writing, reviewing, or
  refactoring
  TypeScript code; creating types, interfaces, or discriminated unions; naming
  variables, functions, or components; organizing imports or project structure;
  designing React component props or state; replacing enums; handling
  null/undefined; setting up ESLint for TypeScript; or working in any TypeScript
  codebase. Also triggers when writing or reviewing code in a TypeScript or
  React + TypeScript project, even if TypeScript conventions aren't explicitly
  mentioned.
---

# TypeScript Style Guide

Concise conventions and best practices for consistent, maintainable TypeScript code.

## Quick Reference Checklist

When writing or reviewing TypeScript, verify:

- [ ] **Const assertions** used for type safety and immutability
- [ ] **Data immutability** with `Readonly` and `ReadonlyArray`
- [ ] **Required properties** preferred over optional (use discriminated unions when needed)
- [ ] **Discriminated unions** embraced for complex state
- [ ] **Type assertions** avoided in favor of proper type definitions
- [ ] **Functions** are pure, stateless, single responsibility
- [ ] **Naming conventions** consistent and readable
- [ ] **Named exports** used (no default exports)
- [ ] **Comments** explain "why", not "what" — no section dividers or obvious annotations
- [ ] **Code organized by feature** with collocated related code

## Core Principles

### Types: Keep Narrow

- Explicitly declare types only when it helps narrow them -- let TypeScript infer where it can, but add annotations when inference produces a type that's wider than intended
- Use `unknown` instead of `any` -- `any` disables type checking entirely, while `unknown` forces safe narrowing before use
- Avoid type assertions (`as`) and non-null assertion operator (postfix `!`) -- they silence the compiler and shift errors to runtime
- Use `@ts-expect-error` with description, never `@ts-ignore` -- `@ts-expect-error` alerts you when the suppressed error is fixed, while `@ts-ignore` silently lingers
- Prefer `type` over `interface` -- keeps definitions consistent across unions, intersections, and aliases; use `interface` only when you need declaration merging
- Use `import type` for type-only imports -- ensures types are erased at build time and prevents unnecessary runtime bundling

### Discriminated Unions

The most important TypeScript feature. Use to eliminate optional properties, enable exhaustiveness checking, and model complex state clearly.

```ts
// ✅ Discriminated union with required properties
type StatusSuccess = { status: 'success'; data: Products; title: string };
type StatusLoading = { status: 'loading'; time: number };
type StatusError = { status: 'error'; error: string };
type Status = StatusSuccess | StatusLoading | StatusError;
```

### Const Assertions

Use `as const` for immutability and type narrowing. Combine with `satisfies` for type validation:

```ts
// ✅ Immutable constant with type validation
const ROLES = ['admin', 'editor'] as const satisfies ReadonlyArray<UserRole>;
```

### Functions

- Single responsibility, stateless, pure -- easier to test (pass args, check return value) and reason about
- Use single object argument for multiple parameters -- named properties are self-documenting and order-independent
- Prefer required args, use discriminated unions to eliminate optionals -- reduces ambiguous states and optional chaining
- Explicit return types for public APIs, inference for internal logic -- catches accidental breaking changes at boundaries while keeping internals lean

### Variables

- **Locals**: camelCase (`products`, `isDisabled`)
- **Booleans**: prefix with `is`, `has`, `should`, `can` -- reads as a question, making conditionals self-documenting
- **Constants**: SCREAMING_SNAKE_CASE with `as const` -- `as const` narrows to literal types and makes objects/arrays readonly
- **Enums**: Avoid -- they generate runtime code, have quirks with reverse mappings, and are blocked by `--erasableSyntaxOnly`. Use literal types or const assertions instead

## Naming Conventions

| Element    | Convention        | Example                 |
| ---------- | ----------------- | ----------------------- |
| Variables  | camelCase         | `userCount`             |
| Booleans   | is/has prefix     | `isActive`, `hasError`  |
| Constants  | UPPER_SNAKE       | `MAX_RETRIES`           |
| Functions  | camelCase         | `getUserById`           |
| Types      | PascalCase        | `UserProfile`           |
| Generics   | T + PascalCase    | `TRequest`, `TResponse` |
| Components | PascalCase        | `UserCard`              |
| Props      | Component + Props | `UserCardProps`         |
| Handlers   | handle + Event    | `handleClick`           |
| Callbacks  | on + Event        | `onClick`               |

## Comments

- Only comment the "why", never the "what" or "how" -- the code should speak for itself through expressive names
- Don't add section dividers (`// === TYPES ===`), file-level summaries, or obvious annotations -- a senior developer reading the code doesn't need them
- Use comments for: non-obvious context, workarounds, TODOs with issue links, and TSDoc on public APIs

## Source Organization

- Organize by feature, not by type
- Collocate related code
- Relative imports for same-feature files
- Absolute imports (`@common/utils`) for cross-feature
- Auto-sort imports with tooling

## ESLint Rules

Key rules to enforce these conventions:

```jsonc
{
  "@typescript-eslint/switch-exhaustiveness-check": "error",
  "@typescript-eslint/consistent-type-definitions": ["error", "type"],
  "@typescript-eslint/consistent-type-imports": "error",
  "@typescript-eslint/array-type": ["error", { "default": "generic" }],
  "@typescript-eslint/naming-convention": [
    "error",
    {
      "selector": "variable",
      "types": ["boolean"],
      "format": ["PascalCase"],
      "prefix": ["is", "has", "should", "can", "are", "did", "will"],
    },
    { "selector": "typeAlias", "format": ["PascalCase"] },
    {
      "selector": "typeParameter",
      "custom": { "regex": "^T[A-Z]", "match": true },
    },
  ],
  "import/no-default-export": "error",
  "no-restricted-syntax": [
    "error",
    {
      "selector": "TSEnumDeclaration",
      "message": "Use literal types or const assertions",
    },
  ],
  "react/jsx-handler-names": [
    "error",
    { "eventHandlerPrefix": "handle", "eventHandlerPropPrefix": "on" },
  ],
  "vitest/valid-title": ["error", { "mustMatch": { "it": "should.*when" } }],
}
```

## Reference Files

Load reference files based on the task at hand. Each contains detailed patterns, code examples, and ESLint rules.

### When to Load Each Reference

**[types](references/types.md)**
Load when: creating types, using discriminated unions, working with `satisfies`, handling `unknown`/`any`, suppressing type errors, configuring type imports, choosing `type` vs `interface`, using template literal types, defining array types with generic syntax, or generating types from API contracts.

**[functions](references/functions.md)**
Load when: designing function signatures, choosing between multiple args vs object arg, using discriminated union args, or deciding when to add explicit return types.

**[variables](references/variables.md)**
Load when: declaring constants with `as const`, replacing enums with literal types or const assertions, choosing between `null`/`undefined`, or replacing boolean flags with type unions.

**[naming](references/naming.md)** — covers **naming conventions** for all code elements
Load when: naming variables, functions, types, or generics; choosing named vs default exports; handling abbreviations/acronyms; naming React components, prop types, callback props, or hooks; writing comments or TSDoc; or configuring naming ESLint rules.

**[source organization](references/source-organization.md)**
Load when: structuring project directories by feature, configuring relative vs absolute imports, or setting up a monorepo project layout.

**[React appendix](references/react-appendix.md)** — covers React **component architecture and prop design**
Load when: designing React component props (required vs optional, discriminated props), choosing component types (Container/UI/design system), managing state and data flow, using compound components, avoiding props-to-state anti-patterns, choosing against `React.FC`, or deciding data fetching patterns.

**[tests appendix](references/tests-appendix.md)**
Load when: writing test descriptions (`should...when`), following AAA pattern, deciding what to test vs skip, configuring test tooling (Vitest/Playwright), evaluating snapshot test tradeoffs, or ensuring test isolation.

## How to Use This Skill

1. **Quick review**: Use the checklist above to verify code against conventions
2. **Writing code**: Apply Core Principles; load relevant reference for detailed examples
3. **Code review**: Check against checklist; consult references for specific violations
4. **ESLint setup**: Copy rules from ESLint Rules section; see references for rule rationale

---

_Adapted from [TypeScript Style Guide](https://github.com/mkosir/typescript-style-guide) by Marko Kosir (MIT License)_
