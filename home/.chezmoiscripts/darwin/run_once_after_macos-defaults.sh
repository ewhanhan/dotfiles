#!/bin/bash
set -euo pipefail

main() {
  echo "Configuring macOS defaults..."

  # Keyboard settings
  # Disable accent menu, enable key repeat
  defaults write -g ApplePressAndHoldEnabled -bool false
  # Delay before repeat starts (default: 25, lower=faster)
  defaults write -g InitialKeyRepeat -int 15
  # Repeat rate (default: 6, lower=faster)
  defaults write -g KeyRepeat -int 2

  # Finder settings
  # Show path breadcrumbs at bottom
  defaults write com.apple.finder ShowPathbar -bool true
  # Show full POSIX path in title bar
  defaults write com.apple.finder _FXShowPosixPathInTitle -bool true

  # Dock settings
  # Auto-hide Dock to reclaim screen space
  defaults write com.apple.dock autohide -bool true
  # Group windows by app in Mission Control
  defaults write com.apple.dock expose-group-apps -bool true

  # Spaces settings
  # Spaces span all displays (not independent)
  defaults write com.apple.spaces spans-displays -bool true

  # Window settings
  # Ctrl+Cmd+drag moves windows from anywhere
  defaults write -g NSWindowShouldDragOnGesture -bool true
  # Disable open/close animations for speed
  defaults write -g NSAutomaticWindowAnimationsEnabled -bool false

  # Apply changes
  killall Dock Finder || true

  echo "macOS defaults configured successfully!"
}

main "$@"
