---
description: Optimize prompts for maximum effectiveness with Claude Sonnet 4.5
argument-hint: [prompt or @file]
allowed-tools: Read, Write, Edit
---

# Optimize Prompt

Analyze and optimize the provided prompt for maximum effectiveness with Claude Sonnet 4.5, focusing on clarity, structure, and performance.

## Task

I'll analyze $ARGUMENTS and apply prompt engineering best practices to create an optimized version that:

1. Maximizes accuracy and consistency
2. Minimizes token usage
3. Improves response quality
4. Follows Sonnet 4.5 best practices

## Process

1. **Analyze Current Prompt**
   - Identify strengths and weaknesses
   - Check structure and clarity
   - Evaluate token efficiency

2. **Apply Optimization Techniques**
   - Restructure using proven patterns
   - Add clear task context
   - Include relevant examples
   - Use XML tags for data
   - Implement step-by-step reasoning
   - Define output formatting

3. **Validate & Deliver**
   - Compare before/after
   - Provide optimization rationale
   - Suggest A/B test approach

## Optimization Framework

### Prompt Elements (Optimal Order)

1. **Task Context** - Role and goals (early in prompt)
2. **Tone Context** - Desired communication style (optional)
3. **Task Description** - Detailed rules and requirements
4. **Examples** - Demonstrate desired output (highly effective!)
5. **Input Data** - Enclosed in XML tags
6. **Immediate Task** - Specific request (toward end of prompt)
7. **Precognition** - "Think step-by-step" for complex tasks
8. **Output Format** - Clear structure expectations
9. **Prefill** - Steer initial response direction

### Key Techniques

**XML Tags for Structure**

```xml
<context>Background information</context>
<task>Specific request</task>
<examples>
  <example>Demonstration</example>
</examples>
```

**Examples (Most Effective)**

- Provide 2-3 diverse examples
- Show edge cases
- Include scratchpad examples if using chain-of-thought
- More examples = better consistency

**Chain-of-Thought**

- Add "Think step-by-step before responding"
- Show reasoning in examples
- Use for complex multi-step tasks
- Include intermediate verification points

**Token Optimization**

- Remove redundant phrasing
- Use clear, concise language
- Leverage examples over lengthy explanations
- Compress context without losing clarity
- Eliminate unnecessary elaboration

## Output Format

I'll provide:

```markdown
## Original Prompt Analysis

- Strengths: [list]
- Weaknesses: [list]
- Token count: [estimate]
- Clarity score: [assessment]

## Optimized Prompt

[The improved prompt with clear structure]

## Key Improvements

1. [Improvement with rationale]
2. [Improvement with rationale]
3. [Improvement with rationale]

## Performance Expectations

- Accuracy: [expected improvement]
- Token reduction: [percentage or count]
- Consistency: [assessment]
- Latency impact: [estimate]

## A/B Testing Recommendation

[How to test both versions] [Metrics to track] [Success criteria]
```

## Best Practices Applied

- **Be Clear & Direct** - Sonnet 4.5 responds best to explicit instructions
- **Use Examples** - Most effective technique for consistent outputs
- **XML Structure** - Helps Claude parse complex inputs reliably
- **Context First** - Role/goals early, specific tasks later
- **Think Step-by-Step** - For multi-step reasoning tasks
- **Output Formatting** - Explicit structure requirements
- **Prefilling** - Guide initial response direction
- **Avoid Preamble** - Get straight to the point

## Examples

```bash
# Optimize a prompt string
/optimize-prompt "Write a function to validate email addresses"

# Optimize from file
/optimize-prompt @.claude/prompts/user-onboarding.md

# Optimize a complex multi-step prompt
/optimize-prompt "Analyze customer sentiment from reviews and generate insights"

# Optimize an agent definition
/optimize-prompt @.claude/agents/code-reviewer.md
```

## Evaluation Metrics

For each optimization, I'll consider:

- **Accuracy** - Does it achieve > 90% correct responses?
- **Token Efficiency** - Minimized without sacrificing quality
- **Latency** - Response time < 2s for typical queries
- **Consistency** - Reliable outputs across similar inputs
- **Safety** - Appropriate filters and guardrails
- **Maintainability** - Clear, version-controlled structure

---

I'll adapt to your specific use case and provide production-ready optimizations following Anthropic's prompt engineering guidelines and Claude Code best practices.
