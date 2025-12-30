# Conventional Commits Reference

Complete specification and deep dive on the conventional commits format.

## Table of Contents

- [Specification](#specification)
- [Type Definitions](#type-definitions)
- [Scope Guidelines](#scope-guidelines)
- [Subject Line Rules](#subject-line-rules)
- [Body Guidelines](#body-guidelines)
- [Footer Conventions](#footer-conventions)
- [Breaking Changes](#breaking-changes)
- [Examples by Type](#examples-by-type)

---

## Specification

Based on [Conventional Commits 1.0.0](https://www.conventionalcommits.org/)

### Full Format

```
<type>[optional scope][optional !]: <description>

[optional body]

[optional footer(s)]
```

### Regex for Validation

```regex
^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9\-]+\))?(!)?: .+$
```

### Components

| Component   | Required | Description                         |
| ----------- | -------- | ----------------------------------- |
| type        | Yes      | Category of change                  |
| scope       | No       | Context/module affected             |
| !           | No       | Breaking change indicator           |
| description | Yes      | Short summary (imperative)          |
| body        | No       | Detailed explanation                |
| footer      | No       | Metadata (issues, breaking changes) |

---

## Type Definitions

### feat (Feature)

New functionality for the user.

```
feat(auth): add Google OAuth login
feat(api): implement rate limiting
feat(ui): add dark mode toggle
feat: support multiple languages
```

**Use for**: New capability, endpoint, component, config option
**Not for**: Bug fixes (`fix`), performance (`perf`), tests (`test`)

### fix (Bug Fix)

Corrects a defect in existing functionality.

```
fix(auth): prevent session timeout on refresh
fix(api): handle null response from upstream
fix(parser): correct date parsing for leap years
fix: resolve memory leak in event handler
```

**Use for**: Incorrect behavior, edge cases, exceptions, security patches
**Not for**: New behavior (`feat`), intentional changes (`refactor`)

### docs (Documentation)

Documentation only changes.

```
docs(readme): add installation instructions
docs(api): update endpoint documentation
docs(contributing): add code style guide
docs: fix typos in comments
```

**Use for**: README, code comments, API docs, examples
**Not for**: Doc changes bundled with code (use code's type)

### style (Formatting)

Changes that don't affect code meaning (whitespace, formatting).

**Caveat**: In indentation-significant languages (Python, YAML, Makefile),
whitespace changes CAN affect behavior. Use `fix` or `refactor` for those.

```
style: fix indentation in auth module
style(lint): apply prettier formatting
style: remove trailing whitespace
style(imports): sort and organize imports
```

**Use for**: Formatting, whitespace, import organization, linter fixes
**Not for**: CSS affecting UI (`feat`/`fix`), runtime behavior changes

### refactor (Code Refactoring)

Code change that neither fixes a bug nor adds a feature.

```
refactor(auth): extract validation into separate module
refactor(db): simplify query builder logic
refactor: rename UserService to AccountService
refactor(api): convert callbacks to async/await
```

**Use for**: Restructuring, renaming, extraction, simplification (no behavior change)
**Not for**: Behavior changes (`feat`/`fix`), performance (`perf`)

### perf (Performance)

Improves performance without changing functionality.

```
perf(db): add index for user lookup
perf(api): implement response caching
perf(ui): lazy load heavy components
perf: reduce bundle size with tree shaking
```

**Use for**: Algorithm optimization, caching, bundle size, load times
**Not for**: Functionality changes bundled with optimization (`feat`)

### test (Testing)

Adding or correcting tests.

```
test(auth): add unit tests for login flow
test(api): add integration tests for user endpoint
test: increase coverage for utils module
test(e2e): add checkout flow tests
```

**Use for**: New tests, fixing tests, coverage, test utilities
**Not for**: Production code changes bundled with tests (use code's type)

### build (Build System)

Changes to build system or dependencies.

```
build: upgrade webpack to v5
build(deps): update lodash to 4.17.21
build: add Docker configuration
build(npm): update package-lock.json
```

**Use for**: Dependencies, build config, build tools, CI/CD scripts

### ci (Continuous Integration)

CI configuration changes.

```
ci: add GitHub Actions workflow
ci(travis): update node version matrix
ci: add automated release workflow
ci(docker): optimize build caching
```

**Use for**: CI/CD pipelines, workflows, CI configuration

### chore (Maintenance)

Maintenance tasks that don't fit other types.

```
chore: update .gitignore
chore: clean up unused files
chore(release): bump version to 2.0.0
chore: update license year
```

**Use for**: Repository maintenance, ignore files, version bumps, license updates

### revert (Revert)

Reverts a previous commit.

```
revert: revert "feat(auth): add OAuth login"

This reverts commit abc1234.
Reason: OAuth provider changed API requirements.
```

**Format:**

- Subject references original commit
- Body includes commit hash
- Optionally explain reason

---

## Scope Guidelines

### What Makes a Good Scope

```
✓ Short (1-2 words)
✓ Lowercase
✓ Consistent across commits
✓ Identifies affected area
✓ Meaningful to team
```

### Scope Categories

**By Module:**

```
auth, api, db, ui, core, utils, config
```

**By Feature:**

```
login, checkout, search, profile, settings
```

**By Layer:**

```
controller, service, repository, model, view
```

**By Component:**

```
Button, Modal, Header, UserCard, DataGrid
```

### When to Omit Scope

- Change affects entire codebase
- Change is truly global
- Scope would be too broad ("app", "all")
- Single-module project

---

## Subject Line Rules

### The 7 Rules

1. **Imperative mood** - "add" not "added" or "adds"
2. **Lowercase first letter** - After type/scope
3. **No period at end** - Save the character
4. **50 character limit** - Total subject line length
5. **What, not how** - Describe the change
6. **Be specific** - Avoid vague descriptions
7. **Complete thought** - Should stand alone

### Imperative Mood Guide

| Wrong          | Right       |
| -------------- | ----------- |
| added feature  | add feature |
| adds feature   | add feature |
| adding feature | add feature |
| fixed bug      | fix bug     |
| fixes bug      | fix bug     |
| updated docs   | update docs |

**Test:** "If applied, this commit will **\_**"

### Good vs Bad Examples

```
# Bad
feat: stuff
fix: bug fix
docs: updated
refactor: changes
feat(auth): added the new login feature for users

# Good
feat: add user avatar upload
fix: prevent crash on empty input
docs: add API authentication guide
refactor: extract validation logic
feat(auth): add OAuth2 login flow
```

---

## Body Guidelines

### When to Include Body

- Complex changes needing explanation
- Non-obvious reasoning
- Multiple related changes
- Breaking changes (with details)

### Body Format

```
<type>(<scope>): <subject>

<body - wrap at 72 characters>

<footer>
```

### Body Content

Explain:

- **What** changed (if not obvious from subject)
- **Why** the change was needed
- **Context** that helps reviewers

Don't explain:

- **How** (code shows this)
- Implementation details (unless critical)

### Example with Body

```
fix(parser): handle timezone offsets with minutes

The date parser was failing for timezones like +05:30 or -09:45
because the regex only expected hour offsets.

This affected users in India, Nepal, and other regions with
non-hour timezone offsets.

Updated regex to handle all ISO 8601 timezone formats.
```

---

## Footer Conventions

### Issue References

```
Closes #123
Fixes #456
Resolves #789
Refs #101, #102
```

### Co-authors

```
Co-authored-by: Name <email@example.com>
Co-authored-by: Another <another@example.com>
```

### Reviewed By

```
Reviewed-by: Name <email@example.com>
```

### Breaking Change Footer

```
BREAKING CHANGE: <description>

<migration instructions>
```

### Multiple Footers

```
feat(api)!: change response format

Response now returns paginated results by default.

BREAKING CHANGE: All list endpoints now return paginated response.
Migration: Update clients to handle { data: [], meta: { page, total } }

Closes #234
Refs #200
Co-authored-by: Jane <jane@example.com>
```

---

## Breaking Changes

### Indicating Breaking Changes

#### Method 1: Exclamation mark

```
feat(api)!: change authentication header format
```

#### Method 2: Footer

```
feat(api): change authentication header format

BREAKING CHANGE: Auth header now uses Bearer token format.
```

#### Method 3: Both (recommended for major changes)

```
feat(api)!: change authentication header format

BREAKING CHANGE: Auth header changed from X-Auth-Token to
standard Authorization: Bearer <token> format.

Migration:
1. Update all API clients to use Authorization header
2. Token format remains unchanged
3. X-Auth-Token will be removed in v3.0
```

### What Constitutes Breaking Change

```
✓ API response format change
✓ Required parameter added
✓ Endpoint removed or renamed
✓ Authentication method change
✓ Database schema change (without migration)
✓ Configuration format change
✓ Dependency major version bump
✓ Dropped support for platform/version
```

---

## Examples by Type

### Feature Examples

```
feat(auth): add two-factor authentication
feat(api): implement GraphQL subscriptions
feat(ui): add drag-and-drop file upload
feat(search): add fuzzy matching support
feat: support configuration via environment variables
```

### Fix Examples

```
fix(auth): prevent token refresh race condition
fix(api): return 404 instead of 500 for missing resource
fix(ui): correct button alignment on mobile
fix(cache): invalidate stale entries on update
fix: handle unicode characters in filenames
```

### Refactor Examples

```
refactor(auth): migrate from callbacks to promises
refactor(db): extract repository pattern
refactor(api): consolidate error handling
refactor: rename User to Account across codebase
refactor(ui): convert class components to hooks
```

---

**Related Files:**

- [SKILL.md](SKILL.md) - Main skill documentation
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Automatic type detection patterns
- [MESSAGE_TEMPLATES.md](MESSAGE_TEMPLATES.md) - Ready-to-use templates
