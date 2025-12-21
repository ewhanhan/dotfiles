---
name: no-grep-standalone
enabled: true
event: bash
conditions:
  - field: command
    operator: regex_match
    pattern: ^grep\b(?!.*\|)
action: block
---

Use `rg` (ripgrep) instead of `grep` for better performance and features.
