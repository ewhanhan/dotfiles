# CLAUDE.md

## Project Overview

dotfiles repository using **chezmoi** for configuration management. Source files live in `~/.local/share/chezmoi/home/` and are applied to `$HOME` via `chezmoi apply`. Supports templating, conditional configs, and automated setup scripts.

## Chezmoi Filename Conventions

| Prefix/Suffix      | Meaning                   | Example                                   |
| ------------------ | ------------------------- | ----------------------------------------- |
| `dot_`             | Becomes `.` in target     | `dot_zshrc` → `.zshrc`                    |
| `executable_`      | Sets executable bit       | `executable_script` → `script` (chmod +x) |
| `.tmpl`            | Go template processing    | `dot_gitconfig.tmpl` → `.gitconfig`       |
| `run_`             | Script runs on apply      | `run_once_setup.sh`                       |
| `run_once_`        | Runs only first time      | Tracked in chezmoi state                  |
| `run_onchange_`    | Runs when content changes | Hash-based change detection               |
| `before_`/`after_` | Execution order           | `run_onchange_before_install.sh`          |

## Repository Structure

```
~/.local/share/chezmoi/
├── .chezmoiroot              # Points to home/ as source root
├── notes/                    # Style guides (bash, markdown, typescript)
├── tests/                    # Bats test suite
└── home/                     # Chezmoi source root
    ├── .chezmoi.toml.tmpl    # Config with prompts (personal, email, terminal)
    ├── .chezmoiexternal.toml # External repos (nvim)
    ├── .chezmoiignore.tmpl   # Conditional ignores by OS/terminal
    ├── .chezmoidata/         # Data files (packages.toml)
    ├── .chezmoiscripts/      # Setup scripts (brew, macos defaults)
    ├── dot_config/           # XDG configs → ~/.config/
    └── dot_local/            # Local files → ~/.local/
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

## Code Conventions

**Section Headers:** Config files use `# === SECTION NAME ===` (ALL CAPS, `&` for compounds)

**Shell Style:** Follow Google Shell Style Guide (see `notes/guides/bash-styleguide.md`):

- 2-space indent, no tabs
- `[[ ]]` over `[ ]` for tests
- `$(command)` over backticks
- Declare function-local variables with `local`

**Commit Messages:** Conventional Commits (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`)
