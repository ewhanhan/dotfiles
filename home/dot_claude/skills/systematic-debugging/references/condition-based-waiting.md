# Condition-Based Waiting

## Table of Contents

- [Purpose](#purpose)
- [When to Use](#when-to-use)
- [The Problem with Arbitrary Waits](#the-problem-with-arbitrary-waits)
- [The Solution: Poll for Conditions](#the-solution-poll-for-conditions)
- [Implementation Pattern](#implementation-pattern)
- [Choosing Timeout and Interval](#choosing-timeout-and-interval)
- [Common Patterns](#common-patterns)
- [Anti-Patterns](#anti-patterns)
- [When Arbitrary Waits Are OK](#when-arbitrary-waits-are-ok)
- [Related](#related)

## Purpose

Replace arbitrary `sleep()` timeouts with polling for actual conditions. Arbitrary waits are fragile and hide real timing issues.

## When to Use

- Debugging flaky tests that fail intermittently
- Race conditions where timing varies between runs
- Integration tests waiting for resources to be ready
- CI/CD pipelines with variable startup times
- Any code using `sleep()` followed by a check

## The Problem with Arbitrary Waits

```typescript
// BAD: Arbitrary timeout
await sleep(5000); // "Should be enough time"
const result = await checkResource();
```

Problems:

- **Too short:** Fails intermittently under load
- **Too long:** Wastes time on every run
- **Hides issues:** Masks the real timing dependency

## The Solution: Poll for Conditions

```typescript
// GOOD: Wait for actual condition
const result = await waitFor(() => checkResource(), {
  timeout: 30000,
  interval: 500,
});
```

## Implementation Pattern

### Generic Wait Helper

```typescript
interface WaitOptions {
  timeout: number; // Max time to wait
  interval: number; // Time between checks
  timeoutMessage?: string;
}

async function waitFor<T>(
  condition: () => Promise<T | null | false>,
  options: WaitOptions,
): Promise<T> {
  const { timeout, interval, timeoutMessage } = options;
  const startTime = Date.now();

  while (Date.now() - startTime < timeout) {
    const result = await condition();
    if (result) {
      return result;
    }
    await sleep(interval);
  }

  throw new Error(timeoutMessage ?? `Condition not met within ${timeout}ms`);
}
```

### Usage Examples

#### Wait for Resource to Exist

```typescript
// Instead of: await sleep(5000);
const resource = await waitFor(
  async () => {
    const res = await api.getResource(id);
    return res.status === 200 ? res.data : null;
  },
  {
    timeout: 30000,
    interval: 1000,
    timeoutMessage: `Resource ${id} not found within 30s`,
  },
);
```

#### Wait for Process to Complete

```typescript
const completed = await waitFor(
  async () => {
    const status = await getJobStatus(jobId);
    return status === 'completed' ? true : null;
  },
  { timeout: 60000, interval: 2000 },
);
```

#### Wait for Element in UI Tests

```typescript
const element = await waitFor(() => page.$('.my-element'), {
  timeout: 10000,
  interval: 100,
});
```

## Choosing Timeout and Interval

| Scenario       | Timeout | Interval | Rationale                  |
| -------------- | ------- | -------- | -------------------------- |
| UI element     | 10-30s  | 100ms    | Fast feedback needed       |
| API resource   | 30-60s  | 1-2s     | Don't hammer API           |
| Background job | 2-5min  | 5-10s    | Jobs take time             |
| CI/CD step     | 5-15min | 10-30s   | Infrastructure variability |

## Common Patterns

### Wait for File

```typescript
async function waitForFile(path: string, timeout = 30000) {
  return waitFor(
    async () => {
      try {
        await fs.access(path);
        return true;
      } catch {
        return null;
      }
    },
    { timeout, interval: 500 },
  );
}
```

### Wait for Port

```typescript
async function waitForPort(port: number, timeout = 30000) {
  return waitFor(
    async () => {
      try {
        const socket = new net.Socket();
        await new Promise((resolve, reject) => {
          socket.connect(port, '127.0.0.1', resolve);
          socket.on('error', reject);
        });
        socket.destroy();
        return true;
      } catch {
        return null;
      }
    },
    { timeout, interval: 1000 },
  );
}
```

### Wait with Logging

```typescript
async function waitForWithLogging<T>(
  name: string,
  condition: () => Promise<T | null>,
  options: WaitOptions,
): Promise<T> {
  console.log(`Waiting for: ${name}`);
  const startTime = Date.now();

  try {
    const result = await waitFor(condition, options);
    console.log(`${name}: completed in ${Date.now() - startTime}ms`);
    return result;
  } catch (error) {
    console.log(`${name}: timed out after ${Date.now() - startTime}ms`);
    throw error;
  }
}
```

## Anti-Patterns

### DON'T: Sleep Then Check Once

```typescript
// BAD
await sleep(5000);
const result = await check(); // Might still fail
```

### DON'T: Tight Loop Without Delay

```typescript
// BAD - hammers the resource
while (!(await check())) {
  // No delay, CPU spin
}
```

### DON'T: Silent Timeout

```typescript
// BAD - hides failures
try {
  await waitFor(condition, { timeout: 5000 });
} catch {
  // Silently continue - now have undefined behavior
}
```

## When Arbitrary Waits Are OK

Rare cases where fixed delays are acceptable:

1. **Rate limiting:** Forced delay between API calls
2. **Human-visible feedback:** UI animations
3. **Debouncing:** Intentional delay before action

Even then, document why:

```typescript
// Rate limit: API allows max 10 requests/second
await sleep(100);
```

## Related

**Main process**: See [the main skill](../SKILL.md) for systematic debugging methodology
**Diagnostic instrumentation**: See [diagnostic instrumentation](diagnostic-instrumentation.md) for logging to understand timing issues
