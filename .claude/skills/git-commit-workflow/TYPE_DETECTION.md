# Automatic Type Detection

Patterns and heuristics for automatically detecting commit type from staged changes.

## Table of Contents

- [Detection Algorithm](#detection-algorithm)
- [File-Based Detection](#file-based-detection)
- [Content-Based Detection](#content-based-detection)
- [Diff Analysis](#diff-analysis)
- [Type Confidence Scoring](#type-confidence-scoring)
- [Conflict Resolution](#conflict-resolution)

---

## Detection Algorithm

### Overview

```
1. Analyze file paths → initial type hints
2. Analyze file contents → content patterns
3. Analyze diff → change characteristics
4. Score each candidate type
5. Return highest confidence type
6. Flag conflicts if multiple high scores
```

### Priority Order

When multiple types are possible:

```
1. revert  (if reverting previous commit)
2. docs    (if only docs files)
3. test    (if only test files)
4. style   (if only whitespace)
5. build   (if only build files)
6. ci      (if only CI files)
7. chore   (if only config files)
8. fix     (if bug fix indicators)
9. feat    (if new functionality)
10. refactor (if restructuring)
11. perf   (if optimization)
```

---

## File-Based Detection

### Path Pattern → Type Mapping

```yaml
docs:
  paths:
    - '*.md'
    - 'docs/**'
    - '*.txt'
    - 'LICENSE*'
    - 'CHANGELOG*'
    - 'README*'
    - '*.rst'
    - 'man/**'
  type_confidence: 90 if ONLY these files

test:
  paths:
    - '*.test.*'
    - '*.spec.*'
    - '__tests__/**'
    - 'test/**'
    - 'tests/**'
    - 'spec/**'
    - '**/__mocks__/**'
    - '*.mock.*'
    - 'fixtures/**'
  type_confidence: 90 if ONLY these files

build:
  paths:
    - 'package.json'
    - 'package-lock.json'
    - 'yarn.lock'
    - 'pnpm-lock.yaml'
    - 'Cargo.toml'
    - 'Cargo.lock'
    - 'go.mod'
    - 'go.sum'
    - 'requirements.txt'
    - 'Pipfile*'
    - 'poetry.lock'
    - 'webpack.config.*'
    - 'rollup.config.*'
    - 'vite.config.*'
    - 'tsconfig*.json'
    - 'babel.config.*'
    - 'Dockerfile*'
    - 'docker-compose.*'
    - 'Makefile'
    - 'CMakeLists.txt'
  type_confidence: 80

ci:
  paths:
    - '.github/workflows/**'
    - '.gitlab-ci.yml'
    - '.travis.yml'
    - 'Jenkinsfile'
    - '.circleci/**'
    - 'azure-pipelines.yml'
    - '.drone.yml'
    - 'bitbucket-pipelines.yml'
  type_confidence: 90 if ONLY these files

chore:
  paths:
    - '.gitignore'
    - '.gitattributes'
    - '.editorconfig'
    - '.prettierrc*'
    - '.eslintrc*'
    - '.stylelintrc*'
    - '.nvmrc'
    - '.node-version'
    - '.tool-versions'
  type_confidence: 70
```

### File Extension Analysis

```yaml
# Primary language files (ambiguous - need diff analysis)
source_code:
  - "*.ts", "*.tsx", "*.js", "*.jsx"
  - "*.py"
  - "*.go"
  - "*.rs"
  - "*.java", "*.kt"
  - "*.rb"
  - "*.php"
  - "*.c", "*.cpp", "*.h"
  - "*.cs"
  - "*.swift"

# Definite types
style_only:
  - "*.css", "*.scss", "*.less", "*.sass"  # Could be style OR feat

schema_files:
  - "*.prisma"
  - "*.sql"
  - "*.graphql", "*.gql"
```

---

## Content-Based Detection

### Import/Require Analysis

```yaml
# Indicates feature work
new_imports:
  patterns:
    - "^\\+import"
    - "^\\+const .* = require"
    - "^\\+from .* import"
  suggests: feat (if new capability)

# Indicates dependency change
package_imports:
  patterns:
    - '"dependencies":'
    - '"devDependencies":'
  suggests: build
```

### Function/Class Detection

```yaml
# New functionality
new_definitions:
  patterns:
    - "^\\+export (function|class|const|interface|type)"
    - "^\\+export default"
    - "^\\+public (static )?(async )?\\w+\\("
    - "^\\+def \\w+\\("
    - "^\\+func \\w+\\("
  suggests: feat

# Renamed/moved
renamed_definitions:
  patterns:
    - Old export removed AND new export added
    - Same function body, different name
  suggests: refactor
```

### Error Handling Patterns

```yaml
fix_indicators:
  patterns:
    - "^\\+.*if \\(.*[!=]= null"
    - "^\\+.*\\?\\." # Optional chaining added
    - "^\\+.*\\|\\|" # Fallback added
    - "^\\+.*\\?\\?" # Nullish coalescing
    - "^\\+try {"
    - "^\\+catch"
    - "^\\+.*\\.catch\\("
    - "^\\+throw new"
  suggests: fix
  type_confidence: 70
```

### Performance Patterns

```yaml
perf_indicators:
  patterns:
    - "^\\+.*memo\\("
    - "^\\+.*useMemo"
    - "^\\+.*useCallback"
    - "^\\+.*cache"
    - "^\\+.*Cache"
    - "^\\+.*lazy"
    - "^\\+.*async" # Might be perf
    - "^\\+INDEX" # Database index
  suggests: perf
  type_confidence: 60
```

### Style/Formatting Patterns

```yaml
style_indicators:
  # Whitespace only changes
  whitespace_only:
    - Lines changed but only whitespace differs
    - Indentation changes
    - Line endings

  # Import organization
  import_reorder:
    - Same imports, different order
    - No functional change

  type_confidence: 90 if ONLY these patterns
```

---

## Diff Analysis

### Change Characteristics

```yaml
additions_only:
  indicator: Likely feat or docs
  check: "+++ lines" > "--- lines" significantly

deletions_only:
  indicator: Could be refactor or chore
  check: "--- lines" > "+++ lines" significantly

balanced_changes:
  indicator: Likely fix or refactor
  check: "+++ lines" ≈ "--- lines"

single_line_changes:
  indicator: Often fix (surgical change)
  check: Total changed lines < 10

large_changes:
  indicator: Likely feat or refactor
  check: Total changed lines > 100
```

### Hunk Analysis

```yaml
# Single focused change
focused_change:
  characteristics:
    - Single hunk or adjacent hunks
    - Changes in one logical section
  suggests: fix or refactor

# Scattered changes
scattered_changes:
  characteristics:
    - Multiple non-adjacent hunks
    - Changes across different sections
  suggests: refactor or feat

# Pattern replacement
pattern_replacement:
  characteristics:
    - Same change repeated multiple times
    - Find/replace pattern visible
  suggests: refactor or style
```

---

## Type Confidence Scoring

### Scoring Matrix

```yaml
type_scores:
  feat:
    new_file_created: +30
    new_export_added: +25
    new_function: +20
    new_test_file: -20 # Means test type instead
    only_test_files: -50
    only_docs: -50

  fix:
    null_check_added: +25
    try_catch_added: +25
    error_handling: +20
    condition_changed: +15
    small_change: +10
    new_file: -20

  refactor:
    rename_detected: +30
    code_moved: +25
    extraction: +25
    same_exports: +15
    no_behavior_change: +20
    new_export: -20

  style:
    whitespace_only: +50
    import_reorder: +40
    no_logic_change: +30
    code_change: -40

  docs:
    only_md_files: +50
    only_comments: +40
    code_file: -30

  test:
    only_test_files: +50
    test_pattern_added: +30
    source_file: -30

  build:
    package_json_deps: +40
    build_config: +30
    ci_file: -20

  perf:
    cache_added: +30
    memo_added: +30
    async_added: +15
    optimization_comment: +20

  revert:
    # Git-generated revert signature
    revert_commit_msg: +50 # "Revert <original>" in message
    git_revert_command: +40 # Via git revert (has special format)
    reverts_header: +30 # "This reverts commit <sha>"
    code_undone: +20 # Deletions match previous additions
    manual_revert_prefix: +15 # Message starts with "revert:"
    partial_revert: -20 # Only some changes undone
```

### Type Confidence Thresholds (0-100 scale)

```
Score >= 70: HIGH confidence - use this type
Score 40-69: MEDIUM confidence - suggest with caveat
Score < 40: LOW confidence - ask user for clarification
```

> **Note:** "Type Confidence" measures certainty about commit type classification.
> This is distinct from "Cohesion Score" (see COHESION_PATTERNS.md) and
> "Quality Rating" (see SKILL.md Phase 6).

---

## Conflict Resolution

### Multiple High Scores

When multiple types score similarly:

```yaml
conflict_resolution:
  feat_vs_fix:
    prefer: fix if small change
    prefer: feat if new file or export
    ask: if unclear

  feat_vs_refactor:
    prefer: feat if new exports
    prefer: refactor if same interface
    ask: if behavior change unclear

  fix_vs_refactor:
    prefer: fix if error handling
    prefer: refactor if structural
    ask: if mixed

  style_vs_refactor:
    prefer: style if whitespace only
    prefer: refactor if code restructured
    always: separate commits if both
```

### Ambiguous Cases

```yaml
# Case: New file that's mostly copied code
ambiguous_new_file:
  could_be: feat (new capability)
  could_be: refactor (extraction)
  resolution: Check if old file has deletions

# Case: Bug fix that also adds feature
ambiguous_fix_feat:
  recommendation: Split into two commits
  order: fix first, then feat

# Case: Test file changed with source file
ambiguous_test_source:
  if: test validates new feature → type = feat
  if: test validates bug fix → type = fix
  if: only test file → type = test
```

---

## Detection Examples

### Example 1: Clear Feature

New file `src/auth/oauth.ts` with exported `OAuthService` class.

**Scoring**: New file (+30) + new export (+25) + new function (+20) = **75 feat**
**Result**: `feat(auth): add OAuth service`

### Example 2: Clear Fix

Added null check + error throw in `src/api/handler.ts` (3 lines).

**Scoring**: Null check (+25) + small change (+10) + error handling (+20) = **55 fix**
**Result**: `fix(api): handle missing user in request`

### Example 3: Backward-Compatible Enhancement

Changed `formatDate(date)` → `formatDate(date, options={})` with new Intl formatting.

**Scoring**: New functionality (+20 feat) vs same export (+15 refactor)
**Result**: `feat(utils): enhance formatDate with locale support`

Note: This is NOT a breaking change. Adding an optional parameter with a default value maintains backward compatibility.

---

**Related Files:**

- [SKILL.md](SKILL.md) - Main skill documentation
- [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) - Type definitions
- [COHESION_PATTERNS.md](COHESION_PATTERNS.md) - When types conflict
