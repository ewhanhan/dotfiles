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

## What's included

| Tool    | Description              |
| ------- | ------------------------ |
| Zsh     | Shell with Zim framework |
| Ghostty | Terminal emulator        |
| Tmux    | Terminal multiplexer     |
| Neovim  | Editor (LazyVim)         |

## Documentation

- [chezmoi documentation](https://chezmoi.io/docs/)
