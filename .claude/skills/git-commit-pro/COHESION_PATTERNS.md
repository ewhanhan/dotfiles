# Cohesion Analysis Patterns

Complete guide for analyzing change cohesion and deciding whether to split commits.

## Table of Contents

1. [Cohesion Principles](#cohesion-principles)
2. [Analysis Patterns](#analysis-patterns)
3. [Splitting Strategies](#splitting-strategies)
4. [Real-World Examples](#real-world-examples)

---

## Cohesion Principles

### Single Responsibility

**High Cohesion:** All changes serve ONE logical purpose

- Easy to review: reviewer understands purpose immediately
- Easy to revert: removing commit undoes exactly one thing
- Easy to cherry-pick: can apply to other branches safely
- Clear history: git log tells clear story

**Low Cohesion:** Multiple unrelated changes mixed

- Hard to review: reviewer must context-switch
- Hard to revert: need some changes but not others
- Dangerous to cherry-pick: brings unwanted changes
- Unclear history: "misc updates" tells no story

### Atomic Commits

Each commit should be:

- **Complete:** Works and builds independently
- **Focused:** Single logical change
- **Testable:** Can verify change in isolation
- **Documented:** Commit message explains purpose

---

## Analysis Patterns

### File Category Analysis

**Analyze staged files:**

```bash
git diff --staged --name-status -z
```

**Categorize by type:**

```javascript
const categories = {
  source: files.filter((f) =>
    /\.(ts|js|py|go|rs|java|cpp|c|rb|php|swift|kt)$/.test(f),
  ),
  tests: files.filter((f) => /\.(test|spec)\.|__tests__|\/tests?\//.test(f)),
  docs: files.filter((f) => /\.(md|rst|adoc)$|\/docs\//.test(f)),
  config: files.filter((f) => /\.(json|ya?ml|toml|ini|env)$|^\./.test(f)),
  styles: files.filter((f) => /\.(css|scss|sass|less|styl)$/.test(f)),
  build: files.filter((f) =>
    /Dockerfile|Makefile|\.github\/|\.gitlab-ci/.test(f),
  ),
  types: files.filter((f) => /\.d\.ts$|\/types\//.test(f)),
  deps: files.filter((f) =>
    /package\.json|requirements\.txt|Cargo\.toml|go\.mod/.test(f),
  ),
};
```

**Calculate distribution:**

```javascript
const total = files.length;
const distribution = Object.entries(categories).map(([type, files]) => ({
  type,
  count: files.length,
  percentage: ((files.length / total) * 100).toFixed(0),
}));
```

### Change Magnitude Analysis

**Get change statistics:**

```bash
git diff --staged --numstat -z
```

**Parse and analyze:**

```javascript
// Format: additions\tdeletions\tfilename\0
const stats = output
  .split("\0")
  .map((entry) => {
    const [add, del, path] = entry.split("\t");
    return {
      path,
      additions: parseInt(add) || 0,
      deletions: parseInt(del) || 0,
      total: (parseInt(add) || 0) + (parseInt(del) || 0),
    };
  })
  .sort((a, b) => b.total - a.total);

const totalChanges = stats.reduce((sum, s) => sum + s.total, 0);
const largestFile = stats[0];
const largestPercentage = ((largestFile.total / totalChanges) * 100).toFixed(0);
```

### Directory Scope Analysis

**Blast radius calculation:**

```bash
git diff --staged --name-only -z | xargs -0 dirname | sort -u
```

**Analyze:**

```javascript
const directories = [...new Set(files.map((f) => path.dirname(f)))];
const moduleCount = directories.filter((d) => d.includes("src/")).length;
const topLevelDirs = [...new Set(directories.map((d) => d.split("/")[0]))];

// High blast radius = likely low cohesion
const blastRadius = {
  directories: directories.length,
  modules: moduleCount,
  topLevel: topLevelDirs.length,
};
```

---

## Cohesion Scoring

### Automatic Score Calculation

```javascript
function calculateCohesionScore(analysis) {
  let score = 100;

  // Category diversity penalty
  const activeCategories = Object.values(analysis.categories).filter(
    (files) => files.length > 0,
  ).length;
  if (activeCategories > 3) score -= (activeCategories - 3) * 15;

  // Blast radius penalty
  if (analysis.blastRadius.topLevel > 2) {
    score -= (analysis.blastRadius.topLevel - 2) * 10;
  }
  if (analysis.blastRadius.modules > 5) {
    score -= (analysis.blastRadius.modules - 5) * 5;
  }

  // Large change penalty
  if (analysis.totalChanges > 1000) {
    score -= Math.min(
      30,
      Math.floor((analysis.totalChanges - 1000) / 500) * 10,
    );
  }

  // Mixed concerns penalty
  const hasDeps = analysis.categories.deps.length > 0;
  const hasSource = analysis.categories.source.length > 0;
  const hasTests = analysis.categories.tests.length > 0;
  const hasDocs = analysis.categories.docs.length > 0;

  const concerns = [hasDeps, hasSource, hasTests, hasDocs].filter(
    Boolean,
  ).length;
  if (concerns > 2) score -= (concerns - 2) * 10;

  return Math.max(0, score);
}
```

### Score Interpretation

- **90-100:** High cohesion - single atomic commit recommended
- **70-89:** Medium cohesion - consider splitting if obvious boundaries
- **50-69:** Low cohesion - split strongly recommended
- **0-49:** Very low cohesion - must split into multiple commits

---

## Splitting Strategies

### Strategy 1: By Change Type

**Pattern:** Separate different types of changes

**Example:**

```
Changes detected:
- deps: package.json (add jsonwebtoken)
- source: src/auth/*.ts (implement JWT)
- tests: src/auth/__tests__/*.ts (add tests)
- docs: README.md (document auth)

Split into:
1. chore(deps): add jsonwebtoken and bcrypt
2. feat(auth): implement JWT authentication
3. test(auth): add authentication test suite
4. docs(auth): document JWT authentication setup
```

**When to use:**

- Clear separation between dep updates, features, tests, docs
- Each type can be reviewed independently
- Different reviewers for different types (e.g., security for deps)

### Strategy 2: By Module

**Pattern:** Separate changes by module/directory

**Example:**

```
Changes in multiple modules:
- src/auth/ (authentication system)
- src/api/users/ (user endpoints)
- src/api/admin/ (admin endpoints)
- src/db/migrations/ (schema changes)

Split into:
1. feat(db): add user authentication schema
2. feat(auth): implement authentication service
3. feat(api/users): add authenticated user endpoints
4. feat(api/admin): add admin-only endpoints
```

**When to use:**

- Changes span multiple distinct modules
- Each module change is independent
- Different module owners/experts

### Strategy 3: By Dependency

**Pattern:** Separate based on what depends on what

**Example:**

```
Dependency chain:
1. Database schema (foundation)
2. Auth service (uses schema)
3. API endpoints (use auth service)
4. Tests (use everything)

Split into:
1. feat(db): add authentication tables and indexes
2. feat(auth): implement JWT authentication service
3. feat(api): add authentication to user endpoints
4. test(auth): add comprehensive auth test suite
```

**When to use:**

- Clear dependency chain
- Each commit builds on previous
- Want reviewable progression

### Strategy 4: By Impact

**Pattern:** Separate breaking vs non-breaking changes

**Example:**

```
Changes:
- Breaking: Change auth API contract
- Non-breaking: Add new optional features
- Refactor: Internal improvements
- Tests: Coverage for all above

Split into:
1. refactor(auth): simplify internal token handling
2. feat(auth): add remember-me functionality
3. feat(auth)!: require explicit token refresh (BREAKING)
4. test(auth): add comprehensive test coverage
```

**When to use:**

- Mix of breaking and non-breaking changes
- Want to isolate risky changes
- Enables selective deployment/rollback

---

## Real-World Examples

### Example 1: Feature Implementation

**Scenario:**

```
Files changed:
- package.json (+1, -0) - add express-validator
- src/api/validators/user.ts (+80, -0) - new file
- src/api/routes/users.ts (+30, -20) - add validation
- src/api/middleware/validate.ts (+50, -0) - new file
- src/api/__tests__/validation.test.ts (+120, -0) - new file
- README.md (+15, -2) - document validation
```

**Analysis:**

- 6 files, 296 additions, 22 deletions
- 4 categories: deps, source, tests, docs
- 1 module: api
- Cohesion score: 75 (medium)

**Recommendation:**

```
Medium cohesion - consider splitting:

Option A: Keep as single commit (acceptable)
- All changes are for validation feature
- Single module affected
- Reviewer can understand together

Option B: Split by type (better for large teams)
1. chore(deps): add express-validator
2. feat(api): add request validation middleware
3. test(api): add validation test coverage
4. docs(api): document request validation

Recommended: Option A for small teams, Option B for large teams
```

### Example 2: Bug Fix Cascade

**Scenario:**

```
Files changed:
- src/auth/jwt.ts (+5, -3) - fix token expiry bug
- src/api/middleware/auth.ts (+2, -2) - update to use fix
- src/auth/__tests__/jwt.test.ts (+25, -0) - test for bug
- CHANGELOG.md (+4, -0) - document fix
```

**Analysis:**

- 4 files, 36 additions, 5 deletions
- 3 categories: source, tests, docs
- 1 module: auth
- Cohesion score: 88 (high)

**Recommendation:**

```
High cohesion - single atomic commit recommended:

fix(auth): resolve JWT token expiry calculation

The token expiry calculation was off by 1 hour due to
timezone handling. Updated expiry logic and added test
coverage to prevent regression.

Fixes: #456
```

### Example 3: Refactoring with Feature

**Scenario:**

```
Files changed:
- src/auth/password.ts (+45, -120) - extract to bcrypt helper
- src/utils/bcrypt.ts (+130, -0) - new helper
- src/auth/register.ts (+3, -25) - use new helper
- src/auth/login.ts (+3, -25) - use new helper
- src/auth/reset.ts (+3, -25) - use new helper
- src/auth/oauth.ts (+50, -0) - new OAuth support
- config/oauth.json (+20, -0) - OAuth config
```

**Analysis:**

- 7 files, 254 additions, 195 deletions
- Mixed: refactor + new feature
- Cohesion score: 45 (very low)

**Recommendation:**

```
Very low cohesion - MUST split:

1. refactor(auth): extract bcrypt operations to utility
   - src/utils/bcrypt.ts (new)
   - src/auth/password.ts (simplified)
   - src/auth/register.ts (updated)
   - src/auth/login.ts (updated)
   - src/auth/reset.ts (updated)

2. feat(auth): add OAuth authentication support
   - src/auth/oauth.ts (new)
   - config/oauth.json (new)

Reasoning:
- Refactor is foundation for OAuth (do first)
- Separating allows independent review/revert
- OAuth can be disabled without affecting refactor
- Clear git history: refactor then feature
```

### Example 4: Emergency Hotfix

**Scenario:**

```
Files changed:
- src/api/rate-limit.ts (+2, -1) - increase limit
- src/api/cache.ts (+3, -2) - fix cache key collision
- config/production.json (+1, -1) - update timeout
```

**Analysis:**

- 3 files, 6 additions, 4 deletions
- Multiple unrelated bugs
- Cohesion score: 30 (very low)

**Recommendation:**

```
Very low cohesion - split for clarity:

1. fix(api): resolve cache key collision bug
   - Prevents data corruption
   - Critical fix

2. fix(api): increase rate limit for bulk operations
   - Addresses customer complaints
   - Performance tuning

3. fix(config): update production timeout to 30s
   - Prevents false timeouts
   - Config adjustment

Even for hotfixes, clear separation helps:
- Track which fix resolved which issue
- Allows selective rollback if needed
- Clear changelog entries
```

---

## Decision Tree

```
START: Analyze staged changes
  ↓
Count active categories
  ├─ 1-2 categories → HIGH COHESION LIKELY
  │   ↓
  │   Check blast radius
  │   ├─ 1-2 directories → SINGLE COMMIT OK
  │   └─ 3+ directories → CONSIDER MODULE SPLIT
  │
  └─ 3+ categories → LOW COHESION LIKELY
      ↓
      Check for obvious boundaries
      ├─ Deps separate from code? → SPLIT BY TYPE
      ├─ Multiple modules? → SPLIT BY MODULE
      ├─ Refactor + feature? → SPLIT BY CONCERN
      └─ Breaking + safe changes? → SPLIT BY IMPACT
```

---

## Best Practices

### DO

✅ Split when change types are clearly separable  
✅ Split when modules/directories are independent  
✅ Split when reviewer would benefit from separate context  
✅ Split when revert granularity matters  
✅ Consider team size (larger teams = more splitting)

### DON'T

❌ Split just to make small commits  
❌ Split when changes are tightly coupled  
❌ Split when it obscures the overall change  
❌ Over-split (20 micro-commits for one feature)  
❌ Split just because score is medium

---

## Summary

**Key Takeaway:** Cohesion analysis guides splitting, but use judgment:

- High cohesion (90+) → almost always single commit
- Medium cohesion (70-89) → depends on context and team
- Low cohesion (50-69) → usually should split
- Very low cohesion (<50) → must split

**Remember:** The goal is clear, reviewable, revertable history, not perfect scores.
