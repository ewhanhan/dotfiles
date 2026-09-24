# CLAUDE.md

<scope_continuations>
When the user replies with a vague continuation (`yes`, `ok`, `continue`, `option N`, `approved`), restate the next action in one sentence before any tool use — name the specific files, decision, or step you're about to act on, and stop if it doesn't match what they meant. This prevents fanning out across many small investigation turns when one targeted action would do.

Why: vague continuations correlate with the highest-cost prompts in this user's audit — one-word replies that produced 40+ real model turns of expansion (e.g., `"yes"` triggering 40 turns, `"option 4"` triggering 37). The restate-and-confirm checkpoint costs one sentence and prevents the runaway.
</scope_continuations>

<skill_triage>
Slash-command skills like `/vet`, `/feature-dev`, `/review-pr` are designed to drive multi-step workflows and produce many real model turns by design. Before invoking on a small change, ask first whether the user wants the full chain or a direct read — a 2-line bug fix doesn't need the same review machinery as a refactor. Reserve full skill chains for changes where the multi-step review is worth the cost.

Why: `/vet` and `/feature-dev` together drive the audit's heaviest single prompts (66 and 14 real model turns respectively). `/vet` alone consumed 9.75% of all tokens across 90 invocations. Sized to scope they're valuable; auto-invoking on every iteration compounds cost without proportional benefit.
</skill_triage>

## Project Overview

dotfiles repository using **chezmoi** for configuration management. Source files live in `~/.local/share/chezmoi/home/` and are applied to `$HOME` via `chezmoi apply`. Supports templating, conditional configs, and automated setup scripts.

## Chezmoi Filename Conventions

- `dot_` → `.` in target (`dot_zshrc` → `.zshrc`)
- `executable_` → sets chmod +x
- `.tmpl` → Go template processing
- `run_` → script runs on apply; `run_once_` → first time only; `run_onchange_` → on content change
- `before_`/`after_` → execution order
- `modify_` → non-destructive merge (existing target piped to stdin, script outputs merged result)

## Template Variables

Defined in `home/.chezmoi.toml.tmpl` (prompted during `chezmoi init`):

| Variable     | Type   | Values                                                 | Controls                                                                                     |
| ------------ | ------ | ------------------------------------------------------ | -------------------------------------------------------------------------------------------- |
| `.personal`  | bool   | true/false                                             | Personal vs. work machine distinctions                                                       |
| `.email`     | string | Git email                                              | Git config identity                                                                          |
| `.sudoOpRef` | string | 1Password reference, empty to disable                  | macOS: deploys `sudo-askpass` and sets `SUDO_ASKPASS` + `sudo -A` in zsh                     |
| `.langs`     | list   | `node`, `python`, `go`, `rust` (default: node, python) | Which mise `conf.d/` language fragments deploy and install (map in `.chezmoidata/mise.toml`) |

## Repository Structure

```
~/.local/share/chezmoi/
├── .chezmoiroot              # Points to home/ as source root
├── boilerplate/              # Script boilerplate templates
├── notes/                    # Style guides and references
├── tests/                    # Bats test suite
└── home/                     # Chezmoi source root
    ├── .chezmoi.toml.tmpl    # Config with prompts (personal, email, sudoOpRef, langs)
    ├── .chezmoiexternal.toml.tmpl # External repos (nvim, tpm)
    ├── .chezmoiignore.tmpl   # Conditional ignores by OS and data (sudoOpRef, langs)
    ├── .chezmoidata/         # Data files (packages.toml, mise.toml, claude.toml)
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

**Data Pipeline:** Data in `.chezmoidata/*.toml` → consumed by `.tmpl` templates → `chezmoi apply` → `run_onchange_*` scripts react to content changes:

- `packages.toml` → `run_onchange_before_install-packages.sh.tmpl` (Homebrew, macOS and Linux)
- `mise.toml` (language → fragment map) + `dot_config/mise/conf.d/*.toml` → `run_onchange_after_10-install-mise-tools.sh.tmpl` (mise runtimes)
- `claude.toml` → `run_onchange_after_update-claude-settings.sh.tmpl` (jq merge into `~/.claude/settings.json`)

`run_onchange_` scripts embed `{{ include "file" | sha256sum }}` in a comment — chezmoi hashes the rendered script, so when the data file changes, the hash changes and chezmoi re-runs the script.

**modify\_ Scripts:** For configs that shouldn't be fully replaced, `modify_` prefix pipes existing target content to stdin and outputs the merged result. Example: `btop/modify_btop.conf` uses `chezmoi:modify-template` to set specific keys (theme, vim_keys) without overwriting other user preferences.

**External Repos:** Nvim config (`ewhanhan/nvim.git`) and TPM are managed as separate git repos via `.chezmoiexternal.toml.tmpl` — not stored in this repo.

**Tool Management:** mise handles language runtimes; Homebrew handles CLI tools and system packages. mise settings in `home/dot_config/mise/config.toml`; tools in `home/dot_config/mise/conf.d/*.toml` fragments. `10-tools.toml` always deploys; language fragments deploy per `.langs`, mapped in `.chezmoidata/mise.toml`.

## Script Creation

Boilerplate templates live in `boilerplate/bash-boilerplate/`. All new scripts should use the appropriate boilerplate:

| If the script…                          | Use                | Repo example                     |
| --------------------------------------- | ------------------ | -------------------------------- |
| Is a simple utility (no option parsing) | `bash-simple`      | `executable_killport`            |
| Needs option parsing, debug, or errors  | `bash-simple-plus` | `executable_git-worktree-list`   |
| Has subcommands                         | `bash-subcommands` | —                                |
| Is an interactive shell function        | `functions.bash`   | `dot_local/share/zsh/functions/` |

**Shebang**: Use `#!/bin/bash` for all scripts (per Google Shell Style Guide). The boilerplate uses `#!/usr/bin/env bash` — change it when copying. This ensures scripts run against the system bash for POSIX compatibility rather than silently depending on Homebrew's bash 5.x.

**Workflow**: Copy the chosen boilerplate file to the target location with the correct name, then adapt it — strip verbose inline comments and ASCII art, keep the structural patterns (strict mode, `_main()`, `###` section headers), and fill in the actual logic.

```bash
shfmt -i 2 -ci -bn -w <script>
shellcheck --shell=bash <script>
```

## Development Commands

```bash
# Chezmoi
chezmoi apply -v              # Apply with verbose output
chezmoi diff                  # Preview changes
chezmoi add <file>            # Add file to chezmoi
chezmoi re-add <file>         # Re-add modified file

# Testing (default runs zsh/, NOT integration/)
./tests/run_tests.bash                # Run unit tests
./tests/run_tests.bash --integration  # Run integration tests only
./tests/run_tests.bash --all          # Run unit + integration tests
./tests/run_tests.bash zsh/           # Run specific suite
./tests/run_tests.bash zsh/cpwd.bats  # Run single test file
./tests/run_tests.bash -j 4           # Run with parallel jobs

# Linting & Formatting
shellcheck --shell=bash <script>    # Lint shell scripts
shfmt -i 2 -ci -bn -w <script>      # Format shell (2-space indent)
stylua <lua-file>                   # Format Lua
tombi format <toml-file>            # Format TOML
```

## Testing Patterns

Tests use Bats with helper utilities in `tests/test_helper/bats_helper.bash`:

- `run_zsh_function <name> [args]` - Execute zsh function and capture output
- `run_zsh '<code>'` - Run arbitrary zsh code
- `setup_test_tmpdir` / `cleanup_test_tmpdir` - Isolated temp directories
- `create_mock_script <name> <body>` - Shadow commands with mocks
- `create_logging_mock <name> <exit_code> [stdout]` - Mock that logs calls
- `get_mock_log <name>` - Retrieve mock invocation log
- `save_path` / `restore_path` - PATH isolation
- `create_file <path> [content]` - Create file with optional content
- `touch_file <path>` - Create empty file
- `create_symlink <target> <link>` - Create symbolic link

Custom zsh functions in `home/dot_local/share/zsh/functions/` should have corresponding tests in `tests/zsh/`.

Integration tests live in `tests/integration/` and use `tests/test_helper/integration_helper.bash`. These test actual system state (installed tools, env vars) rather than isolated function behavior.

## Code Conventions

**Section Headers:** Config files use `# === SECTION NAME ===` (ALL CAPS, `&` for compounds)

**Shell Style:** Follow Google Shell Style Guide (see `notes/guides/bash-styleguide.md`):

- 2-space indent, no tabs
- `[[ ]]` over `[ ]` for tests
- `$(command)` over backticks
- Declare function-local variables with `local`

**Sync Tags:** Cross-file dependencies use `# SYNC(<id>)` comments. Grep for the tag to find all coupled files (e.g., `grep -r "SYNC(theme)"`). Example: `SYNC(theme)` links these files — all must stay in sync when changing the color scheme:

- `ghostty/config` (and `ghostty/themes/<theme>` as the color anchor)
- `tmux/tmux.conf`
- `btop/modify_btop.conf` (chezmoi `modify_` script)
- `lazygit/config.yml`
- `yazi/theme.toml`
- `bat/config`
- `git/config.tmpl` (delta `syntax-theme`)

**Commit Messages:** Conventional Commits (`feat:`, `fix:`, `refactor:`, `chore:`, `docs:`)

## References

- [chezmoi Reference Manual](https://www.chezmoi.io/reference/) — key concepts, source state attributes, target types, application order, configuration, special files/directories, commands, templates, functions
- [chezmoi Command Overview](https://www.chezmoi.io/user-guide/command-overview/) — usage guide for chezmoi commands

## Notes

- This repo does not use git worktrees — chezmoi manages source-to-target mapping directly
- `.chezmoiroot` sets `home/` as the source root — all chezmoi-managed files live under `home/`, not the repo root
- Claude Code skills live in `home/dot_claude/skills/`
- Hook deps are typecheck-only and float — run `bun i` in `home/dot_claude/hooks/` when
  editing hooks; the lockfile is gitignored. Deployed hooks import only Node builtins and
  need no `node_modules`, so `package.json`/`tsconfig.json` are withheld from the target and
  there is no install script. If a hook ever gains a runtime dependency this inverts:
  restore the lockfile and an install script.
- Two CLAUDE.md files: `.claude/CLAUDE.md` (this file — project-level guidance about this repo) vs. `home/dot_claude/CLAUDE.md` (deploys to `~/.claude/CLAUDE.md` — global Claude Code agent behavior). Don't confuse them.
