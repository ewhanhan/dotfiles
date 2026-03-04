# CLAUDE.md

## Project Overview

dotfiles repository using **chezmoi** for configuration management. Source files live in `~/.local/share/chezmoi/home/` and are applied to `$HOME` via `chezmoi apply`. Supports templating, conditional configs, and automated setup scripts.

## Chezmoi Filename Conventions

- `dot_` → `.` in target (`dot_zshrc` → `.zshrc`)
- `executable_` → sets chmod +x
- `.tmpl` → Go template processing
- `run_` → script runs on apply; `run_once_` → first time only; `run_onchange_` → on content change
- `before_`/`after_` → execution order

## Repository Structure

```
~/.local/share/chezmoi/
├── .chezmoiroot              # Points to home/ as source root
├── notes/                    # Style guides and references
├── tests/                    # Bats test suite
└── home/                     # Chezmoi source root
    ├── .chezmoi.toml.tmpl    # Config with prompts (personal, email, terminal)
    ├── .chezmoiexternal.toml # External repos (nvim)
    ├── .chezmoiignore.tmpl   # Conditional ignores by OS/terminal
    ├── .chezmoidata/         # Data files (packages.toml, mise-tools.toml, claude.toml)
    ├── .chezmoiscripts/      # Setup scripts (brew, macos defaults)
    ├── dot_config/           # XDG configs → ~/.config/
    ├── dot_local/            # Local files → ~/.local/
    └── dot_claude/           # Claude Code config → ~/.claude/
```

## Architecture

**Terminal Stack:** Ghostty → Tmux → Neovim (unified `Ctrl+h/j/k/l` navigation via smart-splits)

**Tmux config**: `home/dot_config/tmux/tmux.conf` — TPM plugin sources at `~/.config/tmux/plugins/<plugin>/` — check actual source before claiming what a plugin does.

**Zsh Loading Order** (in `.zshrc`):

1. `conf.d.pre/*.zsh` - Module config before Zim (fzf, history, autosuggestions)
2. `functions/*.zsh` - Custom shell functions from `~/.local/share/zsh/functions/`
3. Zim framework init - Plugins from `.zimrc`
4. `conf.d/*.zsh` - Post-init config (env, completion, interactive settings)
5. `.p10k.zsh` - Powerlevel10k theme
6. `.zshrc.local` - Machine-specific overrides (not tracked)

**Data-Driven Packages:** Homebrew packages defined in `.chezmoidata/packages.toml`, consumed by templated install script. Supports conditional packages via `personal` flag.

**Tool Management:** mise handles language runtimes; Homebrew handles CLI tools and system packages. mise config in `home/dot_config/mise/config.toml.tmpl`, tool definitions in `.chezmoidata/mise-tools.toml`.

## Development Commands

```bash
# Chezmoi
chezmoi apply -v              # Apply with verbose output
chezmoi diff                  # Preview changes
chezmoi add <file>            # Add file to chezmoi
chezmoi re-add <file>         # Re-add modified file

# Testing
./tests/run_tests.bash              # Run all Bats tests
./tests/run_tests.bash zsh/         # Run specific suite
./tests/run_tests.bash zsh/cpwd.bats  # Run single test file

# Linting & Formatting
shellcheck --shell=bash <script>    # Lint shell scripts
shfmt -i 2 -ci -bn -w <script>      # Format shell (2-space indent)
stylua <lua-file>                   # Format Lua
taplo fmt <toml-file>               # Format TOML
```

## Testing Patterns

Tests use Bats with helper utilities in `tests/test_helper/bats_helper.bash`:

- `run_zsh_function <name> [args]` - Execute zsh function and capture output
- `setup_test_tmpdir` / `cleanup_test_tmpdir` - Isolated temp directories
- `create_mock_script <name> <body>` - Shadow commands with mocks
- `save_path` / `restore_path` - PATH isolation

Custom zsh functions in `home/dot_local/share/zsh/functions/` should have corresponding tests in `tests/zsh/`.

Integration tests live in `tests/integration/` and use `tests/test_helper/integration_helper.bash`. These test actual system state (installed tools, env vars) rather than isolated function behavior.

## Code Conventions

**Section Headers:** Config files use `# === SECTION NAME ===` (ALL CAPS, `&` for compounds)

**Shell Style:** Follow Google Shell Style Guide (see `notes/guides/bash-styleguide.md`):

- 2-space indent, no tabs
- `[[ ]]` over `[ ]` for tests
- `$(command)` over backticks
- Declare function-local variables with `local`

**Sync Tags:** Cross-file dependencies use `# SYNC(<id>)` comments. Grep for the tag to find all coupled files (e.g., `grep -r "SYNC(theme)"`).

**Partial Staging:** No `git add -p`. For intra-file splits: `git diff file > /tmp/p.patch`, write selective patch (desired hunks only), `git apply --cached /tmp/p.patch`, commit. Working tree untouched.

**Commit Messages:** Conventional Commits (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`)

## References

- [chezmoi Reference Manual](https://www.chezmoi.io/reference/) — key concepts, source state attributes, target types, application order, configuration, special files/directories, commands, templates, functions
- [chezmoi Command Overview](https://www.chezmoi.io/user-guide/command-overview/) — usage guide for chezmoi commands

## Notes

- This repo does not use git worktrees — chezmoi manages source-to-target mapping directly
- `.chezmoiroot` sets `home/` as the source root — all chezmoi-managed files live under `home/`, not the repo root
- Claude Code skills live in `home/dot_claude/skills/` with `skill-rules.json` as the index
