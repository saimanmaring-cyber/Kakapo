# Kakapo

A lightweight, offline-first macOS notch focus timer with a pixel Kakapo companion, dial gestures, ambient study audio, and local session history.

## Features

- **Notch-anchored focus timer** with smooth expand/collapse on hover or click.
- **Scrollable round dial** (trackpad scroll or drag) with milestone presets at `25m`, `45m`, `60m`, `90m`, and `120m`.
- **Break mode** with one-tap `5m`, `10m`, and `15m` rests (breaks are not logged to study history).
- **Local session history** grouped by tag across Today, Weekly, Monthly, and Yearly periods.
- **Two-finger horizontal swipe** to switch between Timer and History tabs.
- **Ambient study music & subtle sound effects** (bundled locally, zero streaming).
- **Menu bar companion** with a template pixel icon that adapts to light and dark menu bars.
- **Offline & private by design** — no accounts, no network calls, no analytics, no third-party dependencies.

## Requirements

- macOS 14.0 (Sonoma) or later
- Apple Silicon (`arm64`) or Intel (when built universally)
- **Xcode** (required to build SwiftUI macro plugins such as `@State` on modern macOS SDKs)

## Build & Package

```bash
# Build Release binary and assemble Kakapo.app
./scripts/build_app.sh

# Optionally pass a Developer ID identity to sign with Hardened Runtime
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/build_app.sh
```

> **Note:** On macOS SDKs where `SwiftUI.State` uses `SwiftUIMacros`, building requires full Xcode rather than Command Line Tools alone.

## Data Storage & Privacy

Kakapo stores all data locally on your Mac under:

```
~/Library/Application Support/Kakapo/
├── sessions.json
└── autocomplete.json
```

Kakapo makes **zero** network requests, collects **no** telemetry, and uses **no** third-party SDKs. It registers a local mouse-down event monitor (`NSEvent.addGlobalMonitorForEvents`) solely to auto-collapse the notch drawer when you click outside it; this does not require Accessibility permissions and never inspects keystrokes or click contents.

## Security

See [SECURITY.md](SECURITY.md) for reporting vulnerabilities and security architecture details.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## License

Released under the [MIT License](LICENSE).
