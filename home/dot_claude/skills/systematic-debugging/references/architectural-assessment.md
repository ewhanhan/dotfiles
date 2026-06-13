# Architectural Assessment

## Table of Contents

- [Purpose](#purpose)
- [When to Use](#when-to-use)
- [The 3-Fix Rule](#the-3-fix-rule)
- [Patterns Indicating Architectural Problems](#patterns-indicating-architectural-problems)
- [Questions to Ask](#questions-to-ask)
- [Decision Framework](#decision-framework)
- [How to Refactor](#how-to-refactor)
- [Warning Signs During Refactor](#warning-signs-during-refactor)
- [Related](#related)

## Purpose

When 3+ fix attempts fail, stop fixing symptoms and question whether the architecture itself is the problem.

## When to Use

- You've attempted 3+ fixes and each reveals new problems
- Each fix requires touching many files or components
- Fixes work against the framework's intended design
- Fixing one area breaks another (symptom cascade)
- You suspect "sunk cost" is driving continued attempts

## The 3-Fix Rule

```
Fix #1 fails → Normal, refine hypothesis
Fix #2 fails → Concerning, re-investigate thoroughly
Fix #3 fails → STOP. Question the architecture.
```

**Do NOT attempt Fix #4 without architectural discussion.**

## Patterns Indicating Architectural Problems

### Pattern 1: Whack-a-Mole

Each fix reveals a new problem in a different place:

```
Fix auth bug → reveals session bug
Fix session bug → reveals cache bug
Fix cache bug → reveals sync bug
```

**Signal:** Problems are interconnected through shared state or coupling.

### Pattern 2: Massive Refactoring Required

Fixes require touching many files or components:

```
"To fix this, we need to..."
- Change the data model
- Update 15 handlers
- Modify the cache layer
- Update all clients
```

**Signal:** The fix reveals the design doesn't support this use case.

### Pattern 3: Fighting the Framework

Your fixes work against the tool/framework's design:

```
"We need to override the default behavior..."
"We have to intercept before the framework..."
"We're disabling this feature to make it work..."
```

**Signal:** Wrong tool for the job, or wrong approach to using it.

### Pattern 4: Symptom Cascade

Each fix creates new symptoms elsewhere:

```
Fix A → breaks B
Fix B → breaks C
Fix C → breaks A again
```

**Signal:** Circular dependencies or fundamental design flaw.

## Questions to Ask

When 3+ fixes fail, ask:

### About the Pattern

1. **Is this pattern fundamentally sound?**
   - Does it work elsewhere in this codebase?
   - Does it work in reference implementations?
   - Are we using it correctly?

2. **Are we fighting inertia?**
   - Are we "sticking with it" because we already started?
   - Would we choose this approach if starting fresh?
   - What's the sunk cost we're protecting?

3. **What assumptions are we making?**
   - What must be true for this to work?
   - Are those assumptions actually true?
   - Have conditions changed since the design?

### About Alternatives

1. **What's the simplest approach that could work?**
   - Ignore existing code - what would you build?
   - Is there a more direct solution?

2. **What do others do?**
   - How do similar projects solve this?
   - Is there a standard pattern we're ignoring?

3. **What's the cost of refactoring vs. continuing?**
   - Time to fix current approach (honestly)
   - Time to refactor to better approach
   - Future maintenance cost of each

## Decision Framework

```
IF (fixes_attempted >= 3) AND (each_reveals_new_problem):

  CALCULATE:
    - Cost to continue current approach (be honest)
    - Cost to refactor to simpler approach
    - Ongoing maintenance cost of each

  IF refactor_cost < (continue_cost + future_maintenance):
    → REFACTOR

  ELSE IF deadline_pressure:
    → Document technical debt, continue with awareness

  ELSE:
    → Discuss with team before proceeding
```

## How to Refactor

If you decide to refactor:

1. **Define the new approach clearly**
   - What pattern will you use?
   - Why will it work better?

2. **Create a migration path**
   - Can you refactor incrementally?
   - What's the minimum viable refactor?

3. **Write tests for new approach first**
   - Prove the new approach works
   - Before removing old code

4. **Don't mix refactoring and fixing**
   - Refactor first (preserving behavior)
   - Then fix the bug
   - Two separate commits

## Warning Signs During Refactor

If during refactoring you see:

- "Just one more change to make it work..."
- "This is more complex than expected..."
- Same problems emerging in new approach

**STOP.** The problem might be requirements, not implementation.

## Related

**Main process**: See [the main skill](../SKILL.md) for systematic debugging methodology (Phase 4: If 3+ Fixes Failed)
**Root cause tracing**: See [root-cause tracing](root-cause-tracing.md) to ensure you've traced root cause first
