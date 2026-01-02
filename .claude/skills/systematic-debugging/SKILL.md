---
name: systematic-debugging
description: Enforces systematic root cause investigation before proposing fixes. Prevents guess-and-check thrashing with four-phase methodology (investigate, analyze patterns, hypothesis, implement). Use when encountering bugs, test failures, unexpected behavior, errors, crashes, or broken functionality. Activates for debugging, troubleshooting, diagnosing issues, investigating errors, stack traces, exceptions. Triggers on "why is", "why does", "why isn't", "not working", "doesn't work".
allowed-tools: Read, Grep, Bash(git:*)
---

# Systematic Debugging

> Enforce disciplined root cause investigation before proposing fixes. Eliminates guess-and-check debugging with structured four-phase methodology.

## The Iron Law

```
NO FIXES WITHOUT ROOT CAUSE INVESTIGATION FIRST
```

Random fixes waste time and create new bugs. If you haven't completed Phase 1, you cannot propose fixes.

**Violating the letter of this process is violating the spirit of debugging.**

## When to Use

Use for ANY technical issue:

- Test failures
- Bugs in production
- Unexpected behavior
- Performance problems
- Build failures
- Integration issues

**Use ESPECIALLY when:**

- Under time pressure (emergencies make guessing tempting)
- "Just one quick fix" seems obvious
- You've already tried multiple fixes
- Previous fix didn't work
- You don't fully understand the issue

**Don't skip when:**

- Issue seems simple (simple bugs have root causes too)
- You're in a hurry (systematic is faster than thrashing)

## The Four Phases

Complete each phase before proceeding to the next.

### Phase 1: Root Cause Investigation

**BEFORE attempting ANY fix:**

1. **Read Error Messages Carefully**
   - Don't skip past errors or warnings - they often contain the exact solution
   - Read stack traces completely
   - Note line numbers, file paths, error codes

2. **Reproduce Consistently**
   - Can you trigger it reliably? What are the exact steps?
   - If not reproducible → gather more data, don't guess

3. **Check Recent Changes**
   - What changed that could cause this?
   - Git diff, recent commits, new dependencies, config changes

4. **Gather Evidence in Multi-Component Systems**

   When system has multiple components (CI → build → signing, API → service → database):

   ```
   For EACH component boundary:
     - Log what data enters component
     - Log what data exits component
     - Verify environment/config propagation

   Run once to gather evidence showing WHERE it breaks
   THEN analyze to identify failing component
   ```

   See [DIAGNOSTIC_INSTRUMENTATION.md](DIAGNOSTIC_INSTRUMENTATION.md) for detailed patterns.

5. **Trace Data Flow**

   When error is deep in call stack - trace backward to find origin.

   See [ROOT_CAUSE_TRACING.md](ROOT_CAUSE_TRACING.md) for complete technique.

### Phase 2: Pattern Analysis

**Find the pattern before fixing:**

1. **Find Working Examples** - Locate similar working code in same codebase
2. **Compare Against References** - Read reference implementation COMPLETELY, don't skim
3. **Identify Differences** - List every difference, however small
4. **Understand Dependencies** - What settings, config, environment does this need?

### Phase 3: Hypothesis and Testing

**Scientific method:**

1. **Form Single Hypothesis**
   - State clearly: "I think X is the root cause because Y"
   - Write it down, be specific

2. **Test Minimally**
   - Make the SMALLEST possible change to test hypothesis
   - One variable at a time
   - Don't fix multiple things at once

3. **Verify Before Continuing**
   - Did it work? Yes → Phase 4
   - Didn't work? Form NEW hypothesis (don't add more fixes on top)

4. **When You Don't Know**
   - Say "I don't understand X"
   - Ask for help, research more

### Phase 4: Implementation

**Fix the root cause, not the symptom:**

1. **Create Failing Test Case**
   - Simplest possible reproduction
   - MUST have before fixing

2. **Implement Single Fix**
   - Address the root cause identified
   - ONE change at a time
   - No "while I'm here" improvements

3. **Verify Fix**
   - Test passes now?
   - No other tests broken?

4. **If Fix Doesn't Work**
   - STOP. Count: How many fixes have you tried?
   - If < 3: Return to Phase 1, re-analyze
   - **If ≥ 3: STOP and question the architecture**

5. **If 3+ Fixes Failed: Question Architecture**

   See [ARCHITECTURAL_ASSESSMENT.md](ARCHITECTURAL_ASSESSMENT.md) for when fixes reveal structural problems.

## Red Flags - STOP and Return to Phase 1

If you catch yourself thinking:

- "Quick fix for now, investigate later"
- "Just try changing X and see if it works"
- "Add multiple changes, run tests"
- "Skip the test, I'll manually verify"
- "It's probably X, let me fix that"
- "I don't fully understand but this might work"
- "Here are the main problems: [lists fixes without investigation]"
- Proposing solutions before tracing data flow
- "One more fix attempt" (when already tried 2+)

**ALL of these mean: STOP. Return to Phase 1.**

## User Signals You're Doing It Wrong

Watch for these redirections:

- "Is that not happening?" - You assumed without verifying
- "Will it show us...?" - You should have added evidence gathering
- "Stop guessing" - You're proposing fixes without understanding
- "Ultrathink this" - Question fundamentals, not just symptoms
- "We're stuck?" (frustrated) - Your approach isn't working

**When you see these:** STOP. Return to Phase 1.

## Common Rationalizations (All Wrong)

| Excuse                                  | Reality                                  |
| --------------------------------------- | ---------------------------------------- |
| "Issue is simple, don't need process"   | Simple issues have root causes too       |
| "Emergency, no time for process"        | Systematic is FASTER than thrashing      |
| "Just try this first, then investigate" | First fix sets the pattern. Do it right. |
| "I'll write test after confirming fix"  | Untested fixes don't stick               |
| "Multiple fixes at once saves time"     | Can't isolate what worked                |
| "Reference too long, I'll adapt"        | Partial understanding guarantees bugs    |
| "One more fix attempt" (after 2+)       | 3+ failures = architectural problem      |

## Quick Reference

| Phase                 | Key Activities                                         | Success Criteria            |
| --------------------- | ------------------------------------------------------ | --------------------------- |
| **1. Root Cause**     | Read errors, reproduce, check changes, gather evidence | Understand WHAT and WHY     |
| **2. Pattern**        | Find working examples, compare                         | Identify differences        |
| **3. Hypothesis**     | Form theory, test minimally                            | Confirmed or new hypothesis |
| **4. Implementation** | Create test, fix, verify                               | Bug resolved, tests pass    |

## Supporting Techniques

**Root cause tracing**: See [ROOT_CAUSE_TRACING.md](ROOT_CAUSE_TRACING.md) for backward call stack tracing
**Diagnostic instrumentation**: See [DIAGNOSTIC_INSTRUMENTATION.md](DIAGNOSTIC_INSTRUMENTATION.md) for component boundary logging
**Architectural assessment**: See [ARCHITECTURAL_ASSESSMENT.md](ARCHITECTURAL_ASSESSMENT.md) for when to question the pattern
**Condition-based waiting**: See [CONDITION_BASED_WAITING.md](CONDITION_BASED_WAITING.md) for polling instead of timeouts

## Real-World Impact

Typical improvements observed:

- Systematic approach: ~15-30 minutes to fix
- Random fixes approach: ~2-3 hours of thrashing
- First-time fix rate: Higher success rate
- New bugs introduced: Significantly reduced
