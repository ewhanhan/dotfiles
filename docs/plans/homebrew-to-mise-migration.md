# Pre-Migration Check: Homebrew to Mise (with zimfw)

**Status:** Draft
**Type:** Audit
**Created:** 2026-01-28
**Scope:** Audit Homebrew installation and categorize packages before migrating to Mise

## Summary

This plan covers pre-migration checks for transitioning from Homebrew to Mise as the primary package/tool manager. It covers inventory export, package categorization, Mise compatibility verification, and zimfw integration setup for both macOS and Linux environments.

**Related:** `linux-portability-zsh.md` (zimfw integration)

## Research Sources

- [Mise Documentation](https://mise.jdx.dev/) — Official Mise documentation
- [Mise Registry](https://mise.jdx.dev/registry.html) — Available tools and plugins
- [zim-mise Module](https://github.com/joke/zim-mise) — zimfw integration for Mise
- [zimfw Manual Installation](https://github.com/zimfw/zimfw#manual-installation) — Official zimfw installation

---

## Phase 1: Inventory Homebrew Packages

### Step 1.1: Export Package Lists

Run these commands to capture current state:

```bash
# Top-level formulas (packages you explicitly installed)
brew leaves > ~/homebrew-leaves.txt

# All installed formulas (includes dependencies)
brew list --formula > ~/homebrew-formulas.txt

# Casks (GUI applications) - macOS only
brew list --cask > ~/homebrew-casks.txt 2>/dev/null || echo "No casks (Linux)"

# Taps (third-party repositories)
brew tap > ~/homebrew-taps.txt

# Services currently managed by brew
brew services list > ~/homebrew-services.txt 2>/dev/null || echo "No services"
```

### Step 1.2: Get Package Details

```bash
# Version info for all packages
brew info --json=v2 --installed > ~/homebrew-info.json

# Human-readable summary
brew list --versions > ~/homebrew-versions.txt
```

### Step 1.3: Create Rollback Backup

```bash
# Full Brewfile backup for rollback
brew bundle dump --file=~/Brewfile.backup
```

---

## Phase 2: Categorize Packages

Use this decision tree to categorize each package in `homebrew-leaves.txt`.

### Category A: Migrate to Mise

Mise handles these well. Add to `~/.config/mise/config.toml`.

| Type             | Examples                                      | Mise Syntax                     |
| ---------------- | --------------------------------------------- | ------------------------------- |
| Languages        | node, python, ruby, go, rust, java, deno, bun | `node = "lts"`                  |
| CLI dev tools    | ripgrep, fd, fzf, bat, eza, delta, jq, yq     | `ripgrep = "latest"`            |
| Build tools      | cmake, just, make (GNU)                       | `cmake = "latest"`              |
| Infra tools      | terraform, packer, aws-cli, kubectl           | `terraform = "latest"`          |
| Version managers | nvm, pyenv, rbenv, rustup                     | **Remove** (Mise replaces them) |

### Category B: Keep in Homebrew

Mise cannot or should not manage these:

| Type             | Examples                                   | Reason                   |
| ---------------- | ------------------------------------------ | ------------------------ |
| GUI apps (Casks) | docker, visual-studio-code, slack, firefox | Not binaries             |
| System libraries | openssl, libpq, readline, zlib             | Compilation dependencies |
| Services         | postgresql, redis, mysql, nginx            | Need `brew services`     |
| Drivers          | libusb, hidapi                             | System-level             |
| Fonts            | font-fira-code, font-jetbrains-mono        | macOS system fonts       |

### Category C: Evaluate Case-by-Case

| Package    | Question to Ask                              |
| ---------- | -------------------------------------------- |
| git        | Use system git or need latest features?      |
| curl, wget | System version sufficient?                   |
| tmux       | Mise has it, but check version compatibility |
| neovim     | Mise has it; check plugin compatibility      |
| docker     | CLI vs Docker Desktop?                       |

---

## Phase 3: Check Mise Compatibility

### Step 3.1: Verify Tool Availability

For each package in Category A, verify Mise support:

```bash
# Check if tool exists in Mise registry
mise registry | grep -w "^<tool>"

# Check available versions
mise ls-remote <tool>

# Add to global config (installs + activates)
mise use -g <tool>@latest
mise which <tool>
```

> **Note:** Use `mise use -g` instead of `mise install`. The `use` command both installs the tool AND adds it to `~/.config/mise/config.toml`. Running `mise install` alone won't activate the tool in your PATH.

### Step 3.2: Identify Gaps

Create a list of packages with no Mise equivalent:

```bash
# For each package in homebrew-leaves.txt
while read -r pkg; do
  if ! mise registry 2>/dev/null | grep -qw "^${pkg}"; then
    echo "NO MISE: $pkg"
  fi
done < ~/homebrew-leaves.txt
```

### Step 3.3: Fallback Options for Gaps

| Backend | Syntax                       | Use Case         | Prerequisite                  |
| ------- | ---------------------------- | ---------------- | ----------------------------- |
| `ubi`   | `"ubi:user/repo" = "latest"` | GitHub releases  | None                          |
| `cargo` | `"cargo:crate" = "latest"`   | Rust packages    | Rust (`mise use -g rust`)     |
| `npm`   | `"npm:package" = "latest"`   | Node packages    | Node (`mise use -g node`)     |
| `go`    | `"go:module" = "latest"`     | Go packages      | Go (`mise use -g go`)         |
| `pipx`  | `"pipx:package" = "latest"`  | Python CLI tools | Python (`mise use -g python`) |

---

## Phase 4: zimfw Integration

### Step 4.1: Install zimfw (if not already)

```bash
curl -fsSL https://raw.githubusercontent.com/zimfw/install/master/install.zsh | zsh
```

### Step 4.2: Add zim-mise Module

Edit `~/.zimrc` and add **early** (before other modules):

```zsh
# Initialize Mise before other plugins
zmodule joke/zim-mise

# Then your other modules
zmodule zsh-users/zsh-autosuggestions
zmodule zsh-users/zsh-syntax-highlighting
# ...
```

Install the module:

```bash
zimfw install
```

### Step 4.3: Verify Integration

```bash
# Restart shell, then check
which node        # Should show ~/.local/share/mise/shims/node
mise doctor       # Check for issues
echo $PATH        # Verify mise shims are early in PATH
```

---

## Phase 5: Pre-Migration Checklist

### Environment Ready

- [ ] Mise installed: `mise --version`
- [ ] zimfw installed: `zimfw version`
- [ ] zim-mise module added to `.zimrc`
- [ ] PATH includes Mise shims: `echo $PATH | grep mise`

### Package Lists Complete

- [ ] `~/homebrew-leaves.txt` exported
- [ ] `~/homebrew-casks.txt` exported (macOS)
- [ ] `~/homebrew-services.txt` exported
- [ ] `~/Brewfile.backup` created

### Categorization Done

- [ ] Category A list finalized (migrate to Mise)
- [ ] Category B list finalized (keep in Homebrew)
- [ ] Category C decisions made
- [ ] Gaps identified with fallback plan

### Mise Config Prepared

- [ ] Draft `~/.config/mise/config.toml` created
- [ ] Tested `mise install` on draft config
- [ ] All tools verified with `mise which <tool>`

---

## Phase 6: Summary Report Template

After completing the check, document findings:

```
=== Homebrew to Mise Pre-Migration Report ===

Date: YYYY-MM-DD
Platform: macOS / Linux

Total Homebrew packages: XX
├── Migrate to Mise:     XX (Category A)
├── Keep in Homebrew:    XX (Category B)
├── Evaluated:           XX (Category C)
└── No Mise equivalent:  XX (need fallback)

zimfw Integration: Ready / Not Ready
Mise Config Draft: Created / Pending

Blockers:
- [List any issues found]

Next Steps:
1. Resolve any remaining Category C decisions
2. Test Mise config in a clean shell
3. Proceed with migration
```

---

## Quick Reference: Common Migrations

> **Important:** Verify each tool with `mise registry | grep <tool>` before use. Some tools (e.g., `ripgrep`, `yq`, `starship`) may not be in the registry and require explicit backends like `ubi:` or `cargo:`.

| Homebrew      | Mise Config            |
| ------------- | ---------------------- |
| `node`        | `node = "lts"`         |
| `python@3.12` | `python = "3.12"`      |
| `go`          | `go = "latest"`        |
| `rust`        | `rust = "latest"`      |
| `ruby`        | `ruby = "latest"`      |
| `ripgrep`     | `ripgrep = "latest"`   |
| `fd`          | `fd = "latest"`        |
| `fzf`         | `fzf = "latest"`       |
| `bat`         | `bat = "latest"`       |
| `eza`         | `eza = "latest"`       |
| `jq`          | `jq = "latest"`        |
| `yq`          | `yq = "latest"`        |
| `terraform`   | `terraform = "latest"` |
| `kubectl`     | `kubectl = "latest"`   |
| `awscli`      | `aws-cli = "latest"`   |
| `neovim`      | `neovim = "latest"`    |
| `tmux`        | `tmux = "latest"`      |
| `lazygit`     | `lazygit = "latest"`   |
| `gh`          | `gh = "latest"`        |
| `starship`    | `starship = "latest"`  |
| `delta`       | `delta = "latest"`     |
| `deno`        | `deno = "latest"`      |
| `bun`         | `bun = "latest"`       |

---

## Implementation Checklist

- [ ] Export all Homebrew package lists
- [ ] Create Brewfile backup
- [ ] Categorize all packages (A/B/C)
- [ ] Check Mise registry for Category A packages
- [ ] Identify and document gaps
- [ ] Install zimfw (if not present)
- [ ] Add zim-mise module to `.zimrc`
- [ ] Run `zimfw install`
- [ ] Create draft `config.toml` with Category A packages
- [ ] Test `mise install` on draft config
- [ ] Verify tool paths with `mise which`
- [ ] Run `mise doctor` to check for issues
- [ ] Document findings in summary report
- [ ] Proceed with migration (separate plan)
