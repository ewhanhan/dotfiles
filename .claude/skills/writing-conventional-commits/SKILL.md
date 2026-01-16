---
name: writing-conventional-commits
description: This skill should be used when the user asks to "write a commit message", "create a git commit", "format a commit", "follow conventional commits", "write a feat commit", "write a fix commit", or mentions commit message conventions, git commit formatting, or reviewing commit history. Provides Conventional Commits v1.0.0 specification guidance including format rules, commit types (feat, fix, docs, etc.), scopes, and best practices.
allowed-tools: Read, Grep, Bash(git:*)
---

# Conventional Commits

This skill provides guidance for writing Git commits that follow the Conventional Commits specification (v1.0.0).

## Purpose

Conventional Commits is a specification for adding human and machine-readable meaning to commit messages. It provides an easy set of rules for creating an explicit commit history, which makes it easier to understand project changes and improve collaboration.

## When to Use This Skill

- Creating or writing git commits
- Reviewing commit messages
- Writing clear, structured commit messages
- Collaborating on projects with multiple contributors

## Specification

The key words "MUST", "MUST NOT", "REQUIRED", "SHALL", "SHALL NOT", "SHOULD", "SHOULD NOT", "RECOMMENDED", "MAY", and "OPTIONAL" in this document are to be interpreted as described in [RFC 2119](https://www.ietf.org/rfc/rfc2119.txt).

1. Commits MUST be prefixed with a type, which consists of a noun, `feat`, `fix`, etc., followed
   by the OPTIONAL scope, OPTIONAL !, OPTIONAL second !, and REQUIRED terminal colon and space.
2. The type `feat` MUST be used when a commit adds a new feature to your application or library.
3. The type `fix` MUST be used when a commit represents a bug fix for your application.
4. A scope MAY be provided after a type. A scope MUST consist of a noun describing a
   section of the codebase surrounded by parentheses, e.g., `fix(parser):`
5. A description MUST immediately follow the colon and space after the type/scope prefix.
   The description is a short summary of the code changes, e.g., _fix: array parsing issue when multiple spaces were contained in string_.
6. A longer commit body MAY be provided after the short description, providing additional contextual information about the code changes. The body MUST begin one blank line after the description.
7. A commit body is free-form and MAY consist of any number of newline separated paragraphs.
8. One or more footers MAY be provided one blank line after the body. Each footer MUST consist of
   a word token, followed by either a `:<space>` or `<space>#` separator, followed by a string value (this is inspired by the
   [git trailer convention](https://git-scm.com/docs/git-interpret-trailers)).
9. A footer's token MUST use `-` in place of whitespace characters, e.g., `Acked-by` (this helps differentiate
   the footer section from a multi-paragraph body). An exception is made for `BREAKING CHANGE` and `INITIAL STABLE RELEASE`, which MAY also be used as a token.
10. A footer's value MAY contain spaces and newlines, and parsing MUST terminate when the next valid footer
    token/separator pair is observed.
11. Breaking changes MUST be indicated in the type/scope prefix of a commit, or as an entry in the
    footer.
12. If included as a footer, a breaking change MUST consist of the uppercase text BREAKING CHANGE, followed by a colon, space, and description, e.g.,
    _BREAKING CHANGE: environment variables now take precedence over config files_.
13. If included in the type/scope prefix, breaking changes MUST be indicated by a
    ! immediately before the `:`. If ! is used, `BREAKING CHANGE:` MAY be omitted from the footer section,
    and the commit description SHALL be used to describe the breaking change.
14. Types other than `feat` and `fix` MAY be used in your commit messages, e.g., _docs: updated ref docs._
15. The units of information that make up conventional commits MUST NOT be treated as case sensitive by implementors, with the exception of BREAKING CHANGE and INITIAL STABLE RELEASE which MUST be uppercase.
16. BREAKING-CHANGE MUST be synonymous with BREAKING CHANGE, when used as a token in a footer.
17. Graduating a pre-release 0.y.z version to 1.0.0 MUST be signaled by at least one of:
    1. Including !! in the type/scope prefix immediately before the `:`
    2. Providing `INITIAL STABLE RELEASE:` in the footer section.

## Commit Message Structure

### Basic Format

The commit message should be structured as follows:

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

### Examples

```
feat: add user authentication
feat(api): add JWT token generation
fix: resolve memory leak in image processor
docs: update README with setup instructions
refactor(database): optimize user query performance
```

## Commit Types

### Primary Types

**feat** - A new feature for the user

```
feat: add export to PDF functionality
feat(api): add webhook signature verification
```

**fix** - A bug fix for the user

```
fix: resolve login redirect loop
fix(api): handle null response from GitHub webhook
```

**docs** - Documentation only changes

```
docs: update API endpoint documentation
docs(readme): add troubleshooting section
```

**style** - Changes that don't affect code meaning (formatting, whitespace)

```
style: format code with StandardRB
style(css): update button padding
```

**refactor** - Code change that neither fixes a bug nor adds a feature

```
refactor: extract user validation to service object
refactor(models): simplify tenant scoping logic
```

**perf** - Performance improvements

```
perf: add database index for user lookups
perf(queries): reduce N+1 queries in artifacts index
```

**test** - Adding or updating tests

```
test: add specs for user authentication
test(integration): add webhook processing tests
```

**chore** - Changes to build process, dependencies, or maintenance

```
chore: update Rails to 7.2.0
chore(deps): bump sidekiq from 7.1.0 to 7.2.0
```

### Additional Types (Less Common)

**build** - Changes to build system or dependencies

```
build: configure Docker for production
build(webpack): update asset compilation settings
```

**ci** - Changes to CI configuration

```
ci: add security scanning to GitHub Actions
ci(tests): run RSpec in parallel
```

**revert** - Reverts a previous commit

```
revert: revert "feat: add export feature"

This reverts commit abc123.
```

## Scope (Optional)

Scope provides additional context about what part of the codebase changed:

```
feat(auth): add two-factor authentication
fix(api): handle rate limit errors
docs(contributing): update PR guidelines
refactor(services): extract common validation logic
```

**Common scope examples:**

- `auth` - Authentication/authorization
- `api` - API endpoints
- `ui` - User interface components
- `database` or `db` - Database models/migrations
- `services` - Service objects
- `jobs` - Background jobs
- `tests` - Test suite
- `deps` - Dependencies
- `config` - Configuration changes
- `docs` - Documentation

Choose scopes that match your project's architecture and domain areas.

## Description

The description is a short summary of the code change:

**Rules:**

- Use imperative, present tense: "add" not "added" or "adds"
- Don't capitalize first letter
- No period (.) at the end
- Keep under 72 characters (ideally under 50)

### Imperative Mood

_Imperative mood_ means "spoken or written as if giving a command or instruction." Git itself uses the imperative whenever it creates a commit on your behalf (e.g., `Merge branch 'myfeature'`, `Revert "Add the thing"`).

**A properly formed description should complete the sentence:**

> If applied, this commit will _your description here_

For example:

- If applied, this commit will _add user authentication_ ✓
- If applied, this commit will _fix memory leak in parser_ ✓
- If applied, this commit will _~~added user authentication~~_ ✗
- If applied, this commit will _~~fixing memory leak~~_ ✗

**Good descriptions:**

```
add user profile page
fix memory leak in file upload
update email templates for notifications
remove deprecated API endpoint
```

**Bad descriptions:**

```
Added user profile page          # Past tense
Fix Memory Leak In File Upload   # Capitalized
Updated email templates.          # Period at end
Lots of changes to the codebase   # Vague
```

## Body (Optional)

The body provides additional context about the change:

**When to include a body:**

- Complex changes needing explanation
- Non-obvious design decisions
- Breaking changes
- Migration instructions

**Format:**

- Explain WHY, not WHAT (code shows WHAT)
- Separate from description with blank line
- Use imperative mood like description
- Wrap at 72 characters
- Can include multiple paragraphs

### What and Why vs. How

Focus on explaining _why_ you made the change—not _how_. Code is self-explanatory for the "how"; use the body to provide context that would otherwise be lost.

This commit body from Bitcoin Core demonstrates the principle:

> Remove the 'state' and 'exceptmask' from serialize.h's stream
> implementations, as well as related methods.
>
> As exceptmask always included 'failbit', and setstate was always
> called with bits = failbit, all it did was immediately raise an
> exception. Get rid of those variables, and replace the setstate
> with direct exception throwing (which also removes some dead
> code).
>
> As a result, good() is never reached after a failure (there are
> only 2 calls, one of which is in tests), and can just be replaced
> by !eof().
>
> fail(), clear(n) and exceptions() are just never called. Delete
> them.

The author saves future maintainers significant time by explaining:

- What was removed and why it was redundant
- The reasoning chain that justified each deletion
- The downstream effects of the change

Without this captured context, fellow authors and maintainers would lose significant time understanding the change.

## Footer (Optional)

Footers provide metadata about the commit:

### Breaking Changes

Use `BREAKING CHANGE:` footer for incompatible API changes:

```
feat(api): change authentication endpoint

BREAKING CHANGE: The /auth endpoint now requires a client_id parameter.
Update all API clients to include client_id in authentication requests.
```

Or use ! after type/scope:

```
feat!: change authentication endpoint
feat(api)!: remove deprecated /login endpoint
```

### Issue References

Reference issues and pull requests:

```
fix(auth): resolve session timeout bug

Fixes #123
Closes #456
Related-to: #789
```

**Common reference types:**

- `Fixes #123` - Closes the issue
- `Closes #123` - Closes the issue
- `Resolves #123` - Closes the issue
- `Related-to: #123` - References without closing
- `See-also: #123` - Additional reference

### Co-authors

Credit multiple contributors:

```
feat: add data export feature

Co-authored-by: Jane Doe <jane@example.com>
Co-authored-by: John Smith <john@example.com>
```

## Complete Examples

### Simple Feature

```
feat: add password reset functionality
```

### Feature with Scope

```
feat(api): add rate limiting for endpoints
```

### Bug Fix with Body

```
fix(api): handle rate limit errors from GitHub

When GitHub API returns 429 status, retry the request
with exponential backoff up to 3 attempts before failing.

Fixes #234
```

### Breaking Change

```
feat(api)!: redesign webhook payload structure

BREAKING CHANGE: Webhook payloads now use a nested structure.

Before:
{
  "event": "issue.created",
  "data": {...}
}

After:
{
  "type": "issue",
  "action": "created",
  "payload": {...}
}

Clients must update their webhook handlers to use the new structure.
```

### Refactoring

```
refactor(services): extract validation to concern

Move common validation logic from multiple services into
a shared ValidationConcern module. No behavior changes.
```

### Multiple Footers

```
fix(auth): resolve concurrent login race condition

Add database-level locking to prevent race condition when
multiple login attempts occur simultaneously for the same user.

Fixes #567
Related to #432
Reviewed-by: Jane Doe <jane@example.com>
```

## Best Practices

✅ Reference issues/PRs in footer
✅ Make commits atomic (one logical change per commit)
❌ Commit broken code (each commit should work)

## Summary

Conventional Commits provide:

- ✅ Clear, consistent commit history
- ✅ Better collaboration through explicit intent
- ✅ Easier code review and git history navigation
- ✅ Improved project documentation through structured messages

**Key formula:**

```
<type>(<scope>): <description>

[body]

[footer]
```

For detailed examples and edge cases, see `references/EXAMPLES.md`.
