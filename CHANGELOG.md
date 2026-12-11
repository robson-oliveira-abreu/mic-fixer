# Changelog

## 0.2.0 — 2026-12-11

- `mic-fixer start` / `stop`: start it in the background without
  `brew services`. Starting also turns on Launch at Login.
- **Launch at Login** toggle in the menu, and `mic-fixer login on|off`.
- `mic-fixer uninstall` removes the login item.
- **Input** menu item lists all mics to switch to; picking a Bluetooth mic
  turns Keep Mac Microphone off.
- Paused icon is a dimmed outlined mic instead of a slashed (muted-looking) one.
- Homebrew formula no longer defines a `brew services` service.

## 0.1.0 — 2026-12-10

- Menu bar icon showing the current input, with a pause toggle and a
  preferred-microphone picker.
- Preferred microphone setting (`mic-fixer prefer`), falling back to the
  built-in mic. Works on Macs without a built-in mic.
- CLI commands: `status`, `list`, `prefer`, `pause`, `resume`, `--version`.
- Swift package layout; Homebrew formula with `brew services` support.
- Quitting from the menu no longer makes launchd restart it immediately.
- Logs in English.
