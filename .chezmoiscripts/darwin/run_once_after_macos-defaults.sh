#!/bin/bash
set -euo pipefail

echo "Configuring macOS defaults..."

# Keyboard settings
defaults write -g ApplePressAndHoldEnabled -bool false
defaults write -g InitialKeyRepeat -int 15
defaults write -g KeyRepeat -int 2

# Finder settings
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder _FXShowPosixPathInTitle -bool true

# Dock settings
defaults write com.apple.dock autohide -bool true

# Apply changes
killall Dock Finder || true

echo "macOS defaults configured successfully!"
