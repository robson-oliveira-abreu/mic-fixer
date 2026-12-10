#!/bin/zsh
# Builds mic-fixer and installs it as a LaunchAgent that starts at login.
# Usage: ./install.sh            install or update
#        ./install.sh uninstall  remove it
set -euo pipefail
cd "$(dirname "$0")"

LABEL="com.local.mic-fixer"
BIN="$HOME/.local/bin/mic-fixer"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG="$HOME/Library/Logs/mic-fixer.log"
DOMAIN="gui/$(id -u)"

if [[ "${1:-}" == "uninstall" ]]; then
  launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
  rm -f "$PLIST" "$BIN"
  echo "Uninstalled."
  exit 0
fi

if ! command -v swift >/dev/null; then
  echo "Swift not found. Install the Xcode Command Line Tools: xcode-select --install" >&2
  exit 1
fi

swift build -c release
mkdir -p "$(dirname "$BIN")" "$HOME/Library/LaunchAgents" "$(dirname "$LOG")"
install -m 755 .build/release/mic-fixer "$BIN"

# KeepAlive restarts it after a crash, but "Quit" from the menu keeps it stopped until next login.
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key><array><string>$BIN</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>ProcessType</key><string>Interactive</string>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict>
</plist>
EOF

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
launchctl bootstrap "$DOMAIN" "$PLIST"
echo "Installed. Log: $LOG"
