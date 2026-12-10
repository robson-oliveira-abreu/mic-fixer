# Changelog

## 0.1.0 — 2026-12-10

- Menu bar icon showing the current input, with a pause toggle and a
  preferred-microphone picker.
- Preferred microphone setting (`mic-fixer prefer`), falling back to the
  built-in mic. Works on Macs without a built-in mic.
- CLI commands: `status`, `list`, `prefer`, `pause`, `resume`, `--version`.
- Swift package layout; Homebrew formula with `brew services` support.
- Quitting from the menu no longer makes launchd restart it immediately.
- Logs in English.
