---
name: writing-jsdocs
description: INVOKE THIS SKILL when documenting ANY TypeScript or JavaScript code with JSDoc comments.
---

# JSDoc TypeScript & JavaScript Documentation

Create comprehensive inline documentation for TypeScript and JavaScript
codebases using JSDoc comments that render correctly in VS Code hover and
IntelliSense.

## Core Workflow

1. **Document functions**: Parameters, returns, examples
2. **Document types**: Interfaces, types, enums
3. **Add descriptions**: Purpose and usage
4. **Include examples**: Code samples

Documentation that's confidently wrong is worse than none -- it gets
trusted without a second look, where missing docs at least send a reader
to the source. A self-evident function needs no extra work: the
implementation already is the ground truth, and a plausible one-line
description is correct on the first pass. For anything else -- non-obvious
behavior, a function other code already depends on, or a third-party
library's shape -- ground the doc before writing it: read the real
implementation past the signature, check how it's actually called if it
already has callers, and check the library's real installed types rather
than recall. Treat an existing comment as a claim to verify, not a
template to copy forward -- stale docs are usually how this problem
starts.

This applies to both `.ts`/`.tsx` and `.js`/`.jsx` files -- the tag set is
shared, but which tags carry type information differs. A `.ts` file already
states every type in the code itself (`price: number`), so `@param` and
`@returns` stay bare descriptions there. A `.js` file has no type syntax of
its own, so the type has to live inside the tag (`@param {number} price`)
or VS Code's hover has nothing to show. Everything below is `.ts`/`.tsx` --
for `.js`/`.jsx` files, read `references/javascript.md` instead.

Tags below are restricted to what TypeScript's own JSDoc parser recognizes
(rendered specially by VS Code hover/IntelliSense), plus plain descriptive
JSDoc tags that read fine as text. TSDoc-only tags (`@typeParam`,
`@remarks`, `@alpha`, `@beta`, `@internal`, `@virtual`, `@sealed`,
`@eventProperty`, `@defaultValue`) are excluded: they're meaningless
without a TypeDoc/API Extractor pipeline, which this repo doesn't have,
and VS Code renders them as inert, unstyled text, indistinguishable from a
typo'd tag.

`@memberof`, `@yields`, and `@member` are excluded for a different reason:
real JSDoc tags, but TypeScript's compiler has open bugs against all
three, so they render as nothing -- in `.ts` or `.js` alike.

**Never write a literal `@word` sequence inside free-text description
prose.** JSDoc's parser treats any `@word` as a new tag boundary regardless
of where it appears, including mid-sentence -- it will silently truncate
the current tag and start parsing a bogus one from that point on.

## Function Documentation

### Basic Function

````typescript
/**
 * Calculates the total price including tax.
 *
 * @param price - The base price before tax
 * @param taxRate - The tax rate as a decimal (e.g., 0.08 for 8%)
 * @returns The total price including tax
 *
 * @example
 * ```typescript
 * const total = calculateTotal(100, 0.08);
 * console.log(total); // 108
 * ```
 */
export function calculateTotal(price: number, taxRate: number): number {
  return price * (1 + taxRate);
}
````

### Async Function

````typescript
/**
 * Fetches user data from the API.
 *
 * @param userId - The unique identifier of the user
 * @param options - Optional configuration for the request
 * @returns A promise that resolves to the user data
 *
 * @throws {NotFoundError} When the user doesn't exist
 * @throws {NetworkError} When the request fails
 *
 * @example
 * ```typescript
 * try {
 *   const user = await fetchUser('user-123');
 *   console.log(user.name);
 * } catch (error) {
 *   if (error instanceof NotFoundError) {
 *     console.log('User not found');
 *   }
 * }
 * ```
 */
export async function fetchUser(
  userId: string,
  options?: FetchOptions,
): Promise<User> {
  const response = await fetch(`/api/users/${userId}`, options);

  if (response.status === 404) {
    throw new NotFoundError(`User ${userId} not found`);
  }

  if (!response.ok) {
    throw new NetworkError('Failed to fetch user');
  }

  return response.json();
}
````

### Generic Function

````typescript
/**
 * Filters an array based on a predicate function.
 *
 * @template T - The type of elements in the array
 * @param array - The array to filter
 * @param predicate - A function that returns true for elements to keep
 * @returns A new array containing only elements that pass the predicate
 *
 * @example
 * ```typescript
 * const numbers = [1, 2, 3, 4, 5];
 * const evens = filterArray(numbers, n => n % 2 === 0);
 * // evens: [2, 4]
 * ```
 */
export function filterArray<T>(
  array: T[],
  predicate: (item: T, index: number) => boolean,
): T[] {
  return array.filter(predicate);
}
````

### Overloaded Function

```typescript
/**
 * Formats a value for display.
 *
 * @param value - The value to format
 * @returns The formatted string
 */
export function format(value: number): string;
/**
 * Formats a value with a specific format string.
 *
 * @param value - The value to format
 * @param formatStr - The format string (e.g., 'currency', 'percent')
 * @returns The formatted string
 */
export function format(value: number, formatStr: string): string;
/**
 * Implementation signature; the overloads above declare the public API.
 */
export function format(value: number, formatStr?: string): string {
  if (formatStr === 'currency') {
    return `$${value.toFixed(2)}`;
  }
  if (formatStr === 'percent') {
    return `${(value * 100).toFixed(1)}%`;
  }
  return value.toString();
}
```

## Interface Documentation

````typescript
/**
 * Represents a user in the system.
 *
 * @example
 * ```typescript
 * const user: User = {
 *   id: 'user-123',
 *   email: 'john@example.com',
 *   name: 'John Doe',
 *   role: 'admin',
 *   createdAt: new Date(),
 * };
 * ```
 */
export interface User {
  /**
   * The unique identifier for the user.
   * @example 'user-123'
   */
  id: string;

  /**
   * The user's email address.
   * @example 'john@example.com'
   */
  email: string;

  /**
   * The user's display name.
   * @example 'John Doe'
   */
  name: string;

  /**
   * The user's role in the system.
   * @default 'user'
   */
  role: 'admin' | 'user' | 'guest';

  /**
   * When the user account was created.
   */
  createdAt: Date;

  /**
   * When the user account was last updated.
   */
  updatedAt?: Date;

  /**
   * The user's profile settings.
   * @see {@link UserProfile}
   */
  profile?: UserProfile;
}

/**
 * User profile configuration.
 */
export interface UserProfile {
  /** URL to the user's avatar image */
  avatarUrl?: string;

  /** User's preferred language code (e.g., 'en', 'es') */
  language: string;

  /** User's timezone (e.g., 'America/New_York') */
  timezone: string;

  /** User notification preferences */
  notifications: NotificationSettings;
}
````

## Type Documentation

````typescript
/**
 * HTTP methods supported by the API.
 */
export type HttpMethod = 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE';

/**
 * Configuration options for API requests.
 *
 * @template TBody - The type of the request body
 */
export type RequestConfig<TBody = unknown> = {
  /** HTTP method to use */
  method: HttpMethod;

  /** Request headers */
  headers?: Record<string, string>;

  /** Request body (for POST, PUT, PATCH) */
  body?: TBody;

  /** Request timeout in milliseconds */
  timeout?: number;

  /** Number of retry attempts on failure */
  retries?: number;
};

/**
 * Result type for operations that can fail.
 *
 * @template T - The type of the success value
 * @template E - The type of the error value
 *
 * @example
 * ```typescript
 * function divide(a: number, b: number): Result<number, string> {
 *   if (b === 0) {
 *     return { success: false, error: 'Division by zero' };
 *   }
 *   return { success: true, data: a / b };
 * }
 * ```
 */
export type Result<T, E = Error> =
  { success: true; data: T } | { success: false; error: E };
````

## Class Documentation

````typescript
/**
 * A client for interacting with the API.
 *
 * This client handles authentication, retries, and error handling
 * automatically. Use the {@link ApiClient.create} factory method
 * to create an instance.
 *
 * @example
 * ```typescript
 * const client = ApiClient.create({
 *   baseUrl: 'https://api.example.com',
 *   apiKey: process.env.API_KEY,
 * });
 *
 * const users = await client.get<User[]>('/users');
 * ```
 */
export class ApiClient {
  /**
   * The base URL for all API requests.
   */
  readonly baseUrl: string;

  /**
   * Creates a new ApiClient instance.
   *
   * @param config - The client configuration
   * @returns A new ApiClient instance
   *
   * @example
   * ```typescript
   * const client = ApiClient.create({ baseUrl: 'https://api.example.com' });
   * ```
   */
  static create(config: ApiClientConfig): ApiClient {
    return new ApiClient(config);
  }

  private constructor(private config: ApiClientConfig) {
    this.baseUrl = config.baseUrl;
  }

  /**
   * Performs a GET request.
   *
   * @template T - The expected response type
   * @param endpoint - The API endpoint (relative to baseUrl)
   * @param options - Optional request configuration
   * @returns A promise that resolves to the response data
   *
   * @throws {ApiError} When the request fails
   *
   * @example
   * ```typescript
   * interface User { id: string; name: string; }
   * const users = await client.get<User[]>('/users');
   * ```
   */
  async get<T>(endpoint: string, options?: RequestOptions): Promise<T> {
    return this.request<T>('GET', endpoint, options);
  }

  /**
   * Performs a POST request.
   *
   * @template T - The expected response type
   * @template TBody - The request body type
   * @param endpoint - The API endpoint
   * @param body - The request body
   * @param options - Optional request configuration
   * @returns A promise that resolves to the response data
   */
  async post<T, TBody = unknown>(
    endpoint: string,
    body: TBody,
    options?: RequestOptions,
  ): Promise<T> {
    return this.request<T>('POST', endpoint, { ...options, body });
  }

  private async request<T>(
    method: HttpMethod,
    endpoint: string,
    options?: RequestOptions,
  ): Promise<T> {
    // Implementation
  }
}
````

## Enum Documentation

```typescript
/**
 * Status codes for order processing.
 *
 * Orders progress through these statuses in sequence,
 * though they may skip directly to `Cancelled` from any state.
 */
export enum OrderStatus {
  /** Order has been created but not yet processed */
  Pending = 'pending',

  /** Payment has been received and order is being prepared */
  Processing = 'processing',

  /** Order has been shipped to the customer */
  Shipped = 'shipped',

  /** Order has been delivered to the customer */
  Delivered = 'delivered',

  /** Order has been cancelled */
  Cancelled = 'cancelled',

  /** Order has been returned by the customer */
  Returned = 'returned',
}
```

## React Component Documentation

````typescript
/**
 * A customizable button component.
 *
 * This button supports multiple variants, sizes, and states.
 * It is fully accessible and supports keyboard navigation.
 *
 * @example
 * ```tsx
 * // Basic usage
 * <Button onClick={handleClick}>Click me</Button>
 *
 * // With variant and size
 * <Button variant="secondary" size="lg">
 *   Large Secondary Button
 * </Button>
 *
 * // Loading state
 * <Button loading>Submitting...</Button>
 * ```
 */
export interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  /**
   * The visual style variant.
   * @default 'primary'
   */
  variant?: 'primary' | 'secondary' | 'outline' | 'ghost';

  /**
   * The size of the button.
   * @default 'md'
   */
  size?: 'sm' | 'md' | 'lg';

  /**
   * Whether the button is in a loading state.
   * When true, the button is disabled and shows a spinner.
   * @default false
   */
  loading?: boolean;

  /**
   * Icon to display before the button text.
   */
  leftIcon?: React.ReactNode;

  /**
   * Icon to display after the button text.
   */
  rightIcon?: React.ReactNode;
}

/**
 * A customizable button component.
 *
 * @param props - The component props
 * @returns The rendered button element
 *
 * @see {@link ButtonProps} for available props
 */
export const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(
  ({ variant = 'primary', size = 'md', loading, children, ...props }, ref) => {
    // Implementation
  },
);

Button.displayName = 'Button';
````

## JavaScript Documentation

For `.js`/`.jsx` files (no TypeScript compiler), read
`references/javascript.md` -- same tags, but since a plain `.js` file has
no native type syntax, every type has to live inside the JSDoc comment
itself (`@param {number} price` instead of a bare description), and a few
extra tags (`@typedef`, `@callback`, `@enum`, ...) only do something there.

## JSDoc Tags Reference

Two groups here (`.ts`/`.tsx`); JS-only tags are in
`references/javascript.md`. Prefer the first group -- it drives real
hover/IntelliSense behavior; the second is fine for descriptive text but
gets no special treatment. Nothing outside these two groups plus the
JS-only set -- see the excluded-tag list under Core Workflow above.

**Recognized in both `.ts` and `.js`** (drives hover/IntelliSense behavior
-- type merging, generics, overrides, deprecation strikethrough, access
filtering):

```typescript
/**
 * Summary description.
 *
 * @param name - Parameter description
 * @template T - Type parameter description
 * @returns Return value description
 *
 * @deprecated Use `newFunction` instead
 * @override
 * @readonly
 * @public | @private | @protected
 *
 * @see {@link RelatedItem} for related documentation
 * @see {@link https://example.com|External link}
 */
```

**Plain JSDoc tags** (real per the JSDoc spec, render as readable text in
hover, but TypeScript doesn't parse their contents):

````typescript
/**
 * @throws {ErrorType} When error condition
 *
 * @example
 * ```typescript
 * // Example code
 * ```
 *
 * @default default value
 * @since 1.0.0
 * @version 2.0.0
 */
````

## References

Check doc references when unsure:

- [JSDoc](https://jsdoc.app/)
- [JSDoc reference](https://www.typescriptlang.org/docs/handbook/jsdoc-supported-types.html)
