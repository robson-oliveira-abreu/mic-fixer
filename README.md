# mic-fixer

[![Build](https://github.com/robson-oliveira-abreu/mic-fixer/actions/workflows/build.yml/badge.svg)](https://github.com/robson-oliveira-abreu/mic-fixer/actions/workflows/build.yml)

Keeps your Mac's microphone as the input device when Bluetooth headphones
connect, so they keep playing at full quality.

When macOS uses a Bluetooth headset's microphone, the headset switches to a
low-quality "hands-free" mode and playback gets worse and quieter. mic-fixer
runs in the background and switches the input straight back to your Mac's
microphone (or another mic you choose), while the headphones stay your output.

## Install

### Homebrew

```sh
brew install robson-oliveira-abreu/tap/mic-fixer
brew services start mic-fixer
```

### From source

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/robson-oliveira-abreu/mic-fixer.git
cd mic-fixer
./install.sh
```

Use one method or the other, not both, or two copies will run.

## Usage

A microphone icon appears in the menu bar. From it you can:

- see the current input and switch to any mic (picking a Bluetooth mic turns **Keep Mac Microphone** off)
- turn **Keep Mac Microphone** off to use the headset mic for a call, and on again afterwards
- pick a **Preferred Microphone** (e.g. a USB mic) to switch to instead of the built-in one
- quit (it starts again at next login)

The same things work from the terminal:

```sh
mic-fixer status          # current input and settings
mic-fixer list            # input devices
mic-fixer prefer "USB"    # prefer a mic by (part of) its name
mic-fixer prefer --clear  # back to the built-in mic
mic-fixer pause           # allow Bluetooth mics
mic-fixer resume
```

Only Bluetooth inputs are switched away. If you choose a USB or other wired mic
in System Settings, mic-fixer leaves it alone.

On Macs without a built-in mic (Mac mini, Mac Studio, Mac Pro), set a preferred
mic with `mic-fixer prefer`; otherwise there is nothing to switch to.

## Logs

- Homebrew: `$(brew --prefix)/var/log/mic-fixer.log`
- From source: `~/Library/Logs/mic-fixer.log`

## Uninstall

```sh
brew services stop mic-fixer && brew uninstall mic-fixer   # Homebrew
./install.sh uninstall                                      # from source
```

## License

[MIT](LICENSE). See [SPEC.md](SPEC.md) for the full specification.
