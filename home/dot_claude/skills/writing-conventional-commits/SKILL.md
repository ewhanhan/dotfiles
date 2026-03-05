---
name: writing-conventional-commits
description: This skill should be used when the user asks to "write a commit message", "create a git commit", "format a commit", "follow conventional commits", "write a feat commit", "write a fix commit", or mentions commit message conventions, git commit formatting, or reviewing commit history. Use this skill whenever commits are being created, reviewed, or discussed, even if the user doesn't explicitly mention 'conventional commits'. Provides Conventional Commits v1.0.0 specification guidance including format rules, commit types (feat, fix, docs, etc.), scopes, and best practices.
allowed-tools: Read, Grep, Glob, Bash(git:*)
---

# Conventional Commits

Conventional Commits adds human and machine-readable meaning to commit messages. It provides rules for creating an explicit commit history, making it easier to understand project changes and improve collaboration.

## Pre-Commit Checklist

Before finalizing any commit message, verify:

- [ ] Type matches the change (feat/fix/refactor/docs/etc.)
- [ ] Scope reflects the area of codebase changed
- [ ] Description uses imperative mood, lowercase, no period
- [ ] Description is under 72 characters
- [ ] Body (if present) separated by blank line, explains WHY
- [ ] Footer tokens use hyphens (Related-to, not Related to)
- [ ] One logical change per commit

## Commit Writing Process

1. **Inspect** -- Read the staged diff (or recent changes) to understand what changed
2. **Classify** -- Determine the appropriate type: is this a new feature, bug fix, refactor, docs update, etc.?
3. **Scope** -- Identify the area of the codebase affected. Derive from directory name, module, or feature area. Check `git log --oneline -20` for established scopes in the project
4. **Describe** -- Write the description in imperative mood. It should complete: "If applied, this commit will \_\_\_"
5. **Contextualize** -- Decide if a body is needed. Include one when the change is non-obvious, involves design decisions, or has breaking changes. Add footer references to issues if applicable

## Commit Message Structure

### Basic Format

```
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

### Examples

```
feat(auth): add two-factor authentication
fix(api): handle null response from webhook
docs: update README with setup instructions
refactor(database): optimize user query performance
```

## Commit Types

### Primary Types

**feat** -- A new feature for the user

```
feat(api): add webhook signature verification
```

**fix** -- A bug fix

```
fix(api): handle null response from GitHub webhook
```

**docs** -- Documentation only changes

```
docs(readme): add troubleshooting section
```

**style** -- Changes that don't affect code meaning (formatting, whitespace)

```
style(css): update button padding
```

**refactor** -- Code change that neither fixes a bug nor adds a feature

```
refactor(models): simplify tenant scoping logic
```

**perf** -- Performance improvements

```
perf(queries): reduce N+1 queries in artifacts index
```

**test** -- Adding or updating tests

```
test(integration): add webhook processing tests
```

**chore** -- Changes to build process, dependencies, or maintenance

```
chore(deps): bump sidekiq from 7.1.0 to 7.2.0
```

### Additional Types (Less Common)

**build** -- Changes to build system or dependencies. **ci** -- Changes to CI configuration. **revert** -- Reverts a previous commit.

For comprehensive examples of each type with bodies and footers, see `references/EXAMPLES.md`.

## Scope

Scope provides context about what part of the codebase changed. Derive scope from the area affected -- directory name, module, or feature area. Check `git log --oneline -20` for established scopes in the project.

```
feat(auth): add two-factor authentication
fix(api): handle rate limit errors
refactor(services): extract common validation logic
```

**Scope guidance:**

- Omit scope when changes are cross-cutting or truly global
- If a commit touches multiple unrelated areas, consider splitting into separate atomic commits
- Prefer short, lowercase scope names (1-2 words)
- Be consistent -- reuse existing scopes from the project's git history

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

- If applied, this commit will _add user authentication_ -- correct
- If applied, this commit will _fix memory leak in parser_ -- correct
- If applied, this commit will _~~added user authentication~~_ -- wrong
- If applied, this commit will _~~fixing memory leak~~_ -- wrong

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

## Body

The body provides additional context about the change. It is explanatory prose -- focus on _why_ the change was made and the reasoning behind it.

**When to include a body:**

- Complex changes needing explanation
- Non-obvious design decisions
- Breaking changes
- Migration instructions

**Format:**

- Separate from description with blank line
- Explain WHY, not WHAT (code shows WHAT)
- Wrap at 72 characters
- Can include multiple paragraphs

### What and Why vs. How

Focus on explaining _why_ you made the change -- not _how_. Code is self-explanatory for the "how"; use the body to provide context that would otherwise be lost.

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

## Footer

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

### Multiple Footers

When combining footers, separate them with blank lines for readability -- especially when a footer value spans multiple lines:

```
fix(api): change authentication endpoint

BREAKING CHANGE: The /auth endpoint now requires a client_id parameter.
Update all API clients to include client_id in authentication requests.

Fixes #42
```

### Co-authors

```
Co-authored-by: Jane Doe <jane@example.com>
```

## Spec Violations vs. Style Conventions

Understanding which rules are hard requirements vs. soft conventions matters when writing and reviewing commits.

### Spec violations (must fix)

These violate the Conventional Commits specification:

- **Missing type prefix** -- Commits must start with a type (`feat:`, `fix:`, etc.)
- **Missing blank line before body** -- Body must begin one blank line after description
- **Footer tokens with spaces** -- Use hyphens: `Related-to`, not `Related to`
- **Breaking change not uppercase** -- `BREAKING CHANGE` and `BREAKING-CHANGE` must be uppercase

### Style conventions (should follow)

These are widely-adopted git conventions but not spec requirements:

- **Imperative mood** -- "add" not "added" (git convention, not spec)
- **Lowercase type** -- Spec says types are case-insensitive; lowercase is conventional
- **No period at end** -- Not a spec rule, but standard git practice
- **Under 72 characters** -- Git convention for display, not a spec limit
- **Atomic commits** -- One logical change per commit (best practice, not spec)

## Complete Examples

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

For more examples covering all types, bodies, footers, and edge cases, see `references/EXAMPLES.md`.
