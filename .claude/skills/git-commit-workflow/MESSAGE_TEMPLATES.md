# Message Templates

Ready-to-use commit message templates for common scenarios.

## Table of Contents

- [By Type](#by-type)
- [By Scenario](#by-scenario)
- [Special Cases](#special-cases)
- [Template Variables](#template-variables)

---

## By Type

### feat (Feature)

```
# Simple feature
feat(<scope>): add <feature_name>

# Feature with body
feat(<scope>): add <feature_name>

<detailed description of what was added>

# Feature with issue reference
feat(<scope>): add <feature_name>

Closes #<issue_number>

# Breaking feature
feat(<scope>)!: <description>

BREAKING CHANGE: <what breaks and why>

Migration: <how to migrate>
```

**Examples:**

```
feat(auth): add OAuth2 Google login
feat(api): implement rate limiting for public endpoints
feat(ui): add dark mode toggle in settings

feat(search): add fuzzy matching

Implements fuzzy search using Fuse.js for better
user experience when searching products.

Closes #234

feat(api)!: change pagination response format

BREAKING CHANGE: List endpoints now return { data: [], meta: {} }
instead of plain arrays.

Migration: Update API clients to destructure response.data
```

### fix (Bug Fix)

```
# Simple fix
fix(<scope>): <what was fixed>

# Fix with explanation
fix(<scope>): <what was fixed>

<root cause and solution>

# Fix with issue reference
fix(<scope>): <what was fixed>

Fixes #<issue_number>
```

**Examples:**

```
fix(auth): prevent session timeout on page refresh
fix(api): return 404 instead of 500 for missing resources
fix(parser): handle dates with minute timezone offsets

fix(checkout): correct tax calculation for EU customers

Tax was calculated before discount was applied, resulting
in overcharging customers in EU regions.

Now applies discount before calculating VAT.

Fixes #456
```

### docs (Documentation)

```
docs: <what documentation changed>
docs(<scope>): <what documentation changed>
```

**Examples:**

```
docs: add API authentication guide
docs(readme): update installation instructions
docs(contributing): add code style guidelines
docs(api): document rate limiting headers
```

### style (Formatting)

```
style: <what was formatted>
style(<scope>): <what was formatted>
```

**Examples:**

```
style: apply prettier formatting
style(auth): fix indentation
style: organize imports alphabetically
style(api): remove trailing whitespace
```

### refactor (Refactoring)

```
refactor(<scope>): <what was restructured>

<why this improves the code>
```

**Examples:**

```
refactor(auth): extract token validation to separate module
refactor(db): convert callbacks to async/await
refactor: rename UserService to AccountService
refactor(api): consolidate error handling middleware

refactor(checkout): extract payment processing

Moved payment logic from CheckoutController to dedicated
PaymentService for better separation of concerns and
testability.
```

### perf (Performance)

```
perf(<scope>): <what was optimized>

<performance improvement details>
```

**Examples:**

```
perf(api): add Redis caching for user lookups
perf(ui): lazy load dashboard widgets
perf(db): add index on users.email column
perf: reduce bundle size with tree shaking

perf(search): implement search result caching

Search results are now cached for 5 minutes,
reducing database load by ~60% during peak hours.

Query time improved from avg 200ms to 15ms for cached results.
```

### test (Testing)

```
test(<scope>): <what was tested>
```

**Examples:**

```
test(auth): add unit tests for login flow
test(api): add integration tests for user endpoints
test: increase coverage for utils module
test(e2e): add checkout flow tests
```

### build (Build)

```
build: <what build change>
build(deps): <dependency change>
```

**Examples:**

```
build: upgrade webpack to v5
build(deps): update lodash to 4.17.21
build: add Docker multi-stage build
build(npm): regenerate package-lock.json
```

### ci (CI/CD)

```
ci: <what CI change>
ci(<platform>): <what CI change>
```

**Examples:**

```
ci: add GitHub Actions workflow
ci(travis): update node version matrix
ci: add automated release workflow
ci(docker): optimize build caching
```

### chore (Maintenance)

```
chore: <what maintenance task>
```

**Examples:**

```
chore: update .gitignore
chore: clean up unused dependencies
chore(release): bump version to 2.0.0
chore: update copyright year in LICENSE
```

### revert (Revert)

```
revert: <original commit subject>

This reverts commit <hash>.

<reason for reverting>
```

**Examples:**

```
revert: feat(auth): add OAuth2 Google login

This reverts commit abc1234def5678.

OAuth provider changed their API requirements.
Will re-implement after updating to new spec.
```

---

## By Scenario

### New API Endpoint

```
feat(api): add GET /users/:id endpoint

Implements user profile retrieval with:
- Basic user info
- Public profile fields only
- Rate limited to 100 req/min

Closes #123
```

### Database Migration

```
feat(db): add email_verified column to users table

Migration adds nullable boolean column with default false.
Existing users will need to verify email on next login.

Breaking for: user queries expecting all columns
```

### Bug Fix with Regression Test

```
fix(parser): handle timezone offsets with minutes

The date parser failed for timezones like +05:30 because
regex only expected hour-only offsets (+05:00).

Added support for all ISO 8601 timezone formats.
Added regression test to prevent future breaks.

Fixes #789
```

### Dependency Security Update

```
build(deps): update lodash to 4.17.21

Addresses CVE-2021-23337 (prototype pollution).
No breaking changes expected.

Security: https://nvd.nist.gov/vuln/detail/CVE-2021-23337
```

### Config Change

```
chore(config): update ESLint rules

- Enable no-unused-vars as error
- Add import/order rule
- Disable no-console for dev

Matches team style guide v2.0
```

### Hotfix

```
fix(auth)!: invalidate all sessions on password change

CRITICAL: Previously, changing password did not invalidate
existing sessions, allowing compromised sessions to persist.

Now invalidates all sessions when password changes.
Users will need to re-authenticate on all devices.

Security: Internal audit finding SEC-2024-001
```

---

## Special Cases

### Co-authored Commits

```
feat(ui): add responsive navigation

Implements mobile-first navigation with:
- Hamburger menu for mobile
- Dropdown for desktop
- Keyboard accessible

Co-authored-by: Jane Doe <jane@example.com>
Co-authored-by: Bob Smith <bob@example.com>
```

### Commits Closing Multiple Issues

```
fix(api): normalize error responses

Standardizes error response format across all endpoints:
- Consistent error code field
- Human-readable message
- Request ID for debugging

Closes #100, #105, #112
```

### WIP Commits (For Squashing Later)

```
WIP: auth flow progress

- Added login form
- TODO: validation
- TODO: error handling

DO NOT MERGE - work in progress
```

### Empty Commits (CI Triggers)

```
chore: trigger CI rebuild

Empty commit to re-run failed CI pipeline.
Previous failure was due to flaky test in unrelated PR.
```

### Merge Commits

```
Merge branch 'feature/oauth' into main

Adds OAuth2 authentication support:
- Google login
- GitHub login
- Token refresh flow

See PR #234 for full discussion.
```

---

## Template Variables

### Placeholder Reference

| Variable         | Description             | Example                |
| ---------------- | ----------------------- | ---------------------- |
| `<scope>`        | Module/feature affected | `auth`, `api`, `ui`    |
| `<description>`  | Short summary           | `add login validation` |
| `<issue_number>` | Issue/ticket number     | `123`, `JIRA-456`      |
| `<hash>`         | Commit hash             | `abc1234`              |
| `<cve>`          | CVE identifier          | `CVE-2021-23337`       |

### Fill-in Templates

**Feature:**

```
feat(__SCOPE__): __SHORT_DESCRIPTION__

__DETAILED_DESCRIPTION__

Closes #__ISSUE__
```

**Fix:**

```
fix(__SCOPE__): __WHAT_WAS_FIXED__

__ROOT_CAUSE__

__SOLUTION__

Fixes #__ISSUE__
```

**Breaking Change:**

```
__TYPE__(__SCOPE__)!: __DESCRIPTION__

BREAKING CHANGE: __WHAT_BREAKS__

Migration: __HOW_TO_MIGRATE__

__ISSUE_REFS__
```

---

**Related Files:**

- [SKILL.md](SKILL.md) - Main skill documentation
- [CONVENTIONAL_COMMITS.md](CONVENTIONAL_COMMITS.md) - Full format specification
- [TYPE_DETECTION.md](TYPE_DETECTION.md) - Automatic type selection
