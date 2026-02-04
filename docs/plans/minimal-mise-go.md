# Minimal Mise Migration: Go

**Status:** Implemented
**Type:** Implementation
**Created:** 2026-02-04
**Parent:** [homebrew-to-mise-migration.md](homebrew-to-mise-migration.md)
**Scope:** Migrate Go runtime from Homebrew to mise. Simplest migration yet — no version manager to replace, no backend tools, no special env vars.

---

## Scope

Migrate Go from Homebrew formula to mise core language management. Leverages all infrastructure from Phase 1 (uv + Python) and Phase 2 (Node.js): mise binary, install script, config template, data file, zim-mise shell integration, shims in `.zprofile`, and `sup` upgrade block.

### What Moves to Mise

| Tool | From             | To              | Backend |
| ---- | ---------------- | --------------- | ------- |
| `go` | Homebrew formula | `go = "latest"` | core    |

### Key Decisions

| Decision              | Choice                    | Rationale                                                                         |
| --------------------- | ------------------------- | --------------------------------------------------------------------------------- |
| Go version            | `latest`                  | Matches Homebrew behavior; Go has strong backward compatibility                   |
| GOPATH                | Keep as-is in `.zshenv`   | Mise sets `GOROOT` internally; `GOPATH` is user-controlled, already XDG-compliant |
| `$GOPATH/bin` in PATH | Keep as-is in `.zprofile` | Needed for `go install`'d binaries; independent of how Go is installed            |
| `.go-version` support | Enable                    | Add to `idiomatic_version_file_enable_tools` for per-project pinning              |
| Go-specific mise vars | None needed               | No `MISE_GO_*` env vars required; mise's Go plugin is straightforward             |
| Brew cleanup          | Manual post-apply         | Same pattern as Phase 1 and 2                                                     |

---

## Files to Modify (3)

### 1. `home/.chezmoidata/mise-tools.toml` — add Go to languages

Add `go` to the languages array:

```toml
[mise]
languages = [
  { name = "python", version = "latest" },
  { name = "node", version = "22" },       # Jod LTS — EOL April 2027
  { name = "bun", version = "latest" },
  { name = "go", version = "latest" },
]
```

### 2. `home/dot_config/mise/config.toml.tmpl` — add Go to idiomatic version files

Add `"go"` to the `idiomatic_version_file_enable_tools` setting:

```toml
idiomatic_version_file_enable_tools = ["python", "node", "go"]
```

Enables `.go-version` file support — mise will auto-switch Go versions when entering directories with this file.

### 3. `home/.chezmoidata/packages.toml` — remove `[devtools.go]` section

Remove the entire section:

```toml
# BEFORE:
[devtools.go]
formulae = ["go"]

# AFTER: Section removed entirely.
```

---

## Files NOT Modified

| File                                            | Reason                                                  |
| ----------------------------------------------- | ------------------------------------------------------- |
| `dot_zshenv`                                    | `GOPATH` stays — mise respects it                       |
| `dot_config/zsh/dot_zprofile`                   | `$GOPATH/bin` in PATH stays for `go install`'d binaries |
| `run_onchange_after_install-mise-tools.sh.tmpl` | No Go-specific env vars needed; hash trigger auto-fires |
| `conf.d/40-mise.zsh`                            | No Go-specific mise env vars                            |
| `dot_local/share/zsh/functions/sup.zsh`         | `mise upgrade` already handles all mise tools           |
| `dot_config/zsh/dot_zimrc`                      | zim-mise already present from Phase 1                   |
| `.chezmoiremove.tmpl`                           | No files to remove from target                          |

---

## Doc Findings

### GOPATH vs GOROOT

Mise manages `GOROOT` internally (points to its install directory). `GOPATH` is a user setting for workspace/module cache — mise does not touch it. The existing `GOPATH="${XDG_DATA_HOME}/go"` in `.zshenv` works unchanged.

### `$GOPATH/bin` remains in PATH

Binaries from `go install` land in `$GOPATH/bin`. This PATH entry in `.zprofile` is independent of whether Go itself comes from Homebrew or mise. Keep it.

### No MISE*GO*\* env vars

Unlike Node.js (`MISE_NODE_COREPACK`), Go has no special mise environment variables. The mise Go plugin downloads prebuilt binaries from the official Go download page — no configuration needed.

### `.go-version` support

Adding `"go"` to `idiomatic_version_file_enable_tools` enables per-project Go version pinning. Mise searches parent directories by default (no flag needed). The Powerlevel10k theme is already configured to detect `.go-version` as a project marker and show `go_version` in the prompt.

---

## Post-Apply Checklist

After `chezmoi apply` completes:

1. **Verify mise Go works:** `mise exec -- go version`
2. **Verify GOPATH:** `go env GOPATH` should show `~/.local/share/go`
3. **Verify GOROOT:** `go env GOROOT` should show mise install path
4. **Uninstall Homebrew Go (if not already done):**

   ```bash
   brew uninstall go
   brew autoremove && brew cleanup --prune=all
   ```

5. **Reload shell:** `exec zsh`
6. **Verify PATH:** `which go` should show mise path

---

## Verification

After post-apply checklist:

```bash
# 1. Verify mise installed
mise --version

# 2. Verify tools installed
mise list                    # Should show go alongside python, node, bun, uv, etc.

# 3. Verify Go works
go version
which go                     # Should show mise path

# 4. Verify Go env
go env GOPATH                # Should show ~/.local/share/go
go env GOROOT                # Should show mise install path

# 5. Verify go install works
go install golang.org/x/tools/cmd/goimports@latest
which goimports              # Should show $GOPATH/bin/goimports

# 6. Verify .go-version support
echo "1.22" > /tmp/.go-version
cd /tmp && go version        # Should auto-install and use Go 1.22.x
rm /tmp/.go-version

# 7. Verify shims (non-interactive)
zsh -c 'which go'            # Should show mise shims path

# 8. Verify Go removed from Homebrew
brew list go 2>/dev/null && echo "FAIL: go still in Homebrew" || echo "OK"

# 9. Run dotfiles tests
./tests/run_tests.bash
```

---

## Rollback

If something breaks after migration:

```bash
# 1. Revert chezmoi source
cd ~/.local/share/chezmoi
git checkout main
chezmoi apply

# 2. Reinstall Homebrew Go
brew install go

# 3. Reload shell
exec zsh

# 4. Verify Homebrew Go works
go version
which go                     # Should show Homebrew path
```

Note: Mise and its other tools (python, node, bun, uv) are unaffected — only the Go change is reverted.

---

## References

- [Mise Go](https://mise.jdx.dev/lang/go.html)
- [Mise Settings](https://mise.jdx.dev/configuration/settings.html)
- [Mise Idiomatic Version Files](https://mise.jdx.dev/configuration/settings.html#idiomatic_version_file_enable_tools)
- [Parent Plan](homebrew-to-mise-migration.md)
- [Phase 1: uv + Python](minimal-mise-uv-python.md)
- [Phase 2: Node.js](minimal-mise-node.md)
