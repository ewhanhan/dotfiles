---
name: no-find
enabled: true
event: bash
conditions:
  - field: command
    operator: regex_match
    pattern: ^find\b
action: block
---

Use `fd` instead of `find` for better performance and simpler syntax.
