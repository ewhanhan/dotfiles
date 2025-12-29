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
^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9\-]+\))?(!)?: .{1,72}$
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

**Use when:**

- Adding new capability
- Implementing new endpoint
- Creating new component
- Adding new configuration option

**Don't use when:**

- Fixing existing feature (use `fix`)
- Improving performance (use `perf`)
- Adding tests for existing code (use `test`)

### fix (Bug Fix)

Corrects a defect in existing functionality.

```
fix(auth): prevent session timeout on refresh
fix(api): handle null response from upstream
fix(parser): correct date parsing for leap years
fix: resolve memory leak in event handler
```

**Use when:**

- Correcting incorrect behavior
- Fixing edge cases
- Resolving exceptions/errors
- Patching security vulnerabilities

**Don't use when:**

- Adding new behavior (use `feat`)
- Changing behavior intentionally (use `feat` or `refactor`)

### docs (Documentation)

Documentation only changes.

```
docs(readme): add installation instructions
docs(api): update endpoint documentation
docs(contributing): add code style guide
docs: fix typos in comments
```

**Use when:**

- Updating README
- Adding/updating code comments
- Updating API documentation
- Adding examples

**Don't use when:**

- Code changes accompany doc changes (use appropriate type)

### style (Formatting)

Changes that don't affect code meaning.

```
style: fix indentation in auth module
style(lint): apply prettier formatting
style: remove trailing whitespace
style(imports): sort and organize imports
```

**Use when:**

- Formatting changes
- Whitespace adjustments
- Import organization
- Linter fixes (non-functional)

**Don't use when:**

- CSS/styling changes that affect UI (use `feat` or `fix`)
- Any change affecting runtime behavior

### refactor (Code Refactoring)

Code change that neither fixes a bug nor adds a feature.

```
refactor(auth): extract validation into separate module
refactor(db): simplify query builder logic
refactor: rename UserService to AccountService
refactor(api): convert callbacks to async/await
```

**Use when:**

- Restructuring code without behavior change
- Renaming variables/functions/classes
- Extracting methods or modules
- Simplifying complex logic

**Don't use when:**

- Behavior changes (use `feat` or `fix`)
- Performance improvements (use `perf`)

### perf (Performance)

Improves performance without changing functionality.

```
perf(db): add index for user lookup
perf(api): implement response caching
perf(ui): lazy load heavy components
perf: reduce bundle size with tree shaking
```

**Use when:**

- Optimizing algorithms
- Adding caching
- Reducing bundle size
- Improving load times

**Don't use when:**

- Functionality also changes (use `feat`)

### test (Testing)

Adding or correcting tests.

```
test(auth): add unit tests for login flow
test(api): add integration tests for user endpoint
test: increase coverage for utils module
test(e2e): add checkout flow tests
```

**Use when:**

- Adding new tests
- Fixing broken tests
- Improving test coverage
- Adding test utilities

**Don't use when:**

- Production code also changes (use appropriate type)

### build (Build System)

Changes to build system or dependencies.

```
build: upgrade webpack to v5
build(deps): update lodash to 4.17.21
build: add Docker configuration
build(npm): update package-lock.json
```

**Use when:**

- Updating dependencies
- Changing build configuration
- Adding build tools
- Modifying CI/CD scripts

### ci (Continuous Integration)

CI configuration changes.

```
ci: add GitHub Actions workflow
ci(travis): update node version matrix
ci: add automated release workflow
ci(docker): optimize build caching
```

**Use when:**

- CI/CD pipeline changes
- Adding/modifying workflows
- Updating CI configuration

### chore (Maintenance)

Maintenance tasks that don't fit other types.

```
chore: update .gitignore
chore: clean up unused files
chore(release): bump version to 2.0.0
chore: update license year
```

**Use when:**

- Repository maintenance
- Updating ignore files
- Version bumps
- License updates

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
2. **Capitalize first letter** - After type/scope
3. **No period at end** - Save the character
4. **72 character limit** - Hard limit for subject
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

**Method 1: Exclamation mark**

```
feat(api)!: change authentication header format
```

**Method 2: Footer**

```
feat(api): change authentication header format

BREAKING CHANGE: Auth header now uses Bearer token format.
```

**Method 3: Both (recommended for major changes)**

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
