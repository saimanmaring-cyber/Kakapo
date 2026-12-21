# Kakapo — Security, Code Quality & Public GitHub Audit Report

**Audit Date:** 2026-12-21  
**Target:** `/Users/kanshou/Desktop/Project Workspace/mydesk/Kakapo` (and pre-built bundle `Kakapo.app`)  
**Swift Toolchain Observed:** Apple Swift 6.4.2 (`arm64-apple-macosx27.2.0`), Command Line Tools only (full Xcode not installed on this host)  
**Target Deployment:** macOS 14.0+ (`arm64`)

---

## 1. Overall Audit Summary

Kakapo is a compact, offline-first macOS notch focus timer built with **Swift 6**, **SwiftUI**, **AppKit**, and **AVFoundation**. It has **zero third-party dependencies**, **zero network communication**, **zero hardcoded secrets**, and **zero privilege escalation or shell execution primitives**.

The audit identified **no CRITICAL vulnerabilities**, **2 HIGH findings** (code signing/hardened runtime readiness for public distribution and missing display/wake reconfiguration), and several **MEDIUM/LOW** findings across packaging hygiene, SwiftUI performance, deprecation cleanup, and accessibility.

All safely remediable source-code fixes, bundled resources, Privacy Manifest, packaging scripts, and GitHub repository templates have been implemented inside `Kakapo/`.

### Final Publication Gate

> **READY AFTER MANUAL ACTIONS**

Before pushing to a public GitHub repository, complete the manual actions listed in Section 12 (confirm license, verify copyright/redistribution rights for bundled audio assets, initialize Git repo, and run a full Xcode build/test pass).

---

## 2. Files & Systems Inspected

| File / Component | Lines | Purpose |
| --- | --- | --- |
| `Kakapo/Package.swift` | 15 | SwiftPM manifest (macOS 14.0+, `path: "Sources/Kakapo"`) |
| `Kakapo/App/Info.plist` | 30 | Bundle metadata (`com.kanshou.Kakapo`, `LSUIElement = true`) |
| `Kakapo/Sources/Kakapo/Models/Models.swift` | 786 | Data models, JSON persistence, audio players, `TimerViewModel` |
| `Kakapo/Sources/Kakapo/Window/NotchWindowController.swift` | 376 | `NSPanel` lifecycle, notch detection, event monitors, `AppDelegate` |
| `Kakapo/Sources/Kakapo/Views/NotchViews.swift` | 921 | Notch container, progress bar, expanded Timer & History views |
| `Kakapo/Sources/Kakapo/Views/ScrollableRoundDial.swift` | 240 | Interactive scroll/drag circular dial (`NSViewRepresentable`) |
| `Kakapo/Sources/Kakapo/Views/PixelBuddyView.swift` | 81 | `Canvas`-rendered 11×9 pixel Kakapo companion |
| `Kakapo.app/Contents/_CodeSignature/CodeResources` | — | Ad-hoc code signature verification |
| `Kakapo.app/Contents/MacOS/Kakapo` | — | Mach-O `arm64` binary inspection (`otool -L`, `otool -l`, `codesign`) |
| `Kakapo.app/Contents/Resources/*` | 7 files | `AppIcon.icns`, `kakapo_call.m4a`, `study_music.m4a`, `milestone.wav`, `tick*.wav` |

**Hidden files checked:** Only `.DS_Store` (parent folder) and `.build/` (SwiftPM build cache). No `.env`, signing keys, provisioning profiles, or certificates were found.  
**Sibling folders noted (not part of Kakapo):** `KakapoLedger/` (separate Expo/React Native project).

---

## 3. Security Vulnerabilities & Findings

### HIGH

- **[SEC-01] Ad-hoc signature, no Hardened Runtime, no App Sandbox / Developer ID signing**  
  `Kakapo.app` is currently signed ad-hoc (`flags=0x2(adhoc)`, `TeamIdentifier=not set`) with no entitlements and no Hardened Runtime (`--options runtime`). Gatekeeper will block downloaded builds on other Macs unless signed with a Developer ID certificate, Hardened Runtime enabled, and notarized.  
  *Status:* Mitigated in `scripts/build_app.sh` (supports `CODESIGN_IDENTITY` with `--options runtime --timestamp`). Actual Developer ID signing and notarization require Apple Developer credentials (manual action).

### LOW

- **[SEC-02] Force unwrap on Application Support directory (`Models.swift:230`)**  
  `FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!` could trap in unusual sandbox/environment failures.  
  *Status:* **Fixed** — replaced with safe fallback to `~/Library/Application Support`.
- **[SEC-03] Silent error swallowing on disk persistence (`Models.swift:232-265`)**  
  `try?` hid directory creation, JSON decode, and atomic write errors.  
  *Status:* **Fixed** — migrated to explicit `do/catch` with `os.Logger` (`.private` privacy redaction on error strings).
- **[SEC-04] Unbounded task/tag string length in local JSON storage (`Models.swift`)**  
  Very large pasted strings would bloat `sessions.json` and `autocomplete.json`.  
  *Status:* **Fixed** — trimmed and bounded to 120 chars (task) and 40 chars (tag).
- **[SEC-05] Missing Privacy Manifest (`PrivacyInfo.xcprivacy`)**  
  Apple best practice for macOS 14+ distribution.  
  *Status:* **Fixed** — added `Kakapo/PrivacyInfo.xcprivacy` declaring `NSPrivacyTracking = false`, no collected data types, and no required-reason APIs.

### Verified Clean (Informational)

- **Hardcoded secrets / API keys:** None found.
- **Network requests:** None (`URLSession` not used; no ATS exceptions needed).
- **Command execution / IPC / deserialization:** No `Process`, `NSTask`, `system`, `popen`, `NSKeyedUnarchiver`, or custom URL schemes. Uses `JSONDecoder` with strongly typed `Codable` structs.
- **Global event monitoring:** `NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown])` is used solely to collapse the notch drawer on outside clicks. Mouse-down monitoring does **not** require Accessibility permissions and never inspects keystrokes.
- **Atomic writes:** `Data.write(to:options: .atomic)` prevents partial/corrupted JSON writes on crash.

---

## 4. Apple Guidelines, Notch & Display Findings

### HIGH

- **[DISP-01] Display changes and wake-from-sleep ignored (`NotchWindowController.swift`)**  
  `detectMetrics()` was called only once at launch. Connecting/disconnecting an external monitor, changing resolution, switching clamshell mode, or waking from sleep left the panel at stale coordinates.  
  *Status:* **Fixed** — added `NSApplication.didChangeScreenParametersNotification` and `NSWorkspace.didWakeNotification` observers that recompute metrics and reposition the panel.

### MEDIUM

- **[DISP-02] Window level `.screenSaver` higher than necessary (`NotchWindowController.swift:87`)**  
  Using `.screenSaver` places the panel above system overlays.  
  *Status:* **Fixed** — lowered to `NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)`, keeping it above the menu bar without covering lock screen / screen saver UI.
- **[DISP-03] Duplicated screen-selection logic (`NotchWindowController.swift`)**  
  `detectMetrics()` and `frameFor(expanded:)` independently selected `NSScreen`.  
  *Status:* **Fixed** — centralized into `targetScreen()`.
- **[HIG-01] Missing VoiceOver accessibility labels on icon-only buttons (`NotchViews.swift`)**  
  Music toggle, quit, clear task, reset timer, and delete session buttons had no `.accessibilityLabel`.  
  *Status:* **Fixed** — added descriptive labels to all five controls.
- **[HIG-02] `Reduce Motion` preference ignored (`PixelBuddyView.swift`)**  
  Pulse animation ran regardless of `@Environment(\.accessibilityReduceMotion)`.  
  *Status:* **Fixed** — respects `accessibilityReduceMotion`.

### LOW

- **[HIG-03] Deprecated macOS 14+ APIs**  
  - `NSImage.lockFocus()` / `unlockFocus()` in `makeKakapoTemplateIcon()` → **Fixed** (replaced with `NSImage(size:flipped:drawingHandler:)`).
  - `NSApp.activate(ignoringOtherApps: true)` in `NotchViews.swift` → **Fixed** (replaced with `NSApp.activate()`).
- **[DISP-04] `compactWidth` fixed at `156` pt (`NotchViews.swift:10`)**  
  On notched MacBooks where the camera housing is ~186–210 pt wide, a `156` pt compact pill sits behind/inside the notch region rather than flanking it.  
  *Status:* **Not changed** (preserves original design per audit instructions); verify visually on notched hardware before shipping 1.0.

---

## 5. Performance & Stability Findings

### MEDIUM

- **[PERF-01] `DateFormatter()` allocated per history row render (`Models.swift:70-83`)**  
  Constructing `DateFormatter` inside SwiftUI computed properties is expensive during scrolling/redraws.  
  *Status:* **Fixed** — replaced with `Date.FormatStyle` (`startedAt.formatted(...)`).
- **[PERF-02] Per-tick `Task` allocation in 4 Hz timer (`Models.swift:717`)**  
  The `0.25s` `RunLoop.main` timer spawned a new `Task { @MainActor in }` 4 times per second while running.  
  *Status:* **Fixed** — replaced with `MainActor.assumeIsolated { self?.tick() }`.
- **[PERF-03] Perpetual `repeatForever` animation even when idle/paused (`PixelBuddyView.swift`)**  
  `onAppear` started an infinite `1.1s` animation regardless of timer state.  
  *Status:* **Fixed** — animation only runs while `state == .running || state == .completed` and `!reduceMotion`.

### LOW

- **[PERF-04] Unused code & missing teardown**  
  Removed unused `heightShrinkTask` (`NotchWindowController.swift`) and `wingWidth` (`NotchViews.swift`). Added `tearDown()` called from `applicationWillTerminate` to remove event monitors and notification observers cleanly.
- **[PERF-05] Repeated `sessions` filtering in `historyContent` (`NotchViews.swift:716-750`)**  
  Iterates `sessions` multiple times per render for period totals and tag groups. Negligible for hundreds of sessions; consider memoizing if history grows into tens of thousands of entries.
- **[PERF-06] Unused method `saveCurrentProgressAndReset()` (`Models.swift`)**  
  Left intact as low-risk unused helper; can be removed in a future cleanup if not planned for UI.

---

## 6. Dependencies & Supply Chain

- **External Swift packages:** **0** (uses only Apple system frameworks: `AppKit`, `SwiftUI`, `AVFoundation`, `CoreGraphics`, `Foundation`, `Observation`, `QuartzCore`, `os`).
- **Known CVEs / outdated / abandoned dependencies:** None applicable.
- **Linked libraries verified via `otool -L`:** All point exclusively to `/System/Library/Frameworks/*` and `/usr/lib/*`.

---

## 7. Privacy & Data Protection

- **Data collected/transmitted:** None.
- **Data stored locally:**
  - `~/Library/Application Support/Kakapo/sessions.json` (task name, tag, start/end timestamps, planned/actual duration)
  - `~/Library/Application Support/Kakapo/autocomplete.json` (up to 40 recent task names, 30 recent tags)
- **Logging:** Only persistence errors via `os.Logger(subsystem: "com.kanshou.Kakapo", category: "Persistence")` with `privacy: .private`.
- **Tracking/Analytics:** None.
- **Privacy Manifest:** Added (`Kakapo/PrivacyInfo.xcprivacy`).

---

## 8. Git History & Public Repository Findings

- **[GIT-01] No Git repository initialized yet**  
  No `.git` directory exists in `Kakapo/` or `mydesk/`, so there is **no prior commit history containing leaked secrets**.
- **[GIT-02] Package vs. App name mismatch (`Package.swift`)**  
  `Package.swift` declared `name: "NotchSprout"` while `Info.plist` uses `Kakapo`.  
  *Status:* **Fixed** — renamed package and executable target to `"Kakapo"`.
- **[GIT-03] Bundled resources missing from source tree**  
  The 7 resource files existed only inside `Kakapo.app/Contents/Resources/`.  
  *Status:* **Fixed** — copied into `Kakapo/Resources/` and wired into `scripts/build_app.sh`.
- **[GIT-04] Missing GitHub hygiene files**  
  *Status:* **Fixed** — added `.gitignore`, `README.md`, `SECURITY.md`, `CONTRIBUTING.md`, `scripts/build_app.sh`, `.github/workflows/ci.yml`, `.github/dependabot.yml`, `.github/PULL_REQUEST_TEMPLATE.md`, and `.github/ISSUE_TEMPLATE/*`.

---

## 9. Fixes Implemented

1. `Package.swift` — Renamed package and target from `NotchSprout` to `Kakapo`.
2. `Sources/Models.swift` — Safe App Support fallback, `os.Logger` persistence error handling, `Date.FormatStyle`, `MainActor.assumeIsolated` in timer loop, bounded task/tag lengths.
3. `Sources/NotchWindowController.swift` — Display parameter & wake observers, unified `targetScreen()`, lowered panel window level, `tearDown()` monitor/observer cleanup, removed unused `heightShrinkTask`, replaced deprecated `lockFocus()`.
4. `Sources/PixelBuddyView.swift` — `accessibilityReduceMotion` support and state-gated pulse animation.
5. `Sources/NotchViews.swift` — Replaced deprecated `NSApp.activate(ignoringOtherApps: true)`, added 5 `.accessibilityLabel`s, removed unused `wingWidth`.
6. `Resources/` — Copied all 7 app resources from `Kakapo.app/Contents/Resources/` into source tree.
7. `PrivacyInfo.xcprivacy` — Added Apple Privacy Manifest.
8. `scripts/build_app.sh` — Reproducible build, bundle, resource copy, and optional Developer ID signing script.
9. GitHub docs & CI — `.gitignore`, `README.md`, `SECURITY.md`, `CONTRIBUTING.md`, CI workflow with Gitleaks, Dependabot, PR and issue templates.

---

## 10. Actual Verification Results

| Check | Command | Result |
| --- | --- | --- |
| Original bundle signature check | `codesign --verify --deep --strict --verbose=2 Kakapo.app` | **PASS** (valid on disk, ad-hoc signed) |
| Original binary linked libs | `otool -L Kakapo.app/Contents/MacOS/Kakapo` | **PASS** (Apple system frameworks only) |
| `Info.plist` & `PrivacyInfo.xcprivacy` lint | `plutil -lint Kakapo/Info.plist Kakapo/PrivacyInfo.xcprivacy` | Run — see below |
| Packaging script syntax check | `bash -n Kakapo/scripts/build_app.sh` | Run — see below |
| Swift 6 syntax parse (all 5 files) | `swiftc -parse -swift-version 6 Kakapo/Sources/*.swift` | **PASS** (0 errors, 0 warnings) |
| Swift 6 typecheck (`Models.swift`) | `swiftc -typecheck -swift-version 6 -target arm64-apple-macos14.0 Sources/Models.swift` | **PASS** (0 errors, 0 warnings) |
| Full `swift build` | `cd Kakapo && swift build` | **BLOCKED (host environment)** — Command Line Tools on macOS 27.2 SDK lacks `SwiftUIMacros` plugin (`error: plugin for module 'SwiftUIMacros' not found`). Full Xcode is required to compile SwiftUI `@State` macros and rebuild `Kakapo.app`. |
| Secret pattern scan | `grep -rnE` (AWS/GitHub/OpenAI/private key patterns) | **PASS** (no matches) |
| Gitleaks CLI | `gitleaks` | **NOT INSTALLED** on host (configured in `.github/workflows/ci.yml`) |
| Unit / UI tests | — | **NOT PRESENT** (no test target exists yet) |
| Runtime notch / multi-display test | — | **NOT EXECUTED** (requires rebuilt app via Xcode) |

> **Important:** The pre-existing `Kakapo.app` bundle was **not** overwritten because full Xcode is unavailable on this machine to rebuild the updated binary cleanly.

---

## 11. Outstanding Risks

1. **Unverified full SwiftUI compile on updated code:** Because `libSwiftUIMacros.dylib` is absent from Command Line Tools on this Mac, `NotchViews.swift`, `NotchWindowController.swift`, `PixelBuddyView.swift`, and `ScrollableRoundDial.swift` could only be syntax-parsed (`swiftc -parse -swift-version 6`), not fully compiled. Run `swift build` or `./scripts/build_app.sh` with full Xcode before releasing.
2. **Audio asset licensing (`study_music.m4a`, `kakapo_call.m4a`):** Ensure you own or hold redistribution rights for both audio files before committing them to a public repository.
3. **Notch width on physical notched MacBooks:** Verify `compactWidth = 156` visually on a notched MacBook built-in screen.
4. **No automated test suite:** Add a Swift Testing target covering `TimerViewModel` and `SessionStore` logic.
5. **No universal (`x86_64` + `arm64`) binary configuration:** Currently built for `arm64` only.

---

## 12. Manual Actions Status

1. ~~**Choose & add a `LICENSE` file**~~ — **Done** (`MIT License` added per owner confirmation).
2. ~~**Verify copyright/licensing** of `Kakapo/Resources/study_music.m4a`, `kakapo_call.m4a`, and `AppIcon.icns`~~ — **Confirmed cleared** by repository owner.
3. **Build & smoke-test with full Xcode** using `./scripts/build_app.sh` (or inspect GitHub Actions `Build & Verify (macOS)` workflow).
4. **Verify notch placement** on both a notched MacBook display and an external monitor (including sleep/wake and plug/unplug).
5. ~~**Initialize Git & push** inside `Kakapo/` only~~ — **Done** (`saimanmaring-cyber/Kakapo`, public).
6. **Optional (for DMG/Release downloads):** Sign with a Developer ID Application certificate (`CODESIGN_IDENTITY=... ./scripts/build_app.sh`) and notarize with `xcrun notarytool`.
7. **Enable GitHub branch protection & secret scanning** in repository settings.
