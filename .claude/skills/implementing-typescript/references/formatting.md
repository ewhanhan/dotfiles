# Formatting

Variable declarations, strings, comments, and general formatting rules from the [Google TypeScript Style Guide](https://google.github.io/styleguide/tsguide.html).

## Table of Contents

- [Variable Declarations](#variable-declarations)
- [String Literals](#string-literals)
- [Template Literals](#template-literals)
- [Number Literals](#number-literals)
- [Type Coercion](#type-coercion)
- [Comments](#comments)
- [Array Literals](#array-literals)
- [Object Literals](#object-literals)
- [Whitespace](#whitespace)
- [Source File Structure](#source-file-structure)

## Variable Declarations

> "Always use `const` or `let` to declare variables. Use `const` by default, unless a variable needs to be reassigned."

> "Never use `var`."

> "`const` and `let` are block scoped, like variables in most other languages. `var` in JavaScript is function scoped."

> "Variables _must not_ be used before their declaration."

> "Every local variable declaration declares only one variable: declarations such as `let a = 1, b = 2;` are not used."

```typescript
// Correct
const immutable = 'value';
let mutable = 'initial';

// Wrong
var x = 1;
let a = 1,
  b = 2;
```

## String Literals

> "Ordinary string literals are delimited with single quotes (`'`), rather than double quotes (`\"`)."

> "If a string contains a single quote character, consider using a template string to avoid having to escape the quote."

> "Do not use _line continuations_ (that is, ending a line inside a string literal with a backslash)."

```typescript
// Correct
const str = 'Hello, World';
const withQuote = `It's a nice day`;

// Wrong
const str = 'Hello, World';
const multiline =
  'This is a \
                   bad pattern';
```

## Template Literals

> "Use template literals (delimited with `` ` ``) over complex string concatenation, particularly if multiple string literals are involved."

> "Template literals may span multiple lines."

> "If a template literal spans multiple lines, it does not need to follow the indentation of the enclosing block."

```typescript
// Correct
const message = `Hello, ${name}!`;
const multiline = `
  This spans
  multiple lines
`;

// Wrong
const message = 'Hello, ' + name + '!';
```

## Number Literals

> "Numbers may be specified in decimal, hex, octal, or binary. Use exactly `0x`, `0o`, and `0b` prefixes, with lowercase letters."

```typescript
const decimal = 255;
const hex = 0xff;
const octal = 0o377;
const binary = 0b11111111;
```

## Type Coercion

> "TypeScript code _may_ use the `String()` and `Boolean()` (note: no `new`!) functions, string template literals, or `!!` to coerce types."

> "Code _must_ use `Number()` to parse numeric values, and _must_ check its return for `NaN` values explicitly."

> "Code _must not_ use unary plus (`+`) to coerce strings to numbers."

> "Code also _must not_ use `parseInt` or `parseFloat` to parse numbers, except for non-base-10 strings."

> "Use `Number()` followed by `Math.floor` or `Math.trunc` to parse integer numbers."

```typescript
// Correct
const str = String(value);
const bool = Boolean(value);
const bool2 = !!value;
const num = Number(input);
if (Number.isNaN(num)) {
  /* handle */
}

// Wrong
const num = +input;
const num = parseInt(input);
```

## Comments

> "Use `/** JSDoc */` comments for documentation, i.e. comments a user of the code should read."

> "Use `// line comments` for implementation comments, i.e. comments that only concern the implementation."

> "Multi-line comments are indented at the same level as the surrounding code."

> "They _must_ use multiple single-line comments (`//`-style), not block comment style (`/* */`)."

> "Comments are not enclosed in boxes drawn with asterisks or other characters."

```typescript
/** This function processes user data. */
function processUser(user: User) {
  // Implementation detail
  // that spans multiple lines
}
```

## Array Literals

> "Do not use the `Array()` constructor, with or without `new`."

> "Instead, always use bracket notation to initialize arrays, or `from` to initialize an `Array` with a certain size."

> "Do not define or use non-numeric properties on an array (other than `length`). Use a `Map` (or `Object`) instead."

```typescript
// Correct
const a = [1, 2, 3];
const b = Array.from<number>({ length: 5 }).fill(0);

// Wrong
const a = new Array(1, 2, 3);
```

## Object Literals

> "The `Object` constructor is disallowed. Use an object literal (`{}` or `{a: 0, b: 1, c: 2}`) instead."

> "Do not use unfiltered `for (... in ...)` statements."

## Whitespace

> "Source files are encoded in **UTF-8**."

> "Aside from the line terminator sequence, the ASCII horizontal space character (0x20) is the only whitespace character that appears anywhere in a source file."

> "All other whitespace characters in string literals are escaped."

## Source File Structure

Files consist of, **in order**:

1. Copyright information, if present
2. JSDoc with `@fileoverview`, if present
3. Imports, if present
4. The file's implementation

> "**Exactly one blank line** separates each section that is present."
