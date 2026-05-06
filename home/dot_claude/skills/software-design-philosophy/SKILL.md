---
name: software-design-philosophy
description: Applies design principles from Ousterhout's "A Philosophy of Software Design" during coding tasks. Use this skill whenever designing an API or class interface, refactoring code to reduce complexity, deciding whether to split or merge functions, writing or reviewing comments and documentation, or reviewing code for shallow modules, information leakage, or unnecessary special cases. Also trigger when the user mentions "complexity", "cognitive load", "change amplification", "unknown unknowns", "deep modules", "shallow modules", "information hiding", "general-purpose API", "special cases", "what matters", or asks for help simplifying a complex interface. Use proactively during any code review, architecture discussion, or refactoring session — even if the user doesn't name these principles. If the user asks you to "write a class", "design a module", "refactor this", or "review this code", use this skill. These principles apply broadly across languages and domains and should inform how you write and evaluate code by default.
---

# Software Design Philosophy

These principles come from Ousterhout's _A Philosophy of Software Design_. Apply them throughout the software development lifecycle: during initial API design, when refactoring, when splitting or merging functions, and when writing documentation.

Your job is not to passively recall these principles. Actively diagnose problems in code you read or write, and fix them.

---

## The Nature of Complexity

Complexity is any structural property that makes a system hard to understand or modify. It accumulates from small concessions — the "just this one" instinct is the mechanism. Three consequences: it's more visible to readers than to writers (simulate a fresh reader of your own code); its cost is weighted by how often the code is touched (hot paths deserve discipline; cold code can stay ugly); and it's paid asymmetrically across an interface — once by the implementer inside, but every time by every caller outside (when in doubt, hide it inside).

Diagnose by three **symptoms**: _change amplification_ (one logical change requires edits in many places), _high cognitive load_ (a reader must hold many concepts to make a change safely), and _unknown unknowns_ (it is not obvious which code must change — the worst, since you can't fix what you don't know to look for).

These trace to two **root causes**: _dependencies_ (code that can't be understood or modified in isolation) and _obscurity_ (important information not visible where it's needed). Each principle below is a tool against one or both.

---

## Principle 1: Design Somewhat General-Purpose APIs

A **module** is any unit with an interface and an implementation — a class, method, function, service, or sub-system. A **deep** module has a simple interface that hides significant complexity. A **shallow** module is the opposite: it has a large number of methods relative to the complexity it hides, and many of those methods are only invoked from a single place. Shallow modules are often a sign of treating too many things as important (see Principle 5). Over-specialized APIs produce shallow modules. General-purpose APIs produce deeper modules, promote better information hiding, and often result in less total code.

The interface should be general enough to support multiple uses, even if the current implementation only serves one.

### How to diagnose the problem

_Addresses: cognitive load, dependencies._

When reading or designing a module, ask these questions:

1. **Check for methods designed for one particular use.** A method designed to serve a single specific situation — like a `backspace` method tied to a UI key event — is a red flag that it is too special-purpose. You detect this from two signals together: the method is only invoked from one place, AND its name or signature reflects that one caller's context rather than a general capability.
2. **Check for information leakage via false abstractions.** If details from one layer (e.g., UI concepts, wire formats, storage schemas) percolate down into the interface of a lower-level class, information is leaking across the boundary. The telltale sign: a developer must read the documentation or implementation code of a method to confirm its precise behavior, because the abstraction is "false" — it doesn't actually hide the underlying details. When you see this, the leakage and the broken abstraction are the same problem.
3. **Try the "second caller" test.** For each public method, imagine a second, unrelated caller. If the method signature would need to change to serve that caller, the API is over-specialized.

### What to do

- **Define APIs in terms of primitive, composable operations.** Replace `backspace()` with `delete(position, count)`. Replace `handlePaste(clipboardData)` with `insert(position, text)`. The primitive operations are fewer, deeper, and reusable.
- **Push specialization upward or downward.** Keep the core module clean. Move caller-specific logic up into the caller (e.g., the UI layer translates a backspace keypress into a `delete` call). Move platform-specific logic down into specialized sub-modules (e.g., device drivers, format parsers).
- **Find the simplest interface that covers all current needs.** Don't add generality you don't need in the implementation — but make the interface general enough that you won't have to break it when the next use case arrives.

### Example diagnosis

```
# BAD: Specialized to one UI flow
class TextEditor:
    def backspace(self): ...
    def delete_selection(self): ...
    def paste_clipboard(self): ...
    def type_character(self, char): ...

# GOOD: General-purpose primitives
class TextBuffer:
    def insert(self, position: int, text: str): ...
    def delete(self, position: int, count: int): ...
    def get_text(self, start: int, end: int) -> str: ...
```

The bad version has four shallow methods, each tied to a UI event. The good version has three deep methods that serve any caller.

---

## Principle 2: Eliminate Special Cases

Structure core logic so that edge conditions are handled by the normal code path, not by extra `if` statements.

### How to diagnose the problem

_Addresses: change amplification, dependencies, obscurity._

1. **Scan for guard clauses that handle "almost the same thing."** If you see `if index == 0`, `if items is empty`, `if last element`, and the body of each branch is nearly identical to the main path with a small tweak, the design is forcing special cases that the normal path should absorb.
2. **Count the `if/else` branches that exist solely because the abstraction doesn't cover a boundary.** These are symptoms, not root causes. The real problem is that the data structure or algorithm wasn't designed to make the boundary case natural.

3. **Look for "defensive" empty-collection checks at the start of functions.** Often, the loop body already handles the empty case correctly (it just doesn't execute). The check is dead weight.

### What to do

- **Redesign the data structure or algorithm so the edge is no longer an edge.** Use sentinel nodes in linked lists so head/tail are never null. Use half-open ranges `[start, end)` so empty ranges are naturally `start == end` with no special branch. Pad arrays so boundary indices are always valid.
- **When writing a new function, write the "normal case" first, then check whether it already handles the edges.** Don't add a guard clause preemptively — add one only if the normal path genuinely fails on the edge.
- **If you find yourself adding a special case, pause and ask:** "Can I change the representation so this case doesn't exist?" That is almost always the better fix.

### Example diagnosis

```python
# BAD: Special-casing the boundary
def sum_range(items, start, end):
    if start == end:
        return 0
    if end > len(items):
        end = len(items)
    total = 0
    for i in range(start, end):
        total += items[i]
    return total

# GOOD: Half-open range + slicing handles all edges naturally
def sum_range(items, start, end):
    return sum(items[start:end])
```

Python's slice semantics already handle empty ranges, out-of-bounds ends, and negative indices. The "normal case" code is the only code needed.

---

## Principle 3: Split Functions Based on Complexity, Not Length

Functions are modules in the sense of Principle 1: they have an interface and an implementation, and the same deep/shallow analysis applies. A common rule of thumb (from "Clean Code" and similar sources) says functions should be short — 10-20 lines. This is wrong as a primary goal. Splitting based on length alone creates many shallow, conjoined functions that increase total system complexity. A long function that does one coherent thing is better than many tiny functions that must be understood together. Depth is the goal; shortness is a secondary benefit that sometimes follows.

### How to diagnose the problem

_Addresses: dependencies._

1. **Check for conjoined functions.** When functions are made too small, they become conjoined — they cannot be read or understood independently. You must jump between multiple small functions to follow a single logical flow. This happens both when you've just split something (check your work) and in existing code where prior refactoring over-fragmented the logic. If understanding any one function requires reading its siblings, the functions are conjoined and should be merged back.
2. **Look for functions that are wrappers around a single call.** A function whose body is one or two lines delegating to another function adds an interface without adding depth. It's pure overhead unless it genuinely simplifies the caller's mental model.
3. **Check if the split created more interfaces to learn.** Count the parameters and return values across the split functions. If the total surface area grew (more params, more intermediate data structures), the split hurt.

### What to do

- **Keep a function together if its logic is tightly coupled and sequential.** A 60-line function that reads a config, validates it, and applies defaults is fine as one unit if each step feeds directly into the next and no step is reused elsewhere.
- **Split only when you can create a deep, independent abstraction.** A good split produces a function with a simple interface that hides meaningful complexity. If you can't write a one-sentence doc comment that fully describes the new function's contract without referencing the caller, don't split.
- **Prioritize depth over shortness.** After splitting, check: is each resulting function deep (simple interface, meaningful work hidden)? If not, merge them back. A 100-line function with a clear signature is preferable to five 20-line functions that can only be understood as a group.

### Decision procedure

When you're considering splitting a function, run this checklist:

1. Can the extracted function be understood without knowing its caller? → If no, don't split.
2. Does the extracted function have a clear, simple contract expressible in one sentence? → If no, don't split.
3. Will the extracted function be used in more than one place, or does it hide genuine complexity? → If neither, don't split.
4. Did the split reduce the overall complexity of the _system_? A split can make each piece look simpler locally while increasing total system complexity (more interfaces, more call sites, more intermediate state). If the system got harder to reason about, merge it back.

---

## Principle 4: Write Comments That Capture What Code Cannot

A widespread belief holds that comments are failures — that "good code is self-documenting" and comments indicate the code isn't clear enough. This is wrong. Comments are not failures. They represent information that has no representation in code: intent, rationale, high-level abstractions, and non-obvious constraints. Well-written comments increase the value of the code and play a fundamental role in defining abstractions. Do not default to omitting comments on the theory that the code should speak for itself.

### How to diagnose the problem

_Addresses: unknown unknowns, obscurity._

1. **Look for long or compound method names compensating for missing docs.** Names like `fetchUserDataAndRetryOnTimeoutWithExponentialBackoff` are trying to be the documentation. They fail — they can't express the contract, the edge cases, or the "why."
2. **Check if a developer must read the implementation to use the interface.** Open a class or module and look only at the public signatures and any existing comments. Could you use this module correctly? If not, comments are missing.
3. **Search for "what" comments that restate code.** Comments like `// increment counter` above `counter += 1` are noise. They add no information. The useful comment would explain _why_ the counter is being incremented at this point.

### What to do

- **Write interface comments for every public class, method, and function.** The comment must be sufficient for a caller to use the interface correctly without reading the implementation. Include: what the method does (abstractly), what each parameter means and its constraints, what is returned, and what side effects occur.
- **Capture the "why" in implementation comments.** When the code does something non-obvious — a performance optimization, a workaround for a library bug, a constraint imposed by an external system — write a comment explaining the reason. Future developers (including you) will not remember.
- **Use comments to define abstractions.** If a module's purpose is to "provide a fault-tolerant connection pool," say so at the top of the file. This high-level framing lets readers interpret every detail in the code through the right lens.
- **Never use a cryptic short name to avoid writing a comment.** If you need a long name to make the code self-documenting, you actually need a short name plus a comment. The comment carries the information; the name is a handle.

---

## Principle 5: Decide What Matters and Structure Around It

Good design requires identifying the critical constraints — correctness invariants, performance needs, reliability requirements — and making them prominent. Everything else should be minimized or hidden.

### How to diagnose the problem

_Addresses: unknown unknowns, obscurity._

1. **Look for configuration surfaces that expose too much.** If a module requires the caller to set 15 parameters before it works, most of those parameters probably don't matter for most callers. The module is treating unimportant things as important.
2. **Check for shallow classes that exist because "everything needs a class."** A class with one method and no state is probably not hiding anything useful. It exists because the developer treated structure as important when it wasn't.
3. **Look for missing leverage.** Leverage means one piece of information or one design decision that eliminates multiple problems. If you see the same concept handled in five different places in slightly different ways, nobody identified the leverage point.
4. **Check for "unknown unknowns" — important things the design ignores.** If developers keep getting surprised by failures, if edge cases cause disproportionate debugging time, or if a subsystem's behavior is unpredictable to its callers, something important was not identified and elevated. The symptom is wasted effort in areas nobody expected to be hard.

### What to do

- **Provide defaults for everything that doesn't matter to most callers.** Expose a simple constructor/factory that works out of the box. Offer a second, detailed constructor for the rare caller who needs control. The defaults encode your judgment about what matters.
- **For every configuration parameter, ask: "can the caller determine a better value than we can here?"** If no, hide it with a default — the module has more context than the caller. If yes, expose it; that's what parameters are for.
- **Make important things prominent.** If a constraint is critical (e.g., "this function must be called before X"), put it in the name, the doc comment, and the type signature if possible. Don't bury it in paragraph 4 of an implementation comment.
- **Centralize leverage points.** If one invariant governs many behaviors, make that invariant explicit and central — a single source of truth that other code derives from, rather than scattered checks.
- **When unsure what matters, commit to a hypothesis.** Pick a bet, structure the code around it, and see if it simplifies things. If it doesn't, you'll learn what actually matters. Indecision leads to designs that hedge on everything and commit to nothing — the worst outcome.
- **Hide what doesn't matter.** Handle exceptions internally instead of propagating them. Absorb complexity into the module so callers don't see it.
- **But not at any cost.** The asymmetry justifies substantial internal complexity to simplify an interface — even one parameter every caller must set is worth real implementation work to absorb. Stop pulling complexity down when it (a) doesn't relate to the module's purpose, (b) is something the caller genuinely needs to control, or (c) doesn't actually simplify the interface from the caller's perspective.

---

## Applying These Principles

These principles work as continuous practice, not stages of a workflow — Ousterhout's "strategic programming" argument is that design quality is invested in on every change, not deferred to a later refactoring or documentation pass.

When designing an API or module signature, start with Principle 1 (general-purpose) and Principle 5 (what matters). Ask: what are the primitive operations, and what should be hidden?
When writing or reading control flow, apply Principle 2 (eliminate special cases). Ask: can the normal path handle this edge?
When considering whether to extract a function or class, apply Principle 3 (split based on complexity). Ask: did this split create depth or just more surface area?
When writing comments or signatures, apply Principle 4 — Ousterhout argues comments should be written _first_, as a design tool, not appended as documentation. Ask: could a developer use this interface from the signature and comments alone?
When choosing defaults, exposure, or what to make prominent, apply Principle 5. Ask: is what matters prominent, what doesn't matter hidden, and the default sensible?

When reviewing code, look across all the principles' diagnostics simultaneously — they often co-occur.
