#!/bin/zsh
# Builds mic-fixer, installs it to ~/.local/bin and starts it (also at every login).
# Usage: ./install.sh            install or update
#        ./install.sh uninstall  remove it
set -euo pipefail
cd "$(dirname "$0")"

BIN="$HOME/.local/bin/mic-fixer"

if [[ "${1:-}" == "uninstall" ]]; then
  if [[ -x "$BIN" ]]; then
    "$BIN" uninstall
  else
    launchctl bootout "gui/$(id -u)/com.local.mic-fixer" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/com.local.mic-fixer.plist"
  fi
  rm -f "$BIN"
  echo "Uninstalled."
  exit 0
fi

if ! command -v swift >/dev/null; then
  echo "Swift not found. Install the Xcode Command Line Tools: xcode-select --install" >&2
  exit 1
fi

swift build -c release
mkdir -p "$(dirname "$BIN")"
# Stop any running copy (older versions have no `stop` command) so the new one starts.
launchctl bootout "gui/$(id -u)/com.local.mic-fixer" 2>/dev/null || true
install -m 755 .build/release/mic-fixer "$BIN"
"$BIN" start

if [[ ":$PATH:" != *":$HOME/.local/bin:"* ]]; then
  echo "Tip: add ~/.local/bin to your PATH to use the mic-fixer command."
fi
