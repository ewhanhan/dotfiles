# === MISE ===
# Must run before Zim init: the completions module keys regeneration on the
# mtime of ${commands[tool]}, which must resolve to real binaries, not shims.
# Not joke/zim-mise: it caches `mise activate` output, which embeds a PATH
# snapshot, so .zprofile PATH changes don't take effect until mise upgrades.
(( $+commands[mise] )) && eval "$(mise activate zsh)"
