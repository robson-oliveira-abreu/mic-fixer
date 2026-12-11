# mic-fixer — Specification

## Problem

On macOS, when a Bluetooth headset connects, the system makes it the default
**input** device. Using the headset mic forces the Bluetooth link into the
hands-free profile (HFP), which drops output quality and volume.

## Goal

Keep a non-Bluetooth microphone (the built-in one by default) as the default
input while the Bluetooth headset stays the default **output**, so the headset
keeps high-quality (A2DP) playback.

## Target environment

- macOS 13 or later, Apple Silicon or Intel
- Swift 5.9+ toolchain (Xcode Command Line Tools); CoreAudio and AppKit
- Runs per user, no root required

## Functional requirements

### Core

| ID | Requirement |
|----|-------------|
| F1 | On startup, if the default input is a Bluetooth device, switch it to the target mic. |
| F2 | Listen for changes to the system default input device and re-apply F1. |
| F3 | Listen for changes to the device list (connect/disconnect) and re-apply F1. |
| F4 | Treat both Bluetooth Classic and Bluetooth LE transports as Bluetooth. |
| F5 | Target mic: the preferred mic if one is set and connected; otherwise the first built-in device with input streams. |
| F6 | Wait ~300 ms after an event before acting, since macOS may re-apply the BT input right after connecting. |
| F7 | Never change the default **output** device. |
| F8 | Leave non-Bluetooth inputs alone: only a Bluetooth input triggers a switch. |
| F9 | Log each switch and failure, and the startup state, with an ISO-8601 timestamp. Repeated identical warnings are logged once. |
| F10 | If no target mic exists, keep the Bluetooth input and log a warning. |

### Settings

Stored in the user defaults domain `com.local.mic-fixer`, shared by the
background process and the CLI.

| ID | Requirement |
|----|-------------|
| S1 | `paused` (bool): while true, no switching happens. |
| S2 | `preferredUID` / `preferredName`: the preferred mic, stored by CoreAudio device UID so it survives reconnects. Bluetooth devices can't be preferred. |
| S3 | CLI changes post a distributed notification so a running instance applies them immediately. |

### Menu bar (default mode)

| ID | Requirement |
|----|-------------|
| M1 | Show a template icon: `mic.fill` when active; outlined `mic`, dimmed, when paused (not a slashed mic, which reads as muted). No Dock icon. |
| M2 | Menu shows the current input, with a submenu of all input devices to switch to (picking a Bluetooth mic also pauses); a "Keep Mac Microphone" toggle (pause/resume); a "Preferred Microphone" submenu listing the built-in option plus connected non-Bluetooth, non-built-in inputs, with a disconnected preferred mic shown greyed out; and Quit. |
| M3 | The menu is rebuilt each time it opens. |
| M4 | Choosing a preferred mic also selects it as input right away, unless paused. |
| M5 | A "Launch at Login" toggle moves the agent plist in or out of ~/Library/LaunchAgents without stopping the running instance. |

### CLI

`mic-fixer [run] [--no-menu-bar]`, `start`, `stop`, `login on|off`, `uninstall`, `status`, `list`, `prefer <name|uid>`,
`prefer --clear`, `pause`, `resume`, `--version`, `--help`. `prefer` matches an
exact name or UID first, then a unique case-insensitive substring of the name.
Errors go to stderr with exit code 1.

### Background agent

| ID | Requirement |
|----|-------------|
| A1 | `start` writes the LaunchAgent plist (label `com.local.mic-fixer`) and loads it with `launchctl bootstrap`; if already running it does nothing. |
| A2 | The plist runs the executable by the path it was invoked with, without resolving symlinks, so Homebrew upgrades keep working. |
| A3 | Launch at Login on: plist in `~/Library/LaunchAgents`. Off: plist in `~/Library/Application Support/mic-fixer`, which launchd doesn't load at login. On by default at first `start`. |
| A4 | `stop` unloads the agent; `uninstall` also deletes both plists. Settings are kept. |
| A5 | `start` warns if the Homebrew service (`homebrew.mxcl.mic-fixer`) is also loaded. |

## Non-functional requirements

- **Idle cost:** event-driven (CoreAudio listeners), no polling.
- **Footprint:** no third-party dependencies.
- **Robustness:** CoreAudio errors are logged, never crash the process.
  launchd restarts it after a crash; a clean Quit keeps it stopped until next login.
- **Thread safety:** all CoreAudio and UI work runs on the main queue.

## Distribution

- **Homebrew:** formula in `robson-oliveira-abreu/homebrew-tap`, built from the
  tagged source with `swift build`. No `brew services` block: users run
  `mic-fixer start`.
- **Source:** `./install.sh` builds with `swift build -c release`, installs to
  `~/.local/bin/mic-fixer`, stops any running copy and runs `mic-fixer start`;
  `./install.sh uninstall` runs `mic-fixer uninstall` and deletes the binary.
- Log (both): `~/Library/Logs/mic-fixer.log`.
- **CI:** GitHub Actions builds every push to `main` and every pull request on macOS.
- **Releases:** semantic version tags `vX.Y.Z`; bump `appVersion` in
  `main.swift`, update `CHANGELOG.md`, tag, then update the formula's `url` and
  `sha256`.

## Acceptance criteria

1. Connecting a BT headset leaves the target mic selected in
   System Settings › Sound › Input within about 1 s, and the log has an
   `Input switched` line.
2. Audio played through the headset stays at full (A2DP) quality.
3. With "Keep Mac Microphone" off (or `mic-fixer pause`), the BT mic can be used.
4. With a preferred USB mic connected, BT input switches to it; unplugged, to the built-in mic.
5. Choosing a non-BT mic in System Settings is kept.
6. Quit from the menu stops it until next login or `mic-fixer start`; a crash is restarted.
7. With Launch at Login off, it does not start at login; `mic-fixer start` still works.
8. Uninstalling (either method) leaves no agent or binary behind.

## Out of scope / possible future work

- Signed and notarized `.app` bundle, openable from Spotlight/Launchpad.
- Per-app rules (e.g. allow the BT mic while a call app is open).
- Log rotation.
