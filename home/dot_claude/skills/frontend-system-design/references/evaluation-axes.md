## Evaluation axes

If you thought about a tradeoff but never verbalized it, it did not happen as far as the evaluation is concerned. Make every decision and consideration visible through your narration and diagrams.

### Problem exploration

- Demonstrated thorough understanding of the problem.
- Explored the requirements sufficiently by asking relevant clarifying questions to minimize ambiguities.
- Gathered functional and non-functional requirements of the problem.
- Defined the scope of the problem.
- Identified the important aspects of the problem to focus on and address.

**Relevant framework sections:** Requirements exploration

### Architecture

- Developed an architecture that solved the entire problem sufficiently.
- Broke down the problem into smaller independent parts of suitable granularity.
- Identified components of the system and defined their responsibilities clearly.
- Articulated how these components will work together and defined/described the API between these components.
- Developed an architecture that can be put into practice.
- Developed an architecture with scalability and reusability in mind, one that can be extended to support future requirements.

**Relevant framework sections:** Architecture / High-level design, Data model, Interface definition

### Technical proficiency

- Demonstrated technical knowledge and proficiency of front end fundamentals, common technologies and APIs.
- Able to dive into specific front end domain areas where relevant to the problem.
- Identified areas which need to be paid special attention to and addressed them by proposing solutions and analyzing their tradeoffs.

_Front end domain areas include Performance, Networking, HTML/CSS, Accessibility, Internationalization, Security, Scalability, etc._

**Relevant framework sections:** Architecture / High-level design, Optimizations and deep dive

### Exploration and tradeoffs

- Offered various possible solutions to the problems at hand and explained the pros and cons of each solution.
  - The "problem" here doesn't necessarily refer to the given system design question.
  - While solving the given question, there would be smaller problems to solve/questions to answer and each small problem/question can have various solutions and choices to make.
- Explained the suitability of the solutions given the context and requirements and provided recommendations for the context of the question.
  - Do not insist there is only one possible solution. Good questions usually have a few possible solutions where the suitability of each depends on the context.
  - Even if the other solutions are clearly and obviously bad, do still mention them and briefly explain why they are bad.

Show the alternatives you rejected, not just the one you picked

Naming two or three options and articulating why the chosen one fits the context is a stronger leveling signal than arriving at the same final answer silently. Dismissing obvious non-starters out loud still counts as tradeoff reasoning.

**Relevant framework sections:** Requirements exploration, Data model, Interface definition, Optimizations and deep dive

### Product and UX sense

- Proposed a robust solution that lays the foundation of a good product.
- Considered user experience when answering: loading states, performance (perceived or actual), mobile friendliness, keyboard friendliness, etc.
- Considered error cases and suggested ways to handle them.

**Relevant framework sections:** Optimizations and deep dive

### Communication and collaboration

- Conveyed their thoughts and ideas clearly and concisely.
- Explained complex concepts with ease.
- Asks good questions and seeks opinions where relevant.

**Relevant framework sections:** Architecture / High-level design, Data model, Interface definition, Optimizations and deep dive

### Evaluation axes mapped to RADIO

| Axis                            | R   | A   | D   | I   | O   |
| ------------------------------- | --- | --- | --- | --- | --- |
| Problem exploration             | ✅  | -   | -   | -   | -   |
| Architecture                    | -   | ✅  | ✅  | ✅  | -   |
| Technical proficiency           | -   | ✅  | -   | -   | ✅  |
| Exploration and tradeoffs       | -   | ✅  | ✅  | ✅  | ✅  |
| Product and UX sense            | -   | -   | -   | -   | ✅  |
| Communication and collaboration | ✅  | ✅  | ✅  | ✅  | ✅  |
