# Commit Message Templates & Examples

Comprehensive library of conventional commit messages with real-world examples.

## Table of Contents

1. [Message Structure](#message-structure)
2. [Type-Specific Templates](#type-specific-templates)
3. [Real-World Examples](#real-world-examples)
4. [Breaking Changes](#breaking-changes)
5. [Multi-Paragraph Bodies](#multi-paragraph-bodies)

---

## Message Structure

### Complete Format

```
<type>(<scope>): <subject>

<body>

<footer>
```

### Field Guidelines

**Type:** (required)
- Must be one of: feat, fix, docs, style, refactor, perf, test, chore, ci, security, revert

**Scope:** (optional)
- Noun describing section of codebase
- Use parentheses: `(auth)`, `(api)`, `(ui)`
- Can be nested: `(api/users)`, `(ui/dashboard)`

**Subject:** (required)
- Imperative mood: "add" not "added" or "adds"
- No capitalization: "add feature" not "Add feature"
- No period at end
- Max 50 chars (warn at >50, error at >72)

**Body:** (optional)
- Explain WHY, not WHAT (code shows WHAT)
- Wrap at 72 characters
- Blank line after subject
- Multiple paragraphs OK

**Footer:** (optional)
- Issue references: `Refs: #123`, `Fixes: #456`
- Breaking changes: `BREAKING CHANGE: description`
- Co-authors: `Co-authored-by: Name <email>`

---

## Type-Specific Templates

### FEAT (New Features)

**Basic:**
```
feat(scope): add new feature
```

**With body:**
```
feat(auth): implement JWT authentication

Add JWT-based authentication with refresh token support.
Includes middleware for route protection and automatic
token refresh logic when tokens expire.

Refs: #234
```

**Breaking change:**
```
feat(api)!: require authentication for all endpoints

BREAKING CHANGE: All API endpoints now require authentication.
Previously public endpoints now return 401 without valid token.

Migration:
1. Update client to include Authorization header
2. Obtain API token from /auth/login endpoint
3. Pass token in all subsequent requests

Refs: #567
```

**Multi-scope:**
```
feat(api,ui): add user profile management

- API: Add profile endpoints (GET/PUT /api/profile)
- UI: Create profile page with edit functionality
- Add profile image upload support
```

### FIX (Bug Fixes)

**Simple:**
```
fix(api): resolve timeout in user lookup
```

**With explanation:**
```
fix(auth): correct token expiry calculation

Token expiry was off by 1 hour due to timezone handling.
The calculation used local time instead of UTC, causing
tokens to expire prematurely for users in negative UTC offsets.

Changed to use UTC timestamps consistently.

Fixes: #789
```

**Critical fix:**
```
fix(db)!: prevent duplicate user creation race condition

BREAKING CHANGE: Added unique constraint on users.email.
Duplicate signups now throw error instead of creating duplicates.

Database migration required: npm run migrate

Fixes: #890
```

**Multiple issues:**
```
fix(api): resolve multiple validation issues

- Fix email validation regex (accept + character)
- Correct phone number format validation
- Handle null values in optional fields

Fixes: #123, #124, #125
```

### DOCS (Documentation)

**Simple:**
```
docs: update installation instructions
```

**Comprehensive:**
```
docs(api): add complete API reference documentation

- Document all endpoints with examples
- Add authentication section
- Include error code reference
- Add rate limiting information
```

**README update:**
```
docs: improve README with quick start guide

Reorganized README to prioritize getting started quickly.
Added prerequisites section and step-by-step setup guide.
Moved advanced topics to separate docs.
```

### REFACTOR (Code Restructuring)

**Simple:**
```
refactor(auth): simplify token validation logic
```

**Extraction:**
```
refactor(api): extract validation to middleware

Move validation logic from route handlers to reusable
middleware functions. Reduces code duplication and makes
validation easier to test and maintain.

No behavior changes.
```

**File reorganization:**
```
refactor: reorganize project structure

Move source files to src/ directory and tests to __tests__.
Update import paths and build configuration accordingly.

No functional changes.
```

### PERF (Performance Improvements)

**Simple:**
```
perf(db): add index on users.email
```

**With metrics:**
```
perf(api): implement response caching

Add Redis-based caching for frequently accessed endpoints.
Reduces average response time from 450ms to 45ms (90% improvement).

Cached endpoints:
- GET /api/users (5 min TTL)
- GET /api/posts (2 min TTL)
```

**Optimization:**
```
perf(ui): lazy load component modules

Reduce initial bundle size by 40% through code splitting
and lazy loading of less frequently used components.

Bundle sizes:
- Before: 850 KB
- After: 510 KB (40% reduction)
```

### TEST (Tests)

**Simple:**
```
test(auth): add login validation tests
```

**Comprehensive:**
```
test(api): add integration tests for user endpoints

Add comprehensive test coverage for user CRUD operations:
- Create user (success and validation errors)
- Get user by ID (found and not found)
- Update user (success, unauthorized, not found)
- Delete user (success, unauthorized, not found)

Coverage increased from 45% to 89%.
```

**Test refactoring:**
```
test: refactor to use test fixtures

Extract common test data to fixtures/ directory.
Makes tests more maintainable and reduces duplication.
```

### CHORE (Build/Tooling)

**Dependencies:**
```
chore(deps): upgrade to React 18

Update React and React DOM to v18.2.0.
Update related packages for compatibility.
```

**Dependency security:**
```
chore(deps): update dependencies for security patches

Address 3 high and 5 moderate severity vulnerabilities:
- jsonwebtoken: CVE-2022-23529 (high)
- minimatch: CVE-2022-3517 (moderate)
- qs: CVE-2022-24999 (moderate)
```

**Build configuration:**
```
chore(build): add source maps for production

Enable source maps in production build for better
error tracking and debugging. Adds ~15% to bundle size
but significantly improves error diagnostics.
```

**Tooling:**
```
chore: add ESLint and Prettier

Configure code quality tools:
- ESLint with TypeScript and React rules
- Prettier for consistent formatting
- Pre-commit hooks with Husky
- VSCode settings for auto-format on save
```

### CI (Continuous Integration)

**Simple:**
```
ci: add automated testing workflow
```

**Complete workflow:**
```
ci: add GitHub Actions workflow for PR validation

Add workflow that runs on pull requests:
- Lint check (ESLint)
- Type check (TypeScript)
- Unit tests (Jest)
- Integration tests
- Build verification

Workflow fails PR if any step fails.
```

**Deployment:**
```
ci: add automatic deployment to staging

Deploy to staging environment on merge to develop branch.
Includes database migrations and health check verification.
```

### STYLE (Formatting)

**Simple:**
```
style: format code with Prettier
```

**Comprehensive:**
```
style: apply consistent code formatting

- Run Prettier on all source files
- Enforce 2-space indentation
- Add trailing commas
- Use single quotes consistently
```

### SECURITY (Security Fixes)

**Simple:**
```
security: update dependencies for CVE fixes
```

**Detailed:**
```
security(auth): add rate limiting to login endpoint

Implement rate limiting to prevent brute force attacks:
- Max 5 attempts per IP per 15 minutes
- Returns 429 Too Many Requests when exceeded
- Automatic reset after cooldown period

Addresses: OWASP A07:2021 - Authentication Failures
```

**Critical:**
```
security(api)!: fix SQL injection vulnerability

BREAKING CHANGE: Strict parameter validation now enforced.
Requests with suspicious patterns are rejected with 400.

Previously:
- Raw SQL queries with user input
- No parameter validation

Now:
- Parameterized queries only
- Strict input validation
- Pattern-based attack detection

This may break clients sending malformed requests.
They must be updated to send properly formatted data.

CVE: Pending assignment
```

---

## Real-World Examples

### Example 1: Multi-File Feature

**Changes:**
```
M  src/api/routes/posts.ts       (+45, -10)
A  src/api/middleware/cache.ts   (+80, -0)
M  src/config/redis.ts           (+15, -0)
M  package.json                  (+2, -0)
```

**Message:**
```
feat(api): add response caching for posts endpoint

Implement Redis-based caching to improve performance
of the posts listing endpoint. Cache is invalidated
on post create/update/delete operations.

Configuration:
- TTL: 5 minutes
- Max entries: 1000
- Eviction: LRU

Reduces average response time from 340ms to 12ms.

Refs: #456
```

### Example 2: Complex Bug Fix

**Changes:**
```
M  src/auth/jwt.ts               (+12, -8)
M  src/api/middleware/auth.ts    (+5, -3)
A  src/auth/__tests__/jwt.test.ts (+45, -0)
```

**Message:**
```
fix(auth): resolve timezone bug in token expiry

Token expiry validation was using local timezone instead
of UTC, causing tokens to expire early for users in
negative UTC offset timezones.

Root cause:
- Date.now() returns UTC timestamp
- token.expiresAt was stored as local time
- Comparison mixed UTC and local time

Fix:
- Store token.expiresAt as UTC timestamp
- Use consistent UTC for all time comparisons
- Add test coverage for multiple timezones

This bug affected approximately 12% of users (those in
UTC-5 through UTC-12 timezones).

Fixes: #789
```

### Example 3: Breaking API Change

**Changes:**
```
M  src/api/routes/users.ts       (+25, -40)
M  src/api/middleware/auth.ts    (+35, -0)
M  docs/api.md                   (+50, -10)
```

**Message:**
```
feat(api)!: require authentication for user endpoints

BREAKING CHANGE: All /api/users/* endpoints now require
authentication. Previously, GET /api/users and
GET /api/users/:id were public.

Affected endpoints:
- GET /api/users (list users)
- GET /api/users/:id (get user details)
- GET /api/users/:id/posts (get user posts)

Migration guide:

1. Obtain authentication token:
   POST /api/auth/login
   { "email": "user@example.com", "password": "..." }

2. Include token in requests:
   Authorization: Bearer <token>

3. Update client code:
   ```javascript
   const token = await getAuthToken();
   const response = await fetch('/api/users', {
     headers: { 'Authorization': `Bearer ${token}` }
   });
   ```

Public endpoints still available:
- POST /api/auth/login (login)
- POST /api/auth/register (register)

Rationale: Prevents data scraping and ensures proper
rate limiting per authenticated user.

Refs: #567, #589
Co-authored-by: Jane Doe <jane@example.com>
```

### Example 4: Large Refactoring

**Changes:**
```
R  src/utils/password.ts → src/auth/crypto.ts  (+30, -25)
M  src/auth/register.ts                         (+5, -15)
M  src/auth/login.ts                            (+5, -15)
M  src/auth/reset.ts                            (+5, -15)
```

**Message:**
```
refactor(auth): consolidate password crypto utilities

Extract and enhance password hashing utilities:
- Moved from src/utils/password.ts to src/auth/crypto.ts
- Added configurable bcrypt rounds
- Added timing-safe comparison
- Improved error handling

Benefits:
- Single source of truth for crypto operations
- Consistent security configuration
- Easier to audit and test
- Reduces code duplication by 60 lines

No behavioral changes - all existing functionality
preserved. Hash format and verification logic unchanged.
```

### Example 5: Hotfix with Revert

**First commit (broken):**
```
feat(api): add request deduplication

Refs: #890
```

**Revert commit:**
```
revert: revert "feat(api): add request deduplication"

This reverts commit a1b2c3d4.

Reverting due to high error rate in production (23%).
The deduplication logic was too aggressive and blocked
legitimate duplicate requests (e.g., retry on timeout).

Will redesign with:
- Shorter deduplication window
- Request fingerprinting instead of full body hash
- Configurable bypass for specific endpoints

Refs: #890, #891
```

---

## Breaking Changes

### Format

```
<type>(<scope>)!: <subject>

<body explaining change>

BREAKING CHANGE: <description of breaking change>

<migration instructions>

<footer>
```

### Examples

**API contract change:**
```
feat(api)!: change user response format

BREAKING CHANGE: User API response format changed.

Before:
{
  "id": 1,
  "full_name": "John Doe",
  "user_email": "john@example.com"
}

After:
{
  "id": 1,
  "name": "John Doe",
  "email": "john@example.com",
  "profile": {
    "avatar": "...",
    "bio": "..."
  }
}

Migration:
Update client code to use new field names:
- full_name → name
- user_email → email
```

**Removed functionality:**
```
refactor(api)!: remove deprecated v1 endpoints

BREAKING CHANGE: v1 API endpoints removed.
All clients must upgrade to v2 API.

Removed:
- /api/v1/users
- /api/v1/posts
- /api/v1/comments

Migration:
1. Update API base URL: /api/v1 → /api/v2
2. Update response handling (see v2 docs)
3. Update error handling (new error format)

v1 API was deprecated 6 months ago and has <1% traffic.

Refs: #678
```

**Configuration change:**
```
chore(config)!: require explicit environment configuration

BREAKING CHANGE: Environment variables must be explicitly set.
Default values removed for security.

Required variables (previously had defaults):
- DATABASE_URL (no default)
- JWT_SECRET (no default)
- REDIS_URL (no default)

Migration:
1. Copy .env.example to .env
2. Fill in all required values
3. Deploy with new environment configuration

This prevents accidental use of insecure defaults
in production environments.
```

---

## Multi-Paragraph Bodies

### When to Use

Use multi-paragraph body when:
- Change is complex and needs detailed explanation
- Need to explain WHY, not just WHAT
- Need to document decision rationale
- Breaking change with migration steps
- Multiple related changes in one commit

### Format

```
<subject>

<paragraph 1: context and motivation>

<paragraph 2: approach and implementation>

<paragraph 3: impact and considerations>

<footer>
```

### Example

```
perf(db): optimize user query performance

The user listing endpoint was taking 2-3 seconds under
load due to inefficient queries. Profiling showed that
the main bottleneck was the lack of database indexes
and N+1 query problems.

Added composite indexes on frequently queried columns:
- (email, active) for login queries
- (created_at, active) for listing queries
- (role, department) for admin queries

Refactored queries to use eager loading instead of
separate queries for related data. This reduces the
query count from N+1 to 2 queries total.

Results:
- Average response time: 2.3s → 0.18s (92% improvement)
- P95 response time: 4.1s → 0.35s (91% improvement)
- Database load: reduced by 78%
- No behavior changes

Refs: #890
```

---

## Common Patterns

### Issue References

```
Refs: #123
Fixes: #456
Closes: #789
Resolves: #890
```

**Multiple issues:**
```
Fixes: #123, #124, #125
Closes: #456
Refs: #789, #790
```

**JIRA/Other trackers:**
```
Refs: PROJ-123
Fixes: PROJ-456
```

### Co-authors

```
Co-authored-by: Jane Doe <jane@example.com>
Co-authored-by: Bob Smith <bob@example.com>
```

### Related Work

```
See also: #456, #457
Depends on: #345
Part of: #890
```

---

## Message Quality Checklist

- [ ] Type is valid conventional commit type
- [ ] Scope is descriptive noun (if used)
- [ ] Subject uses imperative mood ("add" not "added")
- [ ] Subject is lowercase (except proper nouns)
- [ ] Subject has no period at end
- [ ] Subject is ≤50 chars (warn if >50, error if >72)
- [ ] Body explains WHY, not WHAT
- [ ] Body lines wrapped at 72 chars
- [ ] Blank line between subject and body
- [ ] Breaking changes clearly marked with BREAKING CHANGE:
- [ ] Migration instructions provided (if breaking)
- [ ] Issue references included (if applicable)
- [ ] Co-authors credited (if pair/mob programming)

---

## Summary

**Key principles:**
- Subject: What changed (imperative mood)
- Body: Why it changed (motivation and context)
- Footer: References and metadata

**Remember:**
- Clear subjects make git log useful
- Good bodies help future developers (including future you)
- Proper formatting enables automation and tooling
- Breaking changes need clear migration paths

**When in doubt:**
- Err on the side of more detail
- Explain WHY, not WHAT
- Think: "Will this make sense in 6 months?"
