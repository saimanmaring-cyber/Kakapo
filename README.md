<div align="center">

<img src="docs/media/hero-macbook-mockup.png" alt="Kakapo — Offline-first macOS notch focus timer" width="100%" />

# Kakapo

**A lightweight, offline-first macOS notch focus timer with a pixel Kakapo companion.**

[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-6-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![Dependencies](https://img.shields.io/badge/dependencies-0-3DD670?style=flat-square)](#privacy--security)
[![Privacy](https://img.shields.io/badge/network%20calls-0-38BDF8?style=flat-square)](#privacy--security)
[![License](https://img.shields.io/badge/license-MIT-F59E24?style=flat-square)](LICENSE)

</div>

---

## Launch Preview

<div align="center">
  <img src="docs/media/kakapo-launch-preview.gif" alt="Kakapo 1.0 Launch Teaser Preview" width="100%" />
  <br />
  <sub>
    🎬 <a href="docs/media/kakapo-launch-teaser.mp4"><strong>Watch the full 1080p Launch Video (MP4 with sound)</strong></a> ·
    <em>Featuring real captures of Kakapo's notch UI framed inside clean light-theme MacBook Pro mockups (no personal desktop content).</em>
  </sub>
</div>

---

## All Screens

<div align="center">
  <img src="docs/media/all-screens-showcase.png" alt="Kakapo All Screens Showcase" width="100%" />
</div>

| Compact Notch Pill | Timer & Circular Dial | Tag-Grouped History |
| :---: | :---: | :---: |
| <img src="docs/media/hero-macbook-mockup.png" alt="Kakapo Compact Notch Pill" width="100%" /> | <img src="docs/media/timer-screen-mockup.png" alt="Kakapo Timer View" width="100%" /> | <img src="docs/media/history-screen-mockup.png" alt="Kakapo History View" width="100%" /> |
| Sits seamlessly at the top center of your MacBook screen with a tabular timer and pixel Kakapo companion. | Scroll or drag the dial with haptic ticks and milestone color shifts (`25m`, `45m`, `60m`, `90m`, `120m`). | Track Today, Weekly, Monthly, and Yearly totals grouped by tag. Swipe left/right with two fingers to switch tabs. |

---

## Features

- **Notch-anchored focus timer** — lives seamlessly beside or under the MacBook notch, expanding smoothly on hover or click.
- **Precision scrollable dial** — trackpad scroll or circular drag with haptic feedback and milestone color shifts.
- **Break mode** — instant `5m`, `10m`, and `15m` breaks kept separate from study history.
- **Tag-grouped history** — Today, Weekly, Monthly, and Yearly rollups with autocomplete memory for tasks and tags.
- **Two-finger horizontal swipe** — fluid gesture switching between Timer and History.
- **Ambient audio & subtle SFX** — bundled locally in `Resources/` (zero streaming).
- **Display & sleep aware** — automatically repositions on monitor connect/disconnect, resolution changes, and wake from sleep.
- **Menu bar companion** — monochrome template pixel icon that adapts automatically to light and dark menu bars.
- **Accessible & lightweight** — VoiceOver labels on icon controls and full `Reduce Motion` support.

---

## Project Structure

```text
Kakapo/
├── .github/
│   ├── ISSUE_TEMPLATE/          # Bug & feature request templates
│   ├── workflows/ci.yml         # macOS build + Gitleaks secret scan CI
│   ├── PULL_REQUEST_TEMPLATE.md
│   └── dependabot.yml
├── App/
│   ├── Info.plist               # Bundle metadata (com.kanshou.Kakapo, LSUIElement)
│   └── PrivacyInfo.xcprivacy    # Apple Privacy Manifest (zero tracking / zero data)
├── Sources/
│   └── Kakapo/
│       ├── Models/
│       │   └── Models.swift             # State, persistence, audio, TimerViewModel
│       ├── Window/
│       │   └── NotchWindowController.swift # NSPanel, notch detection, monitors, AppDelegate
│       └── Views/
│           ├── NotchViews.swift         # Notch container, progress bar, Timer & History UI
│           ├── ScrollableRoundDial.swift # Scroll/drag circular dial NSViewRepresentable
│           └── PixelBuddyView.swift     # Canvas-rendered 11×9 Kakapo pixel sprite
├── Resources/                   # AppIcon.icns and bundled local audio assets
├── docs/
│   ├── SECURITY_AUDIT_REPORT.md # Full pre-publication security & quality audit
│   └── media/                   # MacBook Pro mockups, showcase & launch video
├── scripts/
│   └── build_app.sh             # Reproducible build, bundle & codesign script
├── Package.swift                # SwiftPM manifest (macOS 14.0+, zero dependencies)
├── CONTRIBUTING.md
├── LICENSE                      # MIT License
└── SECURITY.md
```

---

## Requirements

- macOS 14.0 (Sonoma) or later
- **Xcode** (required on modern macOS SDKs to compile SwiftUI macro plugins such as `@State`)

## Build & Package

```bash
# Build Release binary and assemble Kakapo.app
./scripts/build_app.sh

# Optional: Sign with Developer ID Application + Hardened Runtime
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./scripts/build_app.sh
```

> See [docs/SECURITY_AUDIT_REPORT.md](docs/SECURITY_AUDIT_REPORT.md) for full notarization, security, and verification details.

---

## Privacy & Security

Kakapo is **100% offline-first** and stores all data locally on your Mac:

```text
~/Library/Application Support/Kakapo/
├── sessions.json
└── autocomplete.json
```

- **Zero** network requests
- **Zero** third-party dependencies
- **Zero** analytics, tracking, or telemetry
- **Zero** shell execution or Accessibility permissions required (`NSEvent` mouse-down monitoring only collapses the drawer on outside clicks)
- Atomic JSON writes (`options: .atomic`) with `os.Logger` error reporting redacted at `.private`

See [SECURITY.md](SECURITY.md) for reporting vulnerabilities.

---

## Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) before submitting a pull request.

## License

Released under the [MIT License](LICENSE).
