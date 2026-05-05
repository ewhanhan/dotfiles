## Optimizations and deep dive

**Objective**: Discuss about possible optimization opportunities and specific areas of interest when building the product.

### General optimization / deep dive areas

Here's a list of topics you can dive into. Bear in mind that the importance of a topic depends on the product and some topics are entirely irrelevant to certain products.

- Performance optimizations
- Networking techniques and optimization
- User experience
- Accessibility (a11y)
- Search engine optimization
- Multilingual support
- Multi-device support
- Security

### Choosing topics

We emphasize again the importance of staying relevant to the problem/system at hand.

As a general rule of thumb, avoid spending time on the following topics that are not likely to affect the system architecture.

### Exceptions

You should only bring up any of the above topics when they directly affects the architecture or constraints of the system you're designing. In other words, mention it when the choice has meaningful implications, not just as a personal preference.

For e.g., mentioning the JavaScript framework or metaframework is relevant when:

1. The problem domain dictates it. If the system's nature aligns with a particular framework paradigm:
   - Example: You're designing a highly dynamic dashboard with complex client-side interactions → React or Vue may be relevant.
   - Example: You're building a content-heavy marketing site optimized for SEO → Next.js, Remix, or Nuxt might be worth mentioning due to the ability to perform server-side rendering (SSR) and static site generation (SSG).

2. When performance, rendering, or deployment strategy depends on it. If the architecture discussion involves rendering strategy or performance:
   - CSR vs SSR vs SSG vs ISR (e.g., Next.js or Remix enabling SSR and caching at the edge).
   - Trade-offs between SPA navigation and server-rendered first loads.
   - CDN or edge delivery considerations tied to the framework (e.g., Vercel's Next.js ecosystem).

When not to bring it up:

- When the discussion is about data flow, caching, APIs, or component communication. Those are conceptual and independent of framework choice.
- When you're asked to "design" a system, not "implement" it. Focus on user flow, data handling, state management, and communication patterns first.

Spend time on a topic only when it changes architectural trade-offs — not when it's just an implementation detail or something every application needs.
