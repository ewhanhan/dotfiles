---
name: frontend-system-design
description: >
  Frontend system design and architecture using the RADIO framework —
  Requirements, Architecture, Data model, Interface, Optimizations.
  Covers scoping functional and non-functional requirements, breaking
  a product into client and server components, modeling
  server-originated and client-only data, designing server-client and
  inter-client APIs (REST vs GraphQL, polling vs SSE vs WebSocket),
  optimization deep dives (performance, networking, accessibility,
  i18n, security), and evaluation axes for articulating tradeoffs.
  Make sure to use this skill whenever a user is sketching the
  architecture of a frontend product or feature — designing a feed,
  dashboard, chat, editor, collaborative tool, or any client-heavy
  app — even if they don't mention "system design" or "RADIO" by
  name. Concrete triggers: "how should I structure the data fetching
  for X", "how do I break this feature into components", "what API
  shape makes sense for Y", "we need to design a (Twitter / Notion /
  Figma)-like product, where do I start", "what should I optimize
  first". Does NOT trigger for implementation work (writing
  components, debugging hooks, fixing re-renders — use
  react-resilient-components or vercel-react-best-practices), backend
  / distributed-system design, or general software architecture
  outside the frontend domain.
---

# The RADIO Framework

Approach your front end system design in a structured fashion. A good structure is half the battle won.

## What is RADIO about?

Start by understanding the **R**equirements, defining the high level **A**rchitecture and the **D**ata Model. Then define the **I**nterfaces between the components in the product and talk about any **O**ptimizations or dive deep into specific areas which require special attention.

- **Requirements exploration**: Understand the problem thoroughly and determine the scope by asking a number of clarifying questions
- **Architecture / high-level design**: Identify the key components of the product and how they are related to each other
- **Data model / core entities**: Describe the core entities and its data – the fields each entity contains and which component(s) they belong to
- **Interface definition (API)**: Define the interface (API) between components in the product, functionality of each API, their parameters and responses
- **Optimizations and deep dive**: Discuss possible optimization opportunities and specific areas of interest when building the product

## Using RADIO framework in interviews

Use RADIO as a guide and not as a fixed structure that you have to follow squarely.

You **should not** follow the steps in rigid, linear order (Requirements -> Architecture -> Data model -> Interface -> Optimizations). The framework's main purpose is to ensure you cover all critical aspects of the design in a systematic way. The discussion is iterative and it makes sense to revisit the various aspects as you handle more features. You might even change the architecture entirely along the way and that is alright (if you have a good reason).

The initial step, Requirements exploration (**R**), is the most crucial step to start with. You cannot design a product without first understanding what problems it needs to solve and the target audience.

Once the requirements are set, the next steps form the **core design phase**: Architecture (**A**) and Data model (**D**) are usually addressed early on, as the fundamental structure and state of the application dictate everything else. Interface definition (**I**) naturally follows the Architecture (**A**) and Data model (**D**), as you need to define how the components (like the APIs between client and server, or within components the client) communicate using the data model you've established. Some people prefer to define the Interface (**I**) first before moving on to Architecture (**A**) and Data model (**D**). That's ok and in fact makes more sense for certain products.

Optimizations (**O**) usually come last, as they are a refinement of the complete design. They often involve deep dives into specific non-functional requirements established in step the Requirements (**R**) step.

You should backtrack and re-address earlier sections based on new insights or interviewer feedback. For example:

- During the Architecture (**A**) phase, if you realize a feature requirement from **R** means your initial Data model (**D**) won't work or isn't ideal, you should immediately go back and revise the Data model (**D)**.
- The interviewer might interrupt and ask for a Deep Dive (**O**) into a component immediately after you mention it in the Architecture (**A**) step (unlikely but possible). You should be prepared to follow their lead. However, do remember to resume from where you left off if you have not completed a holistic design of the product and covered every aspect in the core design phase (Architecture (**A**), Data model (**D**), and Interface (**I**)).

**Write things down.** it's not uncommon to forget some to cover some things along the way. Every now and then, refer to it to remind you of what is left to be covered.

## Summary

| Step                             | Objective                                                                                                                 |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| Requirements exploration         | Understand the problem thoroughly and determine the scope by asking a number of clarifying questions.                     |
| Architecture / High-level design | Identify the key components of the product and how they are related to each other.                                        |
| Data model                       | Describe the various data entities, the fields they contain, and which component(s) they belong to.                       |
| Interface definition (API)       | Define the interface (API) between components in the product, functionality of each APIs, their parameters and responses. |
| Optimizations and deep dive      | Discuss about possible optimization opportunities and specific areas of interest when building the product.               |

### RADIO framework

1. **Requirements exploration**: Understand the problem thoroughly and determine the scope by asking a number of clarifying questions.
2. **Architecture / High-level design**: Identify the key components of the product and how they are related to each other.
3. **Data model**: Describe the various data entities, the fields they contain and which component(s) they belong to.
4. **Interface definition (API)**: Define the interface (API) between components in the product, functionality of each APIs, their parameters and responses.
5. **Optimizations and deep dive**: Discuss about possible optimization opportunities and specific areas of interest when building the product.

### Evaluation axes

1. **Problem exploration**: Demonstrated understanding of the problem, asked clarifying questions to reduce ambiguities and gathered sufficient requirements.
2. **Architecture**: Broke down the problem into smaller independent parts, defined their responsibilities and how these components can work together.
3. **Technical proficiency**: Demonstrated technical knowledge and proficiency of domain fundamentals (e.g. performance, networking, accessibility, i18n, security, etc), relevant technologies and APIs.
4. **Exploration and tradeoffs**: Suggested various possible approaches on how to achieve certain functionality, explained the pros and cons and made recommendations.
5. **Product and UX sense**: Showed consideration for user experience and decisions to make the product a great one.
6. **Communication and collaboration**: Conveyed thoughts and ideas clearly and concisely.

### Common mistakes

- Jumping into answering the question immediately without first asking questions and gathering requirements.
- Approaching the question in an unstructured manner, going all over the place and missing out on important areas.
- Insisting on only one solution or the best solution without realizing that each solution has tradeoffs.
- Remaining silent the entire time and only thinking in their head.
- Using buzzwords without being able to explain them.

## Reference files

- `references/requirements.md` — Requirements exploration
- `references/architecture.md` — Architecture / high-level design
- `references/data-model.md` — Data model
- `references/interface.md` — Interface definition (API)
- `references/optimizations.md` — Optimizations and deep dive
- `references/evaluation-axes.md` — Evaluation axes (what interviewers score)
