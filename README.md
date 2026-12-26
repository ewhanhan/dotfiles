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

### Ephemeral machine

For containers, Codespaces and short-lived VMs. It asks nothing, skips Homebrew, and
installs a small toolset with [mise](https://mise.jdx.dev) in under a minute.

```shell
DOTFILES_EPHEMERAL=1 sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin init --one-shot https://github.com/ewhanhan/dotfiles.git
```

If this repository is private, git needs access to it first: sign in to GitHub, or use
`git@github.com:ewhanhan/dotfiles.git` with a forwarded SSH agent.

`--one-shot` removes chezmoi, its config and the clone afterwards. Use `--apply` instead to
keep them.

GitHub Codespaces and VS Code dev containers can use this repository as their dotfiles
repository. They clone it themselves and run `install.sh` (made by
`chezmoi generate install.sh`).

On Linux without a terminal, setup assumes an ephemeral machine. For a permanent one, set
`DOTFILES_EPHEMERAL=0` and pass the answers as flags:

```shell
DOTFILES_EPHEMERAL=0 sh -c "$(curl -fsLS get.chezmoi.io)" -- -b ~/.local/bin init --apply \
  --promptDefaults --promptBool "Is this a personal machine=false" \
  https://github.com/ewhanhan/dotfiles.git
```

`install.sh` takes no flags, so don't set `DOTFILES_EPHEMERAL=0` for a Codespace or a dev
container.

To make an ephemeral machine permanent, set `ephemeral = false` in
`~/.config/chezmoi/chezmoi.toml` and run `chezmoi init --prompt --apply`.

Bash stays the login shell and has the same tools; start `zsh` yourself. Its first start
takes a few seconds, because it downloads the Zim modules. Git commits use the GitHub
noreply address.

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

### Git worktrees

[Worktrunk](https://worktrunk.dev) (`wt`) manages worktrees. Its config puts them beside a
bare repository in `.bare`. To clone a repository into that layout:

```shell
git clone --no-checkout <url> myproject && cd myproject
mv .git .bare && echo 'gitdir: ./.bare' >.git
git config core.bare true
wt switch main
```

Use the repository's default branch in place of `main`. If new branches start from a
different branch, such as `dev`, also run `git config worktrunk.default-branch dev`.

Claude Code gets worktrunk's plugin from `claude.toml`. The plugin includes the `worktrunk`
skill, creates agent worktrees with `wt`, and marks active sessions in `wt list`.

## What's included

| Tool    | Description              |
| ------- | ------------------------ |
| Zsh     | Shell with Zim framework |
| Ghostty | Terminal emulator        |
| Tmux    | Terminal multiplexer     |
| Neovim  | Editor (LazyVim)         |

## Documentation

- [chezmoi documentation](https://chezmoi.io/docs/)
