# Cohesion Analysis Patterns

Patterns and heuristics for determining if staged changes should be one commit or split into multiple.

## Table of Contents

- [Cohesion Scoring](#cohesion-scoring)
- [File Relationship Analysis](#file-relationship-analysis)
- [Change Type Detection](#change-type-detection)
- [Split Decision Matrix](#split-decision-matrix)
- [Grouping Strategies](#grouping-strategies)
- [Common Patterns](#common-patterns)

---

## Cohesion Scoring

### Scoring Factors

| Factor         | High Cohesion (+)       | Low Cohesion (-)      |
| -------------- | ----------------------- | --------------------- |
| File proximity | Same directory          | Different modules     |
| Change type    | Single type             | Mixed types           |
| Purpose        | Single purpose          | Multiple purposes     |
| Dependencies   | Files import each other | Unrelated files       |
| Size           | Small, focused diff     | Large, sprawling diff |

### Score Calculation

```
Base score: 100

Deductions (calibrated for typical atomic commit size):
- Files in different top-level dirs: -20 per additional dir
  (Different modules rarely belong in one commit)
- Mixed change types detected: -30 per additional type
  (Strongest signal of low cohesion)
- Total lines changed > 200: -10
  (Large changes harder to review)
- Total lines changed > 500: -20 (cumulative with above)
  (Very large changes almost always should split)
- Files > 5 with no imports: -15
  (Unrelated files suggest multiple purposes)
- Contains both src and test files: -10

Final score: max(0, Base - Deductions)

Cohesion Score Thresholds:
- Score >= 70: HIGH cohesion (single commit OK)
- Score 40-69: MEDIUM cohesion (review before deciding)
- Score < 40: LOW cohesion (split recommended)
```

> **Note:** "Cohesion Score" measures whether changes belong in one commit.
> This is distinct from "Type Confidence" (see TYPE_DETECTION.md).

See [SKILL.md](SKILL.md#line-thresholds) for unified threshold definitions.

---

## File Relationship Analysis

### Directory Proximity

```
High cohesion - same feature/module:
  src/auth/login.ts
  src/auth/validate.ts
  src/auth/types.ts

Medium cohesion - related areas:
  src/auth/login.ts
  src/api/routes/auth.ts
  src/db/models/user.ts

Low cohesion - unrelated areas:
  src/auth/login.ts
  src/payments/checkout.ts
  src/utils/string.ts
  docs/api.md
```

### Import Graph Analysis

Files that import each other are likely related:

```typescript
// auth/login.ts imports auth/validate.ts
// → These changes likely belong together

// If login.ts and checkout.ts have no import relationship
// → Changes likely should be separate commits
```

### Patterns for Relatedness

```regex
# Same module (high)
^src/([^/]+)/.*$  # Group by first directory

# Same feature (high)
^src/.*/([^/]+)/.*$  # Group by feature name

# Same layer (medium)
^src/(controllers|services|models|utils)/.*$

# Different concerns (low)
src/.* AND test/.*  # Unless test-only
src/.* AND docs/.*  # Unless docs-only
```

---

## Change Type Detection

For automatic type inference patterns (file paths, content patterns, confidence scoring), see [TYPE_DETECTION.md](TYPE_DETECTION.md).

### Mixed Type Detection

When multiple types detected:

```
Detected types in staged changes:
- feat: src/auth/oauth.ts (new file)
- style: src/utils/format.ts (whitespace)
- fix: src/auth/login.ts (null check)

Cohesion: LOW
Recommendation: Split into 3 commits
```

---

## Split Decision Matrix

### When to Split

| Scenario                               | Decision      | Reason                                |
| -------------------------------------- | ------------- | ------------------------------------- |
| New feature + formatting               | Split         | Different purposes                    |
| Feature + its tests                    | Keep          | Tests validate feature                |
| Bug fix + unrelated refactor           | Split         | Unrelated changes                     |
| Multiple bug fixes (same module)       | Consider      | If truly related, keep                |
| Multiple bug fixes (different modules) | Split         | Unrelated areas                       |
| Refactor + behavior change             | Split         | Refactor should be no-op              |
| Docs + code                            | Usually split | Unless code adds feature needing docs |
| Build deps + code using them           | Consider      | If deps enable new code, maybe keep   |

### Decision Tree

```
START
  │
  ├─ All files in same directory?
  │   ├─ Yes → Check change types
  │   └─ No → Likely split (continue analysis)
  │
  ├─ Single change type detected?
  │   ├─ Yes → Likely keep together
  │   └─ No → Check if related
  │
  ├─ Can describe in one sentence without "and"?
  │   ├─ Yes → Keep together
  │   └─ No → Split
  │
  ├─ Would reverting break unrelated functionality?
  │   ├─ Yes → Split
  │   └─ No → Keep together
  │
  └─ Total diff > 300 lines?
      ├─ Yes → Strongly consider split
      └─ No → Keep if other factors OK
```

---

## Grouping Strategies

### Strategy 1: By Type

Group changes by commit type:

```bash
# Original mixed changes
src/auth/login.ts      # fix
src/auth/validate.ts   # feat
src/utils/format.ts    # style
package.json           # build

# Grouped commits
1. style: fix formatting in utils
2. build: update dependencies
3. fix(auth): handle null user
4. feat(auth): add email validation
```

### Strategy 2: By Feature

Group changes by feature area:

```bash
# Original mixed changes
src/auth/login.ts
src/auth/validate.ts
src/payments/checkout.ts
src/payments/receipt.ts

# Grouped by feature
1. feat(auth): add login improvements
2. feat(payments): add receipt generation
```

### Strategy 3: By Dependency Order

Order commits by what depends on what:

```bash
# Changes with dependencies
src/db/schema.ts       # Schema change
src/db/migrations/     # Migration
src/services/user.ts   # Uses new schema
src/api/routes/user.ts # Uses service

# Ordered commits
1. feat(db): add email_verified column
2. feat(service): add email verification logic
3. feat(api): add verification endpoint
```

### Strategy 4: By Risk

Lower risk changes first:

```bash
# Order by risk
1. style: formatting (no risk)
2. docs: update readme (no risk)
3. test: add unit tests (low risk)
4. refactor: extract method (medium risk)
5. feat: new feature (higher risk)
```

---

## Common Patterns

### Pattern: Feature with Tests

```
Files:
- src/auth/oauth.ts (new)
- src/auth/oauth.test.ts (new)

Analysis: HIGH cohesion
Reason: Tests validate the feature
Decision: Single commit
Message: feat(auth): add OAuth2 authentication
```

### Pattern: Bug Fix with Regression Test

```
Files:
- src/parser/date.ts (fix)
- src/parser/date.test.ts (new test case)

Analysis: HIGH cohesion
Reason: Test prevents regression
Decision: Single commit
Message: fix(parser): handle timezone offsets
```

### Pattern: Refactor Spread Across Files

```
Files:
- src/services/user.ts (renamed function)
- src/api/routes/user.ts (updated call)
- src/api/routes/admin.ts (updated call)

Analysis: HIGH cohesion
Reason: All changes for single rename
Decision: Single commit
Message: refactor: rename getUserById to findUser
```

### Pattern: Unrelated Fixes

```
Files:
- src/auth/login.ts (null check)
- src/payments/checkout.ts (validation)
- src/utils/date.ts (edge case)

Analysis: LOW cohesion
Reason: Three unrelated bug fixes
Decision: Split into 3 commits
Messages:
1. fix(auth): handle null user session
2. fix(payments): validate card expiry
3. fix(utils): handle DST transitions
```

### Pattern: Formatting Mixed with Feature

```
Files:
- src/auth/login.ts (new feature + formatting)
- src/auth/validate.ts (formatting only)
- src/utils/string.ts (formatting only)

Analysis: LOW cohesion
Reason: Formatting should be separate
Decision: Split

Approach:
1. git add -p (stage only feature changes)
2. git commit -m "feat(auth): add remember me"
3. git add .
4. git commit -m "style: apply prettier formatting"
```

### Pattern: Database Migration Chain

```
Files:
- prisma/schema.prisma
- prisma/migrations/xxx.sql
- src/db/client.ts

Analysis: HIGH cohesion
Reason: All part of schema change
Decision: Single commit
Message: feat(db): add user preferences table
```

---

## Heuristics Summary

### Keep Together When

```
✓ Same directory/module
✓ Import each other
✓ Single purpose
✓ Would break if separated
✓ Under 200 lines total
✓ Single commit type
✓ Feature + its tests
✓ Fix + its regression test
```

### Split When

```
✗ Multiple unrelated modules
✗ Mixed commit types (feat + fix + style)
✗ Can't describe without "and"
✗ Over 300 lines
✗ Changes to unrelated features
✗ Formatting + functionality
✗ Multiple independent bug fixes
✗ Refactor + behavior change
```

---

**Related Files:**

- [SKILL.md](SKILL.md) - Main skill documentation
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Automatic type detection
- [GIT_COMMANDS.md](GIT_COMMANDS.md) - Commands for splitting commits
