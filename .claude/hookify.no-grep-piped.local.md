---
name: no-grep-piped
enabled: true
event: bash
conditions:
  - field: command
    operator: regex_match
    pattern: \|\s*grep\b
action: block
---

Use `rg` (ripgrep) instead of piped grep. Try: `rg 'pattern' file`
