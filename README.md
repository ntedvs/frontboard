# Frontboard

A tiny macOS menu-bar app that removes the background from whatever image is on your clipboard. Hit the shortcut, get a transparent PNG back on the clipboard.

<video src="https://github.com/ntedvs/frontboard/raw/main/demo.mp4" controls width="640"></video>

- 100% local — no network, no API keys, no telemetry
- Powered by Apple's Vision framework
- Default shortcut: ⌃⌥⌘B (customizable)

## Install

### Homebrew

```sh
brew tap ntedvs/frontboard
brew install --cask frontboard
```

### Direct download

Grab the latest `.dmg` from [Releases](https://github.com/ntedvs/frontboard/releases), open it, drag Frontboard into Applications.

## Use

1. Launch Frontboard — a small square icon appears in the menu bar
2. Copy an image (Cmd-C from anywhere)
3. Press ⌃⌥⌘B
4. Paste — the image now has a transparent background

The menu bar icon pulses while processing, flashes ✓ on success, ✗ on failure.

## Development

```sh
brew install xcodegen
./scripts/dev.sh
```

`scripts/dev.sh` rebuilds, installs to `/Applications`, and launches.

## Release

```sh
brew install create-dmg
./scripts/release.sh
```

Produces a signed + notarized DMG in `dist/`. Requires a Developer ID Application cert and `notarytool` keychain profile named `frontboard-notary`.

## License

MIT
