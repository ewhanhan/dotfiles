# === MISE ===
# Environment variables for mise tool manager.
# These must be set before `mise install` runs.

# === NODE ===
# Install corepack shims (yarn, pnpm) after node install.
# Corepack ships with Node 14.19–24.x. When LTS moves past 24,
# switch to a postinstall hook: npm install -g corepack
export MISE_NODE_COREPACK=1
