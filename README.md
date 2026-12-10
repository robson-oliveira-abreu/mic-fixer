# mic-fixer

Keeps your Mac's built-in microphone as the input device when a Bluetooth
headset connects.

When macOS switches the input to a Bluetooth headset's mic, the headset drops
to the hands-free profile and playback quality and volume get worse.
mic-fixer runs in the background and switches the input straight back to the
built-in mic, while the headset stays your output at full quality.

## Requirements

- macOS (built on Apple Silicon)
- Xcode Command Line Tools (`xcode-select --install`) for `swiftc`

## Install

```sh
./install.sh
```

This compiles the tool to `~/.local/bin/mic-fixer` and installs a LaunchAgent
so it starts on every login.

## Uninstall

```sh
./install.sh uninstall
```

## Logs

```sh
tail -f ~/Library/Logs/mic-fixer.log
```

Each switch is logged, e.g. `Entrada trocada: AirPods -> MacBook Air Microphone`.

## Notes

- Only Bluetooth inputs are switched away; USB and other mics are left alone.
- While it is running you can't use the headset mic. Run
  `./install.sh uninstall` (or `launchctl bootout gui/$(id -u)/com.local.mic-fixer`)
  to pause it.

See [SPEC.md](SPEC.md) for the full specification.
