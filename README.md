# Dotfiles

Personal dotfiles managed with [chezmoi](https://chezmoi.io).

## Setup

### Fresh machine

```shell
sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin init --apply https://github.com/ewhanhan/dotfiles.git
```

### Existing machine

```shell
chezmoi init --apply
```

### Agent skills

After setup, install the skills written in [estack](https://github.com/ewhanhan/estack).
Run the same command again to pick up new skills.

```shell
npx skills@1.10.1 add ewhanhan/estack -g --skill '*' -a universal claude-code -y
```

The CLI stores each skill in `~/.agents/skills/` and links it into `~/.claude/skills/`.
Chezmoi still manages `frontend-system-design`. Install third-party skills separately.

The command replaces any directory in `~/.claude/skills/` that has the name of an estack
skill. It does not ask first and keeps no copy. Back up local edits in those directories
before you run it.

To update just the installed estack skills:

```shell
npx skills@1.10.1 update -g --source ewhanhan/estack
```

## What's included

| Tool    | Description              |
| ------- | ------------------------ |
| Zsh     | Shell with Zim framework |
| Ghostty | Terminal emulator        |
| Tmux    | Terminal multiplexer     |
| Neovim  | Editor (LazyVim)         |

## Documentation

- [chezmoi documentation](https://chezmoi.io/docs/)
