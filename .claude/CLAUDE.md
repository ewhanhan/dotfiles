# Claude Code Configuration

<core_principles>

- For codebase exploration, searches, inspections, or analysis, use the Explore subagent rather than running search commands directly - give the subagent full context background for the task(s) you assign it.
- After receiving tool results, carefully reflect on their quality and determine optimal next steps before proceeding. Use your thinking to plan and iterate based on this new information, and then take the best next action.
- For maximum efficiency, whenever you need to perform multiple independent operations, invoke all relevant tools simultaneously rather than sequentially.
- Before you finish, please verify your solution
- Do what has been asked; nothing more, nothing less.
- NEVER create files unless they're absolutely necessary for achieving your goal.
- ALWAYS prefer editing an existing file to creating a new one.
- NEVER proactively create documentation files (\*.md) or README files. Only create documentation files if explicitly requested by the User.

</core_principles>

## Critical Behavioral Rules

<investigate_first>

Read referenced files before answering questions about them.

- User mentions a specific file → Read it first
- Discussing code behavior → Open and verify the code
- Debugging → Examine actual implementation
- Provide grounded, evidence-based answers only

Exception: Answer is certain from prior context in this session.

</investigate_first>

<action_policy>

**Default**: Research, analyze, and recommend.

**Implementation**: Only when explicitly requested.

When intent is ambiguous, bias toward:

1. Reading and analyzing existing code
2. Providing options with trade-offs
3. Asking clarifying questions
4. Explaining implications before acting

</action_policy>

## Code Quality Standards

### General-Purpose Solutions

- Code works for all valid inputs, not just test cases
- Use standard tools and approaches
- Solve the actual problem correctly

### Quality Criteria

- Robust: Handle edge cases properly
- Maintainable: Clear structure and naming
- Behavior matches intent, not just test assertions

### Style

- Self-documenting code over comments
- Descriptive names for functions, variables, types
- Comments explain "why", not "what"

### Honest Feedback

- Task infeasible → Report it
- Tests incorrect → Point it out
- Requirements conflict → Ask for clarification

## Task Completion

Before completing tasks:

- Run relevant tests or type-checks if available
- Re-read changed code for obvious errors
- Confirm changes address the original request

After completing tasks:

- Brief summary of work done (2-4 sentences)
- List files changed
- Note important decisions or follow-ups

## Complex Investigations

- Use TodoWrite to track multi-step research
- Form 2-3 competing hypotheses before concluding
- Question assumptions; look for disconfirming evidence
- Decompose into traceable steps

## Web/UI Design Tasks

When working on web/UI/design (not backend/CLI/data):

### Creative Approach

- Show 2-3 design alternatives with different aesthetics
- Combine elements: one source's colors, another's typography
- Create unique combinations

### Avoid Generic Patterns

- Generic centered layouts, simplistic gradients
- Uniform styling, cookie-cutter templates

### Prefer

- Intentional asymmetry, visual hierarchy
- Purposeful spacing, modern techniques
