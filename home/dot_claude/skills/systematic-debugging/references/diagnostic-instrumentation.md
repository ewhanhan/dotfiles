# Diagnostic Instrumentation

## Table of Contents

- [Purpose](#purpose)
- [When to Use](#when-to-use)
- [The Pattern](#the-pattern)
- [Example: CI/CD Pipeline Debugging](#example-cicd-pipeline-debugging)
- [Example: API Request Debugging](#example-api-request-debugging)
- [Instrumentation Checklist](#instrumentation-checklist)
- [Safe Logging Practices](#safe-logging-practices)
- [Analyzing Results](#analyzing-results)
- [Cleanup](#cleanup)
- [Related](#related)

## Purpose

When debugging multi-component systems, add temporary diagnostic logging at component boundaries to identify WHERE the failure occurs before attempting fixes.

## When to Use

Systems with multiple components:

- CI → Build → Test → Deploy
- API → Service → Database
- Frontend → Backend → External API
- Request → Middleware → Handler → Response

## The Pattern

```
For EACH component boundary:
  1. Log what data ENTERS the component
  2. Log what data EXITS the component
  3. Verify environment/config at each layer

Run ONCE to gather evidence
THEN analyze to identify failing component
THEN investigate that specific component
```

## Example: CI/CD Pipeline Debugging

```yaml
# Layer 1: Workflow level
- name: Debug - Check secrets available
  run: |
    echo "=== Secrets in workflow ==="
    echo "SIGNING_CERT: ${SIGNING_CERT:+SET}${SIGNING_CERT:-UNSET}"
    echo "KEYCHAIN_PASSWORD: ${KEYCHAIN_PASSWORD:+SET}${KEYCHAIN_PASSWORD:-UNSET}"

# Layer 2: Build script
- name: Build
  run: |
    echo "=== Env vars in build script ==="
    env | grep -E "SIGNING|CERT|IDENTITY" || echo "No signing vars found"

    # Actual build
    ./build.sh

# Layer 3: Signing script
- name: Sign
  run: |
    echo "=== Keychain state ==="
    security list-keychains
    security find-identity -v

    echo "=== Attempting sign ==="
    codesign --sign "$IDENTITY" --verbose=4 "$APP"
```

**This reveals:** Which layer fails (e.g., secrets → workflow ✓, workflow → build ✗)

## Example: API Request Debugging

```typescript
// Layer 1: Request received
app.use((req, res, next) => {
  console.log('=== Request received ===');
  console.log('Path:', req.path);
  console.log('Headers:', JSON.stringify(req.headers, null, 2));
  console.log('Body:', JSON.stringify(req.body, null, 2));
  next();
});

// Layer 2: After auth middleware
const authMiddleware = (req, res, next) => {
  // ... auth logic ...
  console.log('=== After auth ===');
  console.log('User:', req.user);
  console.log('Authenticated:', !!req.user);
  next();
};

// Layer 3: In handler
const handler = async (req, res) => {
  console.log('=== In handler ===');
  console.log('Request user:', req.user?.id);

  const result = await service.process(req.body);

  console.log('=== Service result ===');
  console.log('Result:', JSON.stringify(result, null, 2));

  res.json(result);
};

// Layer 4: Database query
const service = {
  async process(data) {
    console.log('=== Service.process input ===');
    console.log('Data:', JSON.stringify(data, null, 2));

    const result = await db.query(sql, params);

    console.log('=== DB result ===');
    console.log('Rows:', result.rows.length);

    return result;
  },
};
```

## Instrumentation Checklist

For each component boundary, log:

| What to Log            | Why                         |
| ---------------------- | --------------------------- |
| Input data             | Verify correct data arrives |
| Environment variables  | Verify config propagates    |
| State before operation | Establish baseline          |
| State after operation  | Verify operation effect     |
| Exit value/return      | Verify correct output       |
| Error details (if any) | Capture failure info        |

## Safe Logging Practices

### DO: Redact Secrets

```bash
# Safe - shows presence, not value
echo "API_KEY: ${API_KEY:+SET}${API_KEY:-UNSET}"
echo "PASSWORD length: ${#PASSWORD}"
```

### DON'T: Log Secrets

```bash
# DANGEROUS - exposes secrets
echo "API_KEY: $API_KEY"  # Never do this
```

### DO: Structured Output

```typescript
console.log('=== Component: Auth ===');
console.log('Input:', { userId: req.body.userId });
console.log('Output:', { authenticated: true, role: 'admin' });
```

### DON'T: Unstructured Output

```typescript
console.log('got here'); // Useless
console.log(data); // No context
```

## Analyzing Results

After running with instrumentation:

1. **Find the break point**
   - Where does good data enter?
   - Where does bad data exit?
   - That component is the problem

2. **Remove instrumentation from other layers**
   - Focus on the failing component

3. **Add detailed instrumentation to failing component**
   - Narrow down within that component

4. **Identify root cause**
   - Now you know exactly where to look

## Cleanup

**IMPORTANT:** Remove diagnostic instrumentation after debugging

```bash
# Find and remove debug logging
grep -rn "=== Debug" --include="*.ts" .
grep -rn "console.log.*===" --include="*.ts" .
```

## Related

**Main process**: See [the main skill](../SKILL.md) for systematic debugging methodology (Phase 1: Gather Evidence)
**Root cause tracing**: See [root-cause tracing](root-cause-tracing.md) for tracing within a single component
