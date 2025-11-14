# Type Detection Patterns

Complete guide for automatically detecting conventional commit types from code changes.

## Table of Contents

1. [Type Overview](#type-overview)
2. [Detection Algorithm](#detection-algorithm)
3. [Type-Specific Patterns](#type-specific-patterns)
4. [Confidence Scoring](#confidence-scoring)
5. [Edge Cases](#edge-cases)

---

## Type Overview

### Standard Conventional Types

```
feat      - New functionality
fix       - Bug corrections
docs      - Documentation only
style     - Formatting, whitespace
refactor  - Code restructuring
perf      - Performance improvements
test      - Test additions/changes
chore     - Build/tooling/maintenance
ci        - CI/CD configuration
security  - Security patches
revert    - Revert previous commit
```

---

## Detection Algorithm

### Step 1: File Analysis

```bash
# Get all changed files with status
git diff --staged --name-status -z
```

**Parse output:**
```javascript
// Status codes: M=modified, A=added, D=deleted, R=renamed
const files = output.split('\0')
  .filter(Boolean)
  .map(entry => {
    const [status, ...pathParts] = entry.split('\t');
    const path = pathParts.join('\t'); // Handle tabs in filenames
    return { status, path };
  });
```

### Step 2: Change Content Analysis

```bash
# Get actual diff for content analysis
git diff --staged -z
```

**Analyze:**
- New functions/classes (feat indicator)
- Bug fix patterns (fix indicator)
- Only formatting changes (style indicator)
- Test additions (test indicator)

### Step 3: Branch Name Analysis

```bash
git rev-parse --abbrev-ref HEAD
```

**Extract patterns:**
```javascript
const branchPatterns = {
  feat: /^(feature|feat)\//i,
  fix: /^(fix|bugfix|hotfix)\//i,
  docs: /^docs?\//i,
  refactor: /^refactor\//i,
  test: /^test\//i,
  chore: /^chore\//i,
  ci: /^ci\//i
};
```

### Step 4: Team Pattern Analysis

```bash
git log --format='%s' -100
```

**Learn from history:**
```javascript
const recentCommits = output.split('\n').filter(Boolean);
const typePattern = /^(feat|fix|docs|style|refactor|perf|test|chore|ci|security|revert)(\(.+?\))?:/i;

const typeFrequency = recentCommits.reduce((acc, msg) => {
  const match = msg.match(typePattern);
  if (match) acc[match[1].toLowerCase()] = (acc[match[1].toLowerCase()] || 0) + 1;
  return acc;
}, {});
```

### Step 5: Confidence Scoring

Combine all signals with weights:
```javascript
function detectType(analysis) {
  const scores = {
    feat: 0,
    fix: 0,
    docs: 0,
    style: 0,
    refactor: 0,
    perf: 0,
    test: 0,
    chore: 0,
    ci: 0,
    security: 0
  };
  
  // Apply detection patterns (see below)
  applyFilePatterns(scores, analysis);
  applyContentPatterns(scores, analysis);
  applyBranchPatterns(scores, analysis);
  applyTeamPatterns(scores, analysis);
  
  // Find highest scoring type
  const sorted = Object.entries(scores)
    .sort((a, b) => b[1] - a[1]);
  
  return {
    type: sorted[0][0],
    confidence: sorted[0][1],
    alternatives: sorted.slice(1, 3)
  };
}
```

---

## Type-Specific Patterns

### FEAT (New Functionality)

**File patterns (weight: 8):**
```javascript
const featIndicators = {
  newFiles: files.filter(f => f.status === 'A' && /^src\//.test(f.path)),
  newComponents: files.filter(f => /\.(tsx?|jsx?)$/.test(f.path) && f.status === 'A'),
  newRoutes: files.filter(f => /routes?\/[^/]+\.(ts|js)$/.test(f.path) && f.status === 'A'),
  newAPI: files.filter(f => /api\/[^/]+\.(ts|js)$/.test(f.path) && f.status === 'A')
};

if (featIndicators.newFiles.length > 0) scores.feat += 8;
```

**Content patterns (weight: 7):**
```bash
git diff --staged -z | grep -z "^\+export.*function\|^\+export.*class\|^\+export.*const.*="
```

**Indicators:**
- New exported functions/classes
- New routes/endpoints added
- New public API surface
- Database migrations adding tables

**Example diff:**
```diff
+ export function authenticateJWT(token: string) {
+ export class AuthService {
+ router.post('/api/auth/login', handleLogin);
```

### FIX (Bug Corrections)

**File patterns (weight: 6):**
```javascript
const fixIndicators = {
  smallChanges: files.filter(f => {
    const stats = getFileStats(f.path);
    return stats.additions + stats.deletions < 50;
  }),
  existingFiles: files.every(f => f.status === 'M')
};

if (fixIndicators.smallChanges.length === files.length) scores.fix += 6;
```

**Content patterns (weight: 8):**
```javascript
const fixKeywords = [
  /fix(?:e[ds])?/i,
  /bug/i,
  /issue/i,
  /resolve[ds]?/i,
  /correct[s]?/i,
  /patch/i
];

// Check diff for fix-related changes
const diffContent = getDiffContent();
const hasFixes = fixKeywords.some(pattern => 
  pattern.test(diffContent) || pattern.test(branchName)
);

if (hasFixes) scores.fix += 8;
```

**Branch patterns (weight: 9):**
```javascript
if (/^(fix|bugfix|hotfix)\//i.test(branchName)) {
  scores.fix += 9;
}
```

**Example changes:**
```diff
- if (token.expiresAt < Date.now()) {
+ if (token.expiresAt * 1000 < Date.now()) {

- return users.filter(u => u.active);
+ return users.filter(u => u.active && !u.deleted);
```

### DOCS (Documentation Only)

**File patterns (weight: 10):**
```javascript
const onlyDocs = files.every(f => 
  /\.(md|rst|adoc|txt)$/i.test(f.path) ||
  /^docs?\//i.test(f.path) ||
  /README/i.test(f.path)
);

if (onlyDocs) scores.docs += 10;
```

**Comment-only changes (weight: 8):**
```bash
# Check if changes are only comments
git diff --staged | grep -E '^\+' | grep -v '^\+\+\+' | grep -v '^\+\s*(/\*|\*|//|#|""")'
```

If no non-comment additions:
```javascript
scores.docs += 8;
```

**Example changes:**
```diff
+ * @param token - JWT token to validate
+ * @returns User object if valid
+ * @throws {AuthError} if token invalid

+ ## Authentication
+ 
+ To use the API, include JWT token in Authorization header.
```

### STYLE (Formatting Only)

**Detection strategy:**
```javascript
// Get diff with minimal context
git diff --staged --unified=0 -z

// Analyze changes
const isStyleOnly = analyzeDiff({
  onlyWhitespace: /^\s*$/,
  onlySemicolons: /^[+-]\s*;?\s*$/,
  onlyBraces: /^[+-]\s*[{}]\s*$/,
  onlyImportOrder: checkImportReordering(),
  noLogicChanges: true
});

if (isStyleOnly) scores.style += 10;
```

**Patterns (weight: 10):**
- Whitespace-only changes
- Semicolon additions/removals
- Brace style changes
- Import statement reordering
- Formatting (prettier/eslint)

**Example changes:**
```diff
-function hello(){
+function hello() {

-import {z} from "zod";
-import {User} from "./types";
+import { User } from "./types";
+import { z } from "zod";
```

### REFACTOR (Code Restructuring)

**File patterns (weight: 7):**
```javascript
const refactorIndicators = {
  renames: files.filter(f => f.status.startsWith('R')),
  moves: files.filter(f => hasSameContentDifferentLocation(f)),
  extractions: detectFunctionExtractions(),
  noNewFeatures: !hasNewPublicAPI()
};

if (refactorIndicators.renames.length > 0) scores.refactor += 7;
```

**Content patterns (weight: 6):**
```javascript
const refactorPatterns = [
  /extract.*function/i,
  /rename.*variable/i,
  /move.*to/i,
  /simplify/i,
  /clean up/i
];

if (refactorPatterns.some(p => p.test(commitHint))) {
  scores.refactor += 6;
}
```

**Detection heuristics:**
- File renames/moves
- Function extractions
- Variable renames
- Code reorganization
- No behavior changes

**Example changes:**
```diff
- const validateUser = (user) => { /* 50 lines */ };
+ const validateUser = (user) => UserValidator.validate(user);

+ // New file: UserValidator.ts
+ export class UserValidator { /* 50 lines */ }
```

### PERF (Performance Improvements)

**Keyword patterns (weight: 8):**
```javascript
const perfKeywords = [
  /\boptimize/i,
  /\bperformance/i,
  /\bcache/i,
  /\bmemoize/i,
  /\bslow/i,
  /\bfaster/i,
  /\bindexing/i,
  /\bquery.*speed/i
];

const matchesPerf = perfKeywords.some(p => 
  p.test(branchName) || p.test(commitHint)
);

if (matchesPerf) scores.perf += 8;
```

**Code patterns (weight: 7):**
```diff
+ const cachedResults = new Map();
+ import { memoize } from 'lodash';
- for (let i = 0; i < arr.length; i++) {
+ const length = arr.length;
+ for (let i = 0; i < length; i++) {
```

### TEST (Test Changes)

**File patterns (weight: 10):**
```javascript
const onlyTests = files.every(f =>
  /\.(test|spec)\.(ts|js|tsx|jsx)$/i.test(f.path) ||
  /__tests__\//i.test(f.path) ||
  /\/tests?\//i.test(f.path)
);

if (onlyTests) scores.test += 10;
```

**Content patterns (weight: 8):**
```bash
git diff --staged | grep -E '^\+.*\b(test|describe|it|expect)\('
```

**Example changes:**
```diff
+ describe('AuthService', () => {
+   it('should validate JWT tokens', () => {
+     expect(service.validate(token)).toBe(true);
+   });
+ });
```

### CHORE (Build/Tooling)

**File patterns (weight: 9):**
```javascript
const choreFiles = [
  /package(-lock)?\.json$/,
  /yarn\.lock$/,
  /Gemfile(\.lock)?$/,
  /requirements\.txt$/,
  /Cargo\.(toml|lock)$/,
  /go\.(mod|sum)$/,
  /\.gitignore$/,
  /\.env\.example$/,
  /\.(editorconfig|prettierrc|eslintrc)/
];

const isChore = files.some(f => 
  choreFiles.some(pattern => pattern.test(f.path))
);

if (isChore) scores.chore += 9;
```

**Dependency updates (weight: 10):**
```javascript
// Check if only dependency changes
const depFiles = ['package.json', 'package-lock.json', 'yarn.lock'];
const onlyDeps = files.every(f => depFiles.includes(path.basename(f.path)));

if (onlyDeps) {
  const packageDiff = getDiff('package.json');
  const onlyDependencies = packageDiff.every(line =>
    /"(dependencies|devDependencies|peerDependencies)"/.test(line)
  );
  
  if (onlyDependencies) scores.chore += 10;
}
```

### CI (CI/CD Configuration)

**File patterns (weight: 10):**
```javascript
const ciFiles = [
  /\.github\/workflows\//,
  /\.gitlab-ci\.ya?ml$/,
  /\.circleci\//,
  /Jenkinsfile$/,
  /azure-pipelines\.ya?ml$/,
  /\.travis\.yml$/
];

const isCI = files.some(f =>
  ciFiles.some(pattern => pattern.test(f.path))
);

if (isCI) scores.ci += 10;
```

### SECURITY (Security Fixes)

**Keyword patterns (weight: 10):**
```javascript
const securityKeywords = [
  /security/i,
  /vulnerability/i,
  /\bCVE-\d{4}-\d+/,
  /\bXSS\b/i,
  /\bCSRF\b/i,
  /\bSQL injection/i,
  /authentication/i,
  /authorization/i,
  /\bpermission/i
];

if (securityKeywords.some(p => p.test(branchName) || p.test(commitHint))) {
  scores.security += 10;
}
```

**Dependency security updates:**
```bash
# Check for security-related package updates
git diff package.json | grep -i "security\|vulnerability"
```

### REVERT

**Special detection:**
```bash
# Check if reverting a previous commit
git log --format='%H %s' -1 | grep -i '^revert'
```

If reverting, suggest:
```
revert: revert "feat(auth): add JWT authentication"

This reverts commit a1b2c3d4.
```

---

## Confidence Scoring

### Score Weights

```javascript
const weights = {
  filePatterns: 0.3,      // 30% - what files changed
  contentPatterns: 0.25,  // 25% - how content changed
  branchName: 0.25,       // 25% - branch naming
  teamPatterns: 0.15,     // 15% - team conventions
  changeSize: 0.05        // 5% - magnitude
};
```

### Confidence Levels

```
90-100: Very High Confidence
- Strong file pattern match
- Clear content indicators
- Branch name aligns
- Team uses this type frequently

70-89: High Confidence
- Good file pattern match
- Some content indicators
- May not have all signals

50-69: Medium Confidence
- Partial matches
- Ambiguous signals
- Suggest alternatives

0-49: Low Confidence
- Weak or conflicting signals
- Present top 3 options
- Let user decide
```

### Presentation

```javascript
function presentTypeDetection(result) {
  const { type, confidence, alternatives } = result;
  
  if (confidence >= 70) {
    console.log(`Suggested type: ${type}`);
    console.log(`Confidence: ${confidence}%`);
    console.log(`\nAccept? [Y/n] or specify different:`);
  } else {
    console.log(`Detected types (uncertain):`);
    console.log(`1. ${type} (${confidence}%)`);
    alternatives.forEach((alt, i) => {
      console.log(`${i + 2}. ${alt.type} (${alt.confidence}%)`);
    });
    console.log(`\nSelect [1-3] or specify custom:`);
  }
}
```

---

## Edge Cases

### Multiple Types Apply

**Scenario:** Changes include both feat and fix

**Resolution:**
```javascript
// Prioritize by impact
if (scores.feat > scores.fix && scores.feat > 70) {
  return 'feat';  // New functionality wins
}

// Suggest splitting
if (scores.feat > 60 && scores.fix > 60) {
  suggest('Consider splitting into separate commits');
}
```

### No Clear Type

**Scenario:** Low confidence on all types

**Resolution:**
```javascript
if (maxScore < 50) {
  console.log('Unable to auto-detect type with confidence.');
  console.log('Please specify type manually:');
  console.log('feat, fix, docs, style, refactor, perf, test, chore, ci');
}
```

### Conventional Format Not Used

**Scenario:** Team doesn't use conventional commits

**Detection:**
```bash
git log --format='%s' -100 | grep -E '^(feat|fix|docs)' | wc -l
```

If <5% match conventional format:
```javascript
console.log('Team doesn't appear to use conventional commits.');
console.log('Type prefix is optional. Proceed without? [Y/n]');
```

### Mixed Scope Changes

**Scenario:** Changes span multiple scopes

**Resolution:**
```javascript
// Detect dominant scope
const scopes = detectScopes(files);
if (scopes.length > 1) {
  const dominant = scopes[0];  // Highest file count
  
  if (dominant.percentage > 70) {
    return dominant.scope;
  } else {
    suggest(`Multiple scopes detected: ${scopes.map(s => s.scope).join(', ')}`);
    suggest(`Consider splitting or omit scope`);
  }
}
```

---

## Real-World Examples

### Example 1: Clear Feature

**Changes:**
```
A  src/api/auth/jwt.ts          (+150, -0)
A  src/api/auth/middleware.ts   (+80, -0)
M  src/api/routes/index.ts      (+5, -0)
A  src/types/auth.ts            (+30, -0)
```

**Detection:**
```
✓ New files in src/ → +8 feat
✓ New exported functions → +7 feat
✓ Branch: feature/jwt-auth → +9 feat

Score: feat=24, fix=0, docs=0
Confidence: 96%

Suggested: feat(auth): implement JWT authentication
```

### Example 2: Obvious Fix

**Changes:**
```
M  src/api/users.ts  (+3, -3)
```

**Diff:**
```diff
- if (user.age > 18) {
+ if (user.age >= 18) {
```

**Detection:**
```
✓ Small change → +6 fix
✓ Existing file only → +4 fix
✓ Branch: fix/age-validation → +9 fix

Score: feat=0, fix=19, docs=0
Confidence: 95%

Suggested: fix(api): correct age validation threshold
```

### Example 3: Documentation

**Changes:**
```
M  README.md           (+50, -10)
M  docs/api.md         (+80, -5)
M  docs/setup.md       (+20, -2)
```

**Detection:**
```
✓ Only docs files → +10 docs
✓ No code changes → +8 docs
✓ Branch: docs/api-guide → +6 docs

Score: feat=0, fix=0, docs=24
Confidence: 100%

Suggested: docs: improve API documentation and setup guide
```

### Example 4: Ambiguous (Refactor + Feat)

**Changes:**
```
R  src/auth/password.ts → src/utils/bcrypt.ts  (+20, -15)
M  src/auth/register.ts                        (+3, -20)
A  src/auth/oauth.ts                           (+100, -0)
```

**Detection:**
```
✓ File rename → +7 refactor
✓ New file → +8 feat
✓ Extraction pattern → +6 refactor

Score: feat=8, refactor=13
Confidence: 52%

Uncertain - suggest splitting:
1. refactor(auth): extract bcrypt to utility
2. feat(auth): add OAuth authentication
```

---

## Summary Checklist

When detecting type:
- [ ] Analyze file patterns first (strongest signal)
- [ ] Check content for keywords and patterns
- [ ] Consider branch naming convention
- [ ] Learn from team's commit history
- [ ] Calculate weighted confidence score
- [ ] Present clear recommendation or alternatives
- [ ] Suggest splitting if multiple types apply
- [ ] Fall back to manual input if uncertain

**Remember:** Auto-detection is a guide, not a mandate. When in doubt, ask the user.
