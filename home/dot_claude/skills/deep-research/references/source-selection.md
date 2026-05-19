# Source Selection Guide

Sources are not equal. Their weight depends on the topic AND the substrate. This guide maps both to source priorities.

The skill applies across two substrates — and most projects mix them:

- **External substrate** — the public web, government records, third-party data, published research
- **Internal / corpus substrate** — the user's codebase, datasets, logs, document set, tickets, internal docs

The same conceptual axes apply to both. Only the venues change.

---

## How to Use This Guide

1. Identify the substrate(s) — external, internal, or mixed
2. For each significant claim, ask which axis-position is needed (primary? practitioner? adversarial?)
3. Use the axis priorities for that research type as primary acquisition targets
4. Use secondary axes to fill gaps and triangulate
5. Watch for red flags across all sources

---

## The Five Source Axes

Source weight is best evaluated along five axes. A single source occupies a point in this space, and the most reliable findings come from sources that span multiple axes.

### Axis 1: Primary / Authoritative

The source of truth. The thing the rest of the world is paraphrasing.

**External examples:** .gov regulations, SEC filings, court opinions, original RFCs, standard-body specs (W3C/IETF/ISO), peer-reviewed primary research, the company's own product documentation, original legislation
**Internal / corpus examples:** schema definitions, API contracts, spec documents, source code itself, test fixtures, source-of-truth tables, configuration files, the design doc the work was built from

**Strength:** Direct, traceable, defensible
**Weakness:** Can be outdated, hard to navigate, may not reflect lived reality
**Signal boost:** Cross-reference with practitioner and adversarial axes to understand "as written" vs "as practiced." For code: the code is the source of truth when code and docs disagree.

### Axis 2: Practitioner / Lived-experience

Real people, doing the thing, describing what actually happens.

**External examples:** Reddit and niche forums, Hacker News, Stack Overflow, ProductHunt threads, conference talks, podcast interviews, Discord and Slack communities
**Internal / corpus examples:** support tickets, on-call notes, internal Slack threads, PR review discussions, postmortems, author git blame on the gnarly code, design docs with their decision history

**Strength:** Reveals friction, edge cases, real workflows, the gap between marketing and operation
**Weakness:** Anecdotal, may be outdated, selection bias, the loudest voice wins
**Signal boost:** Look for patterns across multiple accounts. Weight detailed, specific experiences over vague opinions. Check dates and version-relevance.

### Axis 3: Adversarial / Negative-signal

What goes wrong, what fails, what people complain about. Often the most honest part of the evidence.

**External examples:** 1- and 2-star reviews on G2/Capterra/Trustpilot/App Store, BBB complaints, court filings, FTC and regulatory enforcement actions, academic "limitations" sections, dissenting opinions, churn analyses
**Internal / corpus examples:** error logs, exception traces, incident postmortems, abandoned branches, recent reverts, TODO/FIXME/XXX/HACK comments, deprecated-but-still-used modules, failing or skipped tests, churned customer feedback, support tickets categorized as "won't fix"

**Strength:** Reveals real pain points; calibrates expectations; cuts through promotional framing
**Weakness:** Selection bias toward complainers; may overstate severity
**Signal boost:** Patterns across many complaints are signal; a single outlier complaint is noise. For code, the same TODO across 5 files is a structural finding, not five separate notes.

### Axis 4: Derived / Aggregated

The bird's-eye view. Someone else did the rollup.

**External examples:** Industry reports (IBISWorld/Statista/Grand View), market research firms, systematic reviews, news syntheses, financial analyst notes
**Internal / corpus examples:** dashboards, metric exports, BI views, query result aggregates, summary statistics, code complexity reports, dependency graphs, test coverage reports, deployment frequency stats

**Strength:** Compression of large evidence into a single view
**Weakness:** Methodology often opaque; aggregation hides outliers; can lag reality
**Signal boost:** Always check methodology. Two aggregations with different numbers reveal more than one alone. For code metrics, the trend over time is more useful than the snapshot.

### Axis 5: Operational Reality

What the organization or system is actually doing right now, regardless of what it says it does.

**External examples:** Job postings (reveal strategy and gaps), conference sponsor lists, partnership announcements, product changelogs, regulatory comment periods (reveal industry concerns), recent press releases
**Internal / corpus examples:** Recent commit cadence by area, PR review patterns, CODEOWNERS, deployment frequency, on-call rotations, sprint planning docs, OKR docs, hiring requisitions for the relevant team

**Strength:** Reveals priorities, investment areas, blind spots
**Weakness:** Lagging by weeks to months; can be noisy
**Signal boost:** Job postings reveal where companies are investing AND struggling. Commit cadence reveals where engineering attention is going. Both reveal strategy more honestly than marketing or roadmaps.

---

## Substrate-Aware Acquisition Tactics

### Acquiring from the external substrate

- Web search for surface scan; targeted fetches for depth
- Use `site:` filters for forums, government, academic, review sites
- Triangulate market data across at least 2 aggregators
- Always check date and methodology
- Use WebFetch for full-text reads when a summary isn't enough

### Acquiring from the internal / corpus substrate

- File listings, READMEs, and dependency manifests for orientation (Layer 1)
- Targeted grep/glob for symbol or pattern discovery (Layer 2)
- Full file reads for execution-path tracing (Layer 3)
- `git log` + `git blame` for history and ownership (Layer 3 + 5)
- Test files reveal intended behavior (Authority axis)
- TODO/FIXME comments and error logs reveal practitioner pain (Adversarial axis)
- For datasets: schema first, then aggregates, then outlier samples, then correlations
- For logs: narrow the time window first, then group by error-type, then trace-id depth on representative cases

### Acquiring from mixed substrates (most projects)

- Map sub-questions to substrates upfront — which questions are answerable from the web vs the corpus vs both?
- Web for industry context and standards; corpus for the specifics of this implementation
- Cross-check: when the web says "best practice X" and the corpus does Y, the gap is itself a finding

---

## Cross-Research-Type Matrix

| Research Type                          | Primary Axes                              | Secondary Axes               | Substrate |
| -------------------------------------- | ----------------------------------------- | ---------------------------- | --------- |
| New market entry                       | Derived + Authoritative + Operational     | Practitioner + Adversarial   | External  |
| Regulatory / compliance                | Authoritative + Adversarial               | Derived + Practitioner       | External  |
| Feature / product research             | Adversarial + Practitioner + Operational  | Derived                      | Mixed     |
| Competitive analysis                   | Operational + Adversarial + Derived       | Authoritative + Practitioner | External  |
| Problem-solving / how-did-others-do-it | Practitioner + Adversarial + Derived      | Authoritative                | Mixed     |
| Codebase investigation                 | Authoritative + Adversarial + Operational | Practitioner + Derived       | Internal  |
| Incident / anomaly investigation       | Adversarial + Derived + Operational       | Authoritative + Practitioner | Internal  |

---

## Source Red Flags

Deprioritize or flag with low confidence.

**External red flags:**

- Content farms and SEO-optimized listicles (high volume, low signal)
- Undated content with no author attribution
- Sources with obvious commercial bias toward a specific product
- Market research from unknown firms with suspiciously precise numbers
- Social media posts from accounts that only promote one product
- "Expert" roundups that are link-building exercises
- Any source that makes claims without citing its own sources

**Internal / corpus red flags:**

- Stale docs (last-modified date long before the relevant code last changed)
- Auto-generated docs that nobody has reviewed (often drift from reality)
- Test fixtures or seed data presented as evidence of real-world behavior
- Code comments contradicted by the code below them (the code is what runs)
- Dashboards with broken or stale data sources (a green metric on a dead pipeline)
- Postmortems written immediately after incidents without follow-up verification
- "Best practice" docs from before a major refactor
- Tribal knowledge in Slack DMs that was never written down — verify before relying on it

---

## When Sources Conflict

1. State the disagreement explicitly in the output
2. Weight by axis position (primary/authoritative > derived; specific > generic)
3. Weight by recency (newer usually wins, unless the older source is more rigorous OR more version-relevant for code)
4. Weight by specificity (exact topic > related topic)
5. Weight by incentive alignment (who benefits from each claim being true?)
6. For corpus: the code is the source of truth when code and docs disagree
7. Present both sides and flag the conflict for the reader
