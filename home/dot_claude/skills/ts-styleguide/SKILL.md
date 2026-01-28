---
name: ts-styleguide
description: >
  This skill should be used when the user asks to "write TypeScript code",
  "review TypeScript style", "refactor TypeScript", "create a type", "define an interface",
  "use discriminated unions", "add const assertion", "name a variable", "name a function",
  "organize imports", "structure a React component", "write tests", or discusses
  TypeScript conventions, naming patterns, or code organization.
version: 1.0.0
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
- [ ] **Code organized by feature** with collocated related code

## Core Principles

### Types: Keep Narrow

- Explicitly declare types only when it helps narrow them
- Use `unknown` instead of `any`
- Avoid type assertions (`as`) and non-null assertion operator (postfix !)
- Use `@ts-expect-error` with description, never `@ts-ignore`
- Prefer `type` over `interface` for consistency
- Use `import type` for type-only imports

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

- Single responsibility, stateless, pure
- Use single object argument for multiple parameters
- Prefer required args, use discriminated unions to eliminate optionals
- Explicit return types for public APIs, inference for internal logic

### Variables

- **Locals**: camelCase (`products`, `isDisabled`)
- **Booleans**: prefix with `is`, `has`, `should`, `can`
- **Constants**: SCREAMING_SNAKE_CASE with `as const`
- **Enums**: Avoid. Use literal types or const assertions instead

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

**`references/types.md`** (comprehensive, ~500 lines)
Load when: creating types, using discriminated unions, working with `satisfies`, handling `unknown`/`any`, suppressing errors, or configuring type imports.

- Search patterns: `Discriminated Union`, `Template Literal`, `as const satisfies`, `Type Inference`, `Type Definition`

**`references/functions.md`**
Load when: designing function signatures, choosing between multiple args vs object arg, or defining return types.

**`references/variables.md`**
Load when: declaring constants, replacing enums, choosing between `null`/`undefined`, or using const assertions.

**`references/naming.md`**
Load when: naming variables/functions/types, writing comments, using TSDoc, or configuring naming ESLint rules.

**`references/source-organization.md`**
Load when: structuring project directories, configuring imports, or setting up a monorepo.

**`references/react-appendix.md`**
Load when: designing React component props, choosing component types (Container/UI), or managing state.

**`references/tests-appendix.md`**
Load when: writing test descriptions, following AAA pattern, or configuring test tooling.

## How to Use This Skill

1. **Quick review**: Use the checklist above to verify code against conventions
2. **Writing code**: Apply Core Principles; load relevant reference for detailed examples
3. **Code review**: Check against checklist; consult references for specific violations
4. **ESLint setup**: Copy rules from ESLint Rules section; see references for rule rationale

---

_Adapted from [TypeScript Style Guide](https://github.com/mkosir/typescript-style-guide) by Marko Kosir (MIT License)_
