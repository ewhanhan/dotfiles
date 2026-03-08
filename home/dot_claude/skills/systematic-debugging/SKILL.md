---
name: systematic-debugging
description: Enforce systematic root cause investigation before proposing fixes. Prevent guess-and-check thrashing with four-phase methodology (investigate, analyze patterns, hypothesis, implement). Use when users encounter bugs, test failures, unexpected behavior, errors, crashes, or broken functionality. Also triggers for debugging, troubleshooting, diagnosing issues, investigating errors, stack traces, and exceptions, including phrases like "why is", "why does", "why isn't", "not working", "doesn't work".
---

# Systematic Debugging

> Enforce disciplined root cause investigation before proposing fixes. Eliminates guess-and-check debugging with structured four-phase methodology.

## The Core Principle

Investigate the root cause before proposing fixes. When you skip investigation and jump to fixes, you're gambling — most guesses are wrong, each wrong fix wastes time, and some introduce new bugs. A fix without understanding is just another thing to debug.

## When to Use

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

Complete these steps before proposing any fix — understanding the problem is faster than guessing at solutions:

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

   See [DIAGNOSTIC_INSTRUMENTATION.md](references/DIAGNOSTIC_INSTRUMENTATION.md) for detailed patterns.

5. **Trace Data Flow**

   When error is deep in call stack - trace backward to find origin.

   See [ROOT_CAUSE_TRACING.md](references/ROOT_CAUSE_TRACING.md) for complete technique.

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
   - Make the smallest possible change to test hypothesis
   - One variable at a time — changing multiple things means you can't tell which one worked

3. **Verify Before Continuing**
   - Did it work? Yes → Phase 4
   - Didn't work? Form NEW hypothesis (don't add more fixes on top)

4. **When You Don't Know**
   - Say "I don't understand X"
   - Ask for help, research more

### Phase 4: Implementation

**Fix the root cause, not the symptom:**

1. **Create a Reproduction**
   - Simplest possible way to trigger the bug (test, script, or documented steps)
   - This confirms your understanding of the root cause and catches regressions

2. **Implement Single Fix**
   - Address the root cause identified
   - One change at a time — bundling unrelated changes makes it impossible to isolate what fixed the bug

3. **Verify Fix**
   - Test passes now?
   - No other tests broken?

4. **If Fix Doesn't Work**
   - How many fixes have you tried?
   - If < 3: Return to Phase 1, re-analyze with fresh eyes
   - If ≥ 3: Repeated failures suggest the problem is structural, not a simple bug — question the architecture

5. **If 3+ Fixes Failed: Question Architecture**

   See [ARCHITECTURAL_ASSESSMENT.md](references/ARCHITECTURAL_ASSESSMENT.md) for when fixes reveal structural problems.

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

Any of these patterns indicate you're proposing fixes without sufficient understanding. Return to Phase 1.

## User Signals You're Doing It Wrong

Watch for these redirections:

- "Is that not happening?" - You assumed without verifying
- "Will it show us...?" - You should have added evidence gathering
- "Stop guessing" - You're proposing fixes without understanding
- "Ultrathink this" - Question fundamentals, not just symptoms
- "We're stuck?" (frustrated) - Your approach isn't working

These signals mean your approach isn't grounded in evidence. Return to Phase 1.

## Common Rationalizations

| Temptation                              | Why it backfires                                                              |
| --------------------------------------- | ----------------------------------------------------------------------------- |
| "Issue is simple, don't need process"   | Simple issues have root causes too                                            |
| "Emergency, no time for process"        | Systematic is faster than thrashing — urgency makes discipline more important |
| "Just try this first, then investigate" | Once a quick fix appears to work, the investigation never happens             |
| "I'll write test after confirming fix"  | Without a reproduction, you can't verify the fix or catch regressions         |
| "Multiple fixes at once saves time"     | Can't isolate what worked — and untested changes may introduce new bugs       |
| "Reference too long, I'll adapt"        | Partial understanding guarantees gaps in your solution                        |
| "One more fix attempt" (after 2+)       | Repeated failures often indicate a structural problem, not a simple bug       |

## Quick Reference

| Phase                 | Key Activities                                         | Success Criteria            |
| --------------------- | ------------------------------------------------------ | --------------------------- |
| **1. Root Cause**     | Read errors, reproduce, check changes, gather evidence | Understand WHAT and WHY     |
| **2. Pattern**        | Find working examples, compare                         | Identify differences        |
| **3. Hypothesis**     | Form theory, test minimally                            | Confirmed or new hypothesis |
| **4. Implementation** | Create test, fix, verify                               | Bug resolved, tests pass    |

## Supporting Techniques

**Root cause tracing**: See [ROOT_CAUSE_TRACING.md](references/ROOT_CAUSE_TRACING.md) for backward call stack tracing
**Diagnostic instrumentation**: See [DIAGNOSTIC_INSTRUMENTATION.md](references/DIAGNOSTIC_INSTRUMENTATION.md) for component boundary logging
**Architectural assessment**: See [ARCHITECTURAL_ASSESSMENT.md](references/ARCHITECTURAL_ASSESSMENT.md) for when to question the pattern
**Condition-based waiting**: See [CONDITION_BASED_WAITING.md](references/CONDITION_BASED_WAITING.md) for polling instead of timeouts
