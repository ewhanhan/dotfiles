---
description: Spawn a new Claude Code session in a tmux window
allowed-tools: ['Bash']
argument-hint: '[prompt]'
disable-model-invocation: true
---

# Spawn a New Claude Code Session in tmux

## Arguments

```text
$ARGUMENTS
```

Run `tmux new-window -n claude -- claude` with the prompt appended if provided.
