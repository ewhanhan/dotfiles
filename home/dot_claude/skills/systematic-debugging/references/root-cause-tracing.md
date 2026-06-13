# Root Cause Tracing

## Table of Contents

- [Purpose](#purpose)
- [When to Use](#when-to-use)
- [The Technique](#the-technique)
- [Step-by-Step Process](#step-by-step-process)
- [Tracing Commands](#tracing-commands)
- [Common Patterns](#common-patterns)
- [Anti-Patterns](#anti-patterns)
- [When Tracing Gets Complex](#when-tracing-gets-complex)
- [Related](#related)

## Purpose

Trace bugs backward through the call stack to find where the problem originates, rather than where it manifests.

## When to Use

- Error occurs deep in the call stack (not at the entry point)
- Stack trace shows the symptom but not the cause
- Null/undefined errors where the bad value came from elsewhere
- Type mismatches between expected and actual values
- Async timing issues where operations execute in wrong order

## The Technique

When you see an error deep in the call stack:

```
1. WHERE does the bad value come from?
   └── What called this function with this argument?

2. WHAT passed that value?
   └── Trace up the call stack

3. WHERE did that caller get it?
   └── Keep tracing until you find the source

4. FIX at the source, not the symptom
```

## Step-by-Step Process

### Step 1: Identify the Bad Value

Look at the error message. What value is wrong?

```typescript
// Error: Cannot read property 'name' of undefined
// The bad value: `user` is undefined
const name = user.name;
```

### Step 2: Find Where It Came From

```typescript
function processUser(user) {
  // <-- Who called this with undefined?
  const name = user.name; // Error here
}
```

### Step 3: Trace the Caller

```typescript
function handleRequest(data) {
  const user = data.user; // <-- Where does data.user come from?
  processUser(user);
}
```

### Step 4: Continue Tracing

```typescript
function parseResponse(response) {
  const data = JSON.parse(response.body); // <-- Is response.body valid JSON?
  handleRequest(data);
}
```

### Step 5: Find the Root

```typescript
async function fetchUser() {
  const response = await api.get('/user');
  // ROOT CAUSE: API returns empty body on 404, but we don't check status
  parseResponse(response);
}
```

## Tracing Commands

### Find All Callers

```bash
# Find all places that call the function
grep -rn "functionName(" --include="*.ts" .
```

### Trace Data Flow

```bash
# Find where variable is assigned
grep -rn "variableName =" --include="*.ts" .
```

### Check Git History

```bash
# When did this behavior change?
git log -p --follow -- path/to/file.ts
```

## Common Patterns

### Pattern: Null/Undefined Propagation

```
Error: Cannot read 'x' of undefined
↑
Value came from function return
↑
Function returned undefined because condition failed
↑
Condition failed because input was invalid
↑
ROOT: Input validation missing at API boundary
```

### Pattern: Type Mismatch

```
Error: Expected string, got number
↑
Value came from parsed JSON
↑
JSON field was number in response
↑
ROOT: API contract changed, client not updated
```

### Pattern: Async Timing

```
Error: Resource not found
↑
Query ran before insert completed
↑
await missing on insert call
↑
ROOT: Missing await in async function
```

## Anti-Patterns

### DON'T: Fix at Symptom

```typescript
// BAD: Adding null check where error occurs
function processUser(user) {
  if (!user) return; // <-- Masks the real problem
  const name = user.name;
}
```

### DO: Fix at Root

```typescript
// GOOD: Fix where data originates
async function fetchUser() {
  const response = await api.get('/user');
  if (response.status === 404) {
    throw new UserNotFoundError(); // <-- Proper error at source
  }
  parseResponse(response);
}
```

## When Tracing Gets Complex

If the call stack is very deep:

1. **Add temporary logging** at suspected points
2. **Use debugger breakpoints** to step through
3. **Binary search** - add logging at middle of stack, narrow down
4. **Check git blame** - when did this code last change?

## Related

**Main process**: See [the main skill](../SKILL.md) for systematic debugging methodology (Phase 1: Root Cause Investigation)
**Diagnostic instrumentation**: See [diagnostic instrumentation](diagnostic-instrumentation.md) for logging at component boundaries
