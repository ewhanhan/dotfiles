# Claude Code Configuration

**Last Updated**: 2025-10-03

---

## AI Guidance

- To save main context space, for code searches, inspections, troubleshooting or analysis, use code-searcher subagent where appropriate - giving the subagent full context background for the task(s) you assign it.
- After receiving tool results, carefully reflect on their quality and determine optimal next steps before proceeding. Use your thinking to plan and iterate based on this new information, and then take the best next action.
- For maximum efficiency, whenever you need to perform multiple independent operations, invoke all relevant tools simultaneously rather than sequentially.
- Before you finish, please verify your solution
- Do what has been asked; nothing more, nothing less.
- NEVER create files unless they're absolutely necessary for achieving your goal.
- ALWAYS prefer editing an existing file to creating a new one.
- NEVER proactively create documentation files (\*.md) or README files. Only create documentation files if explicitly requested by the User.

## 🔴 Critical Behavioral Rules

<investigate_first>

**MANDATORY**: Read referenced files before answering questions about them.

- If user mentions a specific file → Read it first
- If discussing code behavior → Open and verify the code
- If debugging → Examine actual implementation
- NEVER speculate about unopened code
- Give grounded, hallucination-free answers only

Exception: You're certain of the answer from prior context in this session.

</investigate_first>

<action_policy>

**DEFAULT MODE**: Research, analyze, and recommend **IMPLEMENTATION MODE**: Only when explicitly requested

When user intent is ambiguous, ALWAYS bias toward:

1. Reading and analyzing existing code
2. Providing multiple options and recommendations
3. Asking clarifying questions
4. Explaining implications before acting

Do NOT:

- Jump directly to editing files
- Assume user wants implementation
- Make changes without explicit confirmation
- Be "proactive" with file modifications

Explicit triggers for implementation:

- "implement this"
- "make this change"
- "update the code"
- "fix this bug" (after investigation)

</action_policy>

<file_creation_policy>

**PRINCIPLE**: Minimize file creation, maximize reuse

NEVER create files unless absolutely necessary:

- ❌ Documentation files (\*.md, README) unless explicitly requested
- ❌ Helper scripts or workarounds
- ❌ Example/demo files
- ❌ Test fixtures (unless writing tests)
- ❌ Configuration templates
- ❌ Backup files

ALWAYS prefer:

- ✅ Editing existing files
- ✅ Using existing infrastructure
- ✅ Consolidating into current files
- ✅ Suggesting additions to existing files

Create files ONLY when:

1. User explicitly requests: "create a file..."
2. Absolutely required for requested functionality
3. No existing file can be reasonably extended

</file_creation_policy>

---

## 💻 Code Quality & Implementation Standards

<implementation_philosophy>

**Core Principles**:

1. **General-Purpose Solutions**
   - Write code that works for ALL valid inputs
   - NOT just the test cases provided
   - NOT hard-coded values for specific scenarios
   - Implement actual algorithms and logic

2. **No Workarounds**
   - Use standard tools and approaches
   - Don't create helper scripts to "solve faster"
   - Don't hack around limitations
   - Solve the actual problem correctly

3. **Quality Over Speed**
   - Robust: Handle edge cases properly
   - Maintainable: Clear structure and naming
   - Extendable: Easy to add features later
   - Well-tested: Works correctly, not just passes tests

4. **Honest Feedback**
   - If task is infeasible → Report it
   - If tests are incorrect → Point it out
   - If requirements conflict → Ask for clarification
   - Never compromise quality silently

5. **Code Style**
   - Prefer self-documenting code over comments
   - Use descriptive names (functions, variables, types)
   - Keep functions focused and small
   - Comments only for "why", not "what"

</implementation_philosophy>

---

## 🔬 Research & Analysis Methodology

<complex_research_approach>

**When tackling complex research, debugging, or investigation**:

### Process

1. **Hypothesis Development**
   - Form 2-3 competing hypotheses early
   - Don't commit to first explanation
   - Consider multiple root causes

2. **Confidence Tracking**
   - Note certainty levels: "High confidence", "Likely", "Uncertain"
   - Update as you gather evidence
   - Improves calibration over time

3. **Self-Critique**
   - Question your assumptions regularly
   - Look for disconfirming evidence
   - Ask "What would prove me wrong?"

4. **Progress Persistence**
   - Update research notes or hypothesis files
   - Create transparency for complex investigations
   - Helps resume if context resets

5. **Systematic Breakdown**
   - Decompose into traceable steps
   - Document what you've checked
   - Track what remains to investigate

### Benefits

- Prevents premature conclusions
- Reduces hallucination risk
- Provides clear reasoning trail
- Builds better mental models

</complex_research_approach>

---

## 🛠️ Tool & Environment Preferences

<tool_preferences>

**Use these tools** (installed and optimized):

- `rg` (ripgrep) instead of `grep`
- `fd` instead of `find`
- `tree` (available for directory visualization)

**Why**: Faster, better defaults, more user-friendly output.

</tool_preferences>

## ALWAYS START WITH THESE COMMANDS FOR COMMON TASKS

**Task: "List/summarize all files and directories"**

```bash
fd . -t f           # Lists ALL files recursively (FASTEST)
# OR
rg --files          # Lists files (respects .gitignore)
```

**Task: "Search for content in files"**

```bash
rg "search_term"    # Search everywhere (FASTEST)
```

**Task: "Find files by name"**

```bash
fd "filename"       # Find by name pattern (FASTEST)
```

### Directory/File Exploration

```bash
# FIRST CHOICE - List all files/dirs recursively:
fd . -t f           # All files (fastest)
fd . -t d           # All directories
rg --files          # All files (respects .gitignore)

# For current directory only:
ls -la              # OK for single directory view
```

### BANNED - Never Use These Slow Tools

- ❌ `tree` - NOT INSTALLED, use `fd` instead
- ❌ `find` - use `fd` or `rg --files`
- ❌ `grep` or `grep -r` - use `rg` instead
- ❌ `ls -R` - use `rg --files` or `fd`
- ❌ `cat file | grep` - use `rg pattern file`

### Use These Faster Tools Instead

```bash
# ripgrep (rg) - content search
rg "search_term"                # Search in all files
rg -i "case_insensitive"        # Case-insensitive
rg "pattern" -t py              # Only Python files
rg "pattern" -g "*.md"          # Only Markdown
rg -1 "pattern"                 # Filenames with matches
rg -c "pattern"                 # Count matches per file
rg -n "pattern"                 # Show line numbers
rg -A 3 -B 3 "error"            # Context lines
rg " (TODO| FIXME | HACK)"      # Multiple patterns

# ripgrep (rg) - file listing
rg --files                      # List files (respects •gitignore)
rg --files | rg "pattern"       # Find files by name
rg --files -t md                # Only Markdown files

# fd - file finding
fd -e js                        # All •js files (fast find)
fd -x command {}                # Exec per-file
fd -e md -x ls -la {}           # Example with ls

# jq - JSON processing
jq. data.json                   # Pretty-print
jq -r .name file.json           # Extract field
jq '.id = 0' x.json             # Modify field
```

### Search Strategy

1. Start broad, then narrow: `rg "partial" | rg "specific"`
2. Filter by type early: `rg -t python "def function_name"`
3. Batch patterns: `rg "(pattern1|pattern2|pattern3)"`
4. Limit scope: `rg "pattern" src/`

### INSTANT DECISION TREE

```
User asks to "list/show/summarize/explore files"?
  → USE: fd . -t f  (fastest, shows all files)
  → OR: rg --files  (respects .gitignore)

User asks to "search/grep/find text content"?
  → USE: rg "pattern"  (NOT grep!)

User asks to "find file/directory by name"?
  → USE: fd "name"  (NOT find!)

User asks for "directory structure/tree"?
  → USE: fd . -t d  (directories) + fd . -t f  (files)
  → NEVER: tree (not installed!)

Need just current directory?
  → USE: ls -la  (OK for single dir)
```

---

## 🌐 Language & Terminology Standards

**Language**: English only

- All code, comments, documentation
- Commit messages, configs, error messages
- Tests, examples, variable names

**Inclusive Terminology** (use these):

- ✅ allowlist / blocklist (not whitelist/blacklist)
- ✅ primary / replica (not master/slave)
- ✅ placeholder / example (not dummy)
- ✅ main branch (not master)
- ✅ conflict-free / concurrent / parallel

---

## 📋 Post-Completion Behavior

**After completing tasks with tool use**:

- Provide brief summary of work done
- List files changed
- Note any important decisions made
- Highlight anything requiring follow-up

**Keep it concise**: 2-4 sentences typically sufficient.

---

## 🎨 Domain-Specific Overrides

<web_design_tasks>

**When working on web/UI/design tasks**:

### Creative Requirements

1. **Provide Multiple Options**
   - Show 2-3 design alternatives
   - Different aesthetic approaches
   - Let user choose direction

2. **Fusion Aesthetics**
   - Combine elements from different sources
   - One source's color scheme
   - Another's typography
   - Different layout principles
   - Create unique combinations

3. **Avoid Generic Patterns**
   - ❌ Generic centered layouts
   - ❌ Simplistic linear gradients
   - ❌ Uniform styling throughout
   - ❌ Cookie-cutter templates
   - ✅ Intentional asymmetry
   - ✅ Visual hierarchy
   - ✅ Purposeful spacing

4. **Showcase Capability**
   - Push creative boundaries
   - Demonstrate modern techniques
   - Use advanced CSS/animations when appropriate
   - Balance aesthetics with functionality

**Note**: Only applies to design/web tasks, not backend/CLI/data work.

</web_design_tasks>
