#!/usr/bin/env bash

# macOS system configuration.
# Reference: https://macos-defaults.com

# === HOSTNAME ===

set_hostname() {
  local hostname="${1:-}"

  if [[ -z "$hostname" ]]; then
    read -rp "Enter hostname: " hostname
  fi

  if [[ -z "$hostname" ]]; then
    printf "Error: hostname cannot be empty\n" >&2
    return 1
  fi

  printf "Setting hostname to '%s'...\n" "$hostname"
  sudo scutil --set ComputerName "$hostname"
  sudo scutil --set LocalHostName "$hostname"
  sudo scutil --set HostName "$hostname"

  printf "  ComputerName:  %s\n" "$(scutil --get ComputerName)"
  printf "  LocalHostName: %s\n" "$(scutil --get LocalHostName)"
  printf "  HostName:      %s\n" "$(scutil --get HostName)"
}

# === SYSTEM DEFAULTS ===

set_defaults() {
  printf "Applying system defaults...\n"

  printf "  Show all file extensions\n"
  defaults write NSGlobalDomain AppleShowAllExtensions -bool true

  printf "  Disable press-and-hold for keys (enable key repeat)\n"
  defaults write NSGlobalDomain ApplePressAndHoldEnabled -bool false

  printf "  Hide hidden files (Cmd+Shift+. to toggle)\n"
  defaults write com.apple.Finder AppleShowAllFiles -bool false

  printf "  Disable Finder animations\n"
  defaults write com.apple.finder DisableAllAnimations -bool true

  printf "  Show path bar in Finder\n"
  defaults write com.apple.finder ShowPathbar -bool true

  printf "  Show status bar in Finder\n"
  defaults write com.apple.finder ShowStatusBar -bool true

  printf "  Auto-hide Dock with no delay or animation\n"
  defaults write com.apple.dock autohide -bool true
  defaults write com.apple.dock autohide-delay -float 0
  defaults write com.apple.dock autohide-time-modifier -float 0

  printf "  Enable tap to click on trackpad\n"
  defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true

  printf "  Enable Safari debug menu\n"
  defaults write com.apple.Safari IncludeInternalDebugMenu -bool true

  killall Finder Dock Safari &>/dev/null || true

  printf "Done. Trackpad changes may require logout.\n"
}

# === MAIN ===

main() {
  case "${1:-}" in
    hostname) set_hostname "${2:-}" ;;
    defaults) set_defaults ;;
    all)
      set_hostname "${2:-}"
      set_defaults
      ;;
    *)
      printf "Usage: %s <command>\n\n" "${0##*/}"
      printf "Commands:\n"
      printf "  hostname [name]  Set ComputerName, LocalHostName, HostName\n"
      printf "  defaults         Apply Finder, Dock, and global preferences\n"
      printf "  all [hostname]   Run everything\n"
      ;;
  esac
}

main "$@"
