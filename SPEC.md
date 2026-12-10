# mic-fixer — Specification

## Problem

On macOS, when a Bluetooth headset connects, the system makes it the default
**input** device. Using the headset mic forces the Bluetooth link into the
hands-free profile (HFP), which drops output quality and volume.

## Goal

Keep the Mac's built-in microphone as the default input while the Bluetooth
headset stays the default **output**, so the headset keeps high-quality
(A2DP) playback.

## Target environment

- macOS on Apple Silicon (developed on a MacBook Air M4)
- Swift toolchain (`swiftc`), CoreAudio framework
- Runs per-user, no root required

## Functional requirements

| ID | Requirement |
|----|-------------|
| F1 | On startup, if the default input is a Bluetooth device, switch it to the built-in mic. |
| F2 | Listen for changes to the system default input device and re-apply F1. |
| F3 | Listen for changes to the device list (connect/disconnect) and re-apply F1. |
| F4 | Treat both Bluetooth Classic and Bluetooth LE transports as Bluetooth. |
| F5 | Identify the built-in mic as the first device with built-in transport that has input streams. |
| F6 | Wait ~300 ms after an event before acting, since macOS may re-apply the BT input right after connecting. |
| F7 | Never change the default **output** device. |
| F8 | Leave non-Bluetooth inputs (USB, aggregate, virtual devices) alone: only a Bluetooth input triggers a switch. |
| F9 | Log each switch, failure and the startup state with an ISO-8601 timestamp. |

## Non-functional requirements

- **Idle cost:** event-driven (CoreAudio listeners + `dispatchMain`), no polling.
- **Footprint:** single source file, no third-party dependencies.
- **Robustness:** CoreAudio errors are logged and never crash the process.
  launchd restarts it if it exits (`KeepAlive`).
- **Thread safety:** all CoreAudio work runs on one serial dispatch queue.

## Installation (`install.sh`)

- `./install.sh` compiles `main.swift` with `-O` to `~/.local/bin/mic-fixer`,
  writes the LaunchAgent `~/Library/LaunchAgents/com.local.mic-fixer.plist`
  (`RunAtLoad`, `KeepAlive`, `ProcessType=Background`) and (re)loads it with
  `launchctl bootstrap`.
- Running it again reinstalls cleanly (it boots out the old agent first).
- `./install.sh uninstall` unloads the agent and removes the plist and binary.
- Logs go to `~/Library/Logs/mic-fixer.log`.

## Acceptance criteria

1. Connecting a BT headset leaves the built-in mic selected in
   System Settings › Sound › Input within about 1 s, and the log has a
   `Entrada trocada` line.
2. Audio played through the headset stays at full (A2DP) quality.
3. Manually choosing the BT mic in System Settings gets reverted (expected).
4. Choosing a USB or other non-BT mic is kept.
5. The agent survives a reboot or login and uses ~0% CPU while idle.
6. `./install.sh uninstall` leaves no agent, binary or plist behind.

## Out of scope / possible future work

- Allowlist or pause switch (e.g. temporarily allow the BT mic for a call).
- Menu bar UI or notifications.
- Preferring a specific external mic over the built-in one.
- Log rotation.
