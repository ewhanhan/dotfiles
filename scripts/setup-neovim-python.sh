#!/bin/bash

# Setup script for Neovim Python environment using uv
# This creates a dedicated Python environment with the neovim module
# for use with Neovim's Python provider.

set -e # Exit on any error

NVIM_PYTHON_ENV="$HOME/.config/nvim-python"

echo "🐍 Setting up Neovim Python environment with uv..."

# Check if uv is available
if ! command -v uv &>/dev/null; then
  echo "❌ Error: uv is not installed. Please install it first:"
  echo "   brew install uv"
  exit 1
fi

# Create the dedicated Python environment
echo "📦 Creating Python environment at $NVIM_PYTHON_ENV..."
uv venv "$NVIM_PYTHON_ENV"

# Install the neovim module
echo "🔧 Installing neovim module..."
uv pip install --python "$NVIM_PYTHON_ENV/bin/python" neovim

# Verify the installation
echo "✅ Verifying installation..."
if "$NVIM_PYTHON_ENV/bin/python" -c "import neovim, pynvim; print('✓ neovim module:', neovim.__version__); print('✓ pynvim module:', pynvim.__version__)" 2>/dev/null; then
  echo "🎉 Neovim Python environment setup complete!"
  echo ""
  echo "Environment location: $NVIM_PYTHON_ENV"
  echo "Python executable: $NVIM_PYTHON_ENV/bin/python"
  echo ""
  echo "💡 To verify in Neovim, run: :checkhealth provider.python"
else
  echo "❌ Error: Failed to verify neovim module installation"
  exit 1
fi

