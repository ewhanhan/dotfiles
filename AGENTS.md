# AGENTS.md

## Project Overview

dotfiles repository using **chezmoi** for configuration management. `.chezmoiroot` sets `home/` as the source root — all chezmoi-managed files live under `home/`, not the repo root. Template variables are defined in `home/.chezmoi.toml.tmpl`; find a variable's consumers with `rg '\.<name>' home`.

## Architecture

**Terminal Stack:** Ghostty → Tmux → Neovim (unified `Ctrl+h/j/k/l` navigation via smart-splits)

**Tmux plugins:** TPM installs them to `~/.config/tmux/plugins/<plugin>/` — check actual source before claiming what a plugin does.

**Zsh:** config lives in `home/dot_config/zsh/` (`ZDOTDIR`); the `# ===` sections of `dot_zshrc` give the load order.

**Data Pipeline:** Data in `.chezmoidata/*.toml` → consumed by `.tmpl` templates → `chezmoi apply` → `run_onchange_*` scripts react to content changes:

- `packages.toml` → `run_onchange_before_install-packages.sh.tmpl` (Homebrew, macOS and Linux)
- `mise.toml` (language → fragment map) + `dot_config/mise/conf.d/*.toml` → `run_onchange_after_10-install-mise-tools.sh.tmpl` (mise runtimes)
- `claude.toml` → `run_onchange_after_update-claude-settings.sh.tmpl` (jq merge into `~/.claude/settings.json`)

`run_onchange_` scripts re-run when their rendered content changes (chezmoi records a hash of each run). A script that depends on a file without rendering its content embeds `{{ include "file" | sha256sum }}` in a comment, so editing that file changes the script. `run_onchange_before_install-packages.sh.tmpl` renders its package lists directly and needs no hash comment.

**Machine Types:** `.ephemeral` marks a machine that is thrown away after use; `.personal` separates personal from work Macs. `.chezmoi.toml.tmpl` detects `.ephemeral` before any prompt, and `.chezmoidata/machine.toml` holds the default for machines that have not run `chezmoi init` since the flag was added. An ephemeral machine gets its tools from `dot_config/mise/conf.d/05-ephemeral.toml` (`run_onchange_before_install-ephemeral-tools.sh.tmpl`) and no Homebrew. When you add a config, script or external, decide whether it belongs there: `.chezmoiignore.tmpl` lists the files and scripts that each kind skips, and `.chezmoiexternal.toml.tmpl` the externals that each kind gets.

**First Apply:** Tools installed by a `before_` script are not on chezmoi's own `PATH` during that same apply. `.chezmoitemplates/tool-dirs` lists where they are: an `after_` script that needs one appends that list to `PATH`, and a template looks one up with `findExecutable` as well as `lookPath` (see `dot_config/git/config.tmpl`).

**Optional Tools:** chezmoi records a script that exits 0 as done until its content changes. So a script for an optional tool must not check for the tool and exit; wrap the script in that lookup instead (see `run_onchange_after_install-yazi-packages.sh.tmpl`). It then renders empty and doesn't run while the tool is missing, and runs on the first apply after the tool arrives.

**External Repos:** Nvim config (`ewhanhan/nvim.git`) and TPM are managed as separate git repos via `.chezmoiexternal.toml.tmpl` — not stored in this repo.

**Tool Management:** mise handles language runtimes; Homebrew handles CLI tools and system packages. Ephemeral machines have no Homebrew, so mise handles both.

## Script Creation

Boilerplate templates live in `boilerplate/bash-boilerplate/`. New scripts should start from `bash-simple` (simple utility, no option parsing), `bash-simple-plus` (option parsing, debug, or errors), or `bash-subcommands`.

**Shebang:** Use `#!/bin/bash` for all scripts (per Google Shell Style Guide). The boilerplate uses `#!/usr/bin/env bash` — change it when copying. This ensures scripts run against the system bash for POSIX compatibility rather than silently depending on Homebrew's bash 5.x.

**Python hooks:** A Claude Code hook that mostly processes JSON may use `#!/usr/bin/env python3` instead, as the ones in `home/dot_claude/hooks/*/` do. Use only the standard library and support Python 3.9, the `/usr/bin/python3` on macOS. uv runs the linters and tests, never the hook. The exceptions are `lint-python`, which needs ruff, ty and shfmt, and `lint-js`, which needs oxlint and shfmt: they are uv scripts that need Python 3.12, and a `.py.lock` file next to each pins its packages. Each hook has its own `pyproject.toml` and `uv.lock`; keep the lint rules the same in all of them. Those of `lint-python` are in its `ruff.toml` and `ty.toml`, because it applies them to every project, and `lint-js` uses the same files.

**Workflow:** Copy the chosen boilerplate file to the target location with the correct name, then adapt it — strip verbose inline comments and ASCII art, keep the structural patterns (strict mode, `_main()`, `###` section headers), and fill in the actual logic.

**Node CLIs:** `boilerplate/vp/cli/` is a Vite+ CLI project template. Start one with `vp create github:ewhanhan/dotfiles/boilerplate/vp/cli`; its README covers renaming and its layers. `vp create` copies the pushed template, so local edits reach it only after a push.

## Development Commands

```bash
# Testing: every option and requirement is in the header of tests/run_tests.bash
./tests/run_tests.bash                     # Unit tests (unit/); integration/ needs --integration or --all
./tests/run_tests.bash unit/zsh/cpwd.bats  # One file or directory, relative to tests/
./tests/run_container_test.bash            # Real installs in bare containers (needs Docker)

# Linting & Formatting
shellcheck --shell=bash <script>    # Lint shell scripts
shfmt -i 2 -ci -bn -w <script>      # Format shell (2-space indent)
stylua <lua-file>                   # Format Lua
tombi format <toml-file>            # Format TOML

# Python hooks: <hook> is lint-js, lint-python, lint-shell, validate-agent-prompt or validate-workflow-prompts
uv run --directory home/dot_claude/hooks/<hook> --locked ruff check
uv run --directory home/dot_claude/hooks/<hook> --locked ruff format
uv run --directory home/dot_claude/hooks/<hook> --locked ty check   # lint-python and lint-js: add --extra-search-path .
                                                                    # lint-js: also add --config-file ../lint-python/ty.toml
uv run --directory home/dot_claude/hooks/<hook> --locked pytest

# After changing the packages at the top of <hook>.py: lint-js or lint-python
uv lock --script home/dot_claude/hooks/<hook>/<hook>.py

# Before and after changing the rules of lint-js: what would it have found in the past? For files.jsonc, add --files
(cd home/dot_claude/hooks/lint-js && "$(uv python find --script lint-js.py)" replay.py --show no-undef)

# Find changes to the hook format: in every hook, update the Agent SDK types, then run ty check
uv lock --directory home/dot_claude/hooks/<hook> --upgrade-package claude-agent-sdk
```

## Testing Patterns

Tests use Bats, except that a Python hook has pytest tests in its own folder (`home/dot_claude/hooks/<hook>/tests/`). Shared helpers live in `tests/test_helper/<library>/load.bash`; a test file loads one by name in `setup` (`bats_load_library common`, always first). Each helper has a `# Usage:` line — list them with `grep -n '# Usage' tests/test_helper/*/load.bash` rather than keeping a copy here. Tests in `tests/unit/` are hermetic and sit in a folder named after the source they cover; a missing tool fails them (`require_commands`) rather than skipping, because a skipped test counts as a pass. Files a test needs, such as mock tools, go in `tests/fixtures/<test>/`.

When you add a zsh function to `home/dot_local/share/zsh/functions/`, add a test for it in `tests/unit/zsh/`, named after the function (`cpwd.zsh` → `cpwd.bats`). Not every existing function has one.

`tests/unit/home/fresh-install.bats` rehearses a first install on an empty permanent machine, as Linux and as macOS. Run it after changing anything in `.chezmoiscripts/`, `.chezmoidata/` or `.chezmoitemplates/`.

Integration tests live in `tests/integration/` and use the `shell-env` library. These test actual system state (installed tools, env vars) rather than isolated function behavior.

## Code Conventions

**Section Headers:** Config files use `# === SECTION NAME ===` (ALL CAPS, `&` for compounds)

**Shell Style:** Follow Google Shell Style Guide (see `notes/guides/bash-styleguide.md`):

- `[[ ]]` over `[ ]` for tests
- Declare function-local variables with `local`

**Sync Tags:** Cross-file dependencies use `# SYNC(<id>)` comments. Grep for the tag to find all coupled files (e.g., `grep -r "SYNC(theme)"`). Example: `SYNC(theme)` links every themed config — all must stay in sync when changing the color scheme.

**Commit Messages:** Conventional Commits

## Notes

- This repo does not use git worktrees — chezmoi manages source-to-target mapping directly
- Chezmoi manages only `frontend-system-design` in `home/dot_claude/skills/`. Edit estack skills in `ewhanhan/estack`, not their installed symlinks. See [Agent skills](README.md#agent-skills) for setup.
- The shell lint hook (`home/dot_claude/hooks/lint-shell/`) checks Bash commands and edited shell scripts in every project. It applies this repo's shell style to those scripts and ignores a project's own `.shellcheckrc`.
- The Python lint hook (`home/dot_claude/hooks/lint-python/`) denies a Bash command when ruff finds a likely bug in its inline Python, and reports what ruff and ty find in changed files. A denied command costs a retry, so keep the rules in `inline.toml` few; `ruff.toml` and `ty.toml` have the rules for files. `inline.toml` selects whole categories, so an update of ruff can add rules to it. The hook ignores a project's own ruff and ty settings, but uses that project's Python version, and for files also its packages. It works before the user can refuse a command, so it must never run a project's programs or build its packages. It learns which files a command changed from `bashEditDiffEnabled` in `claude.toml`.
- The JavaScript lint hook (`home/dot_claude/hooks/lint-js/`) denies a Bash command when oxlint finds a likely bug in the code that it gives to node, or that it writes to a `.js`, `.mjs` or `.cjs` file from a heredoc. It also reports the problems that a batch of Edit and Write calls adds to JavaScript and TypeScript files, but not those that a command adds to files. A denied command costs a retry, so keep the rules in `inline.jsonc` few; `files.jsonc` has the rules for files. Measure a change to either with `replay.py`.
- Project guidance vs. global guidance: `AGENTS.md` (this file) holds project-level guidance about this repo, and `.claude/CLAUDE.md` only imports it so Claude Code loads it. `home/dot_claude/CLAUDE.md` deploys to `~/.claude/CLAUDE.md` and holds global Claude Code agent behavior. Don't confuse them.
