# Contributing to Kakapo

Thank you for your interest in contributing to Kakapo!

## Principles

- Keep Kakapo **offline-first**, **dependency-free**, and **native** (Swift, SwiftUI, AppKit).
- Preserve the existing notch interaction, visual style, and minimal resource footprint.
- Prefer modern Swift 6 concurrency safety (`@MainActor`, `Sendable`, `MainActor.assumeIsolated`) and `os.Logger` instead of `print`.
- Do not introduce tracking, analytics, network calls, or unnecessary permissions/entitlements.

## Local Development

1. Fork and clone the repository.
2. Ensure you have **Xcode** installed on macOS 14+.
3. Run `./scripts/build_app.sh` to compile and package `Kakapo.app`.
4. Test both:
   - Notched MacBook built-in display and non-notched / external display.
   - Light and dark menu bar appearances.
   - Display plug/unplug and wake from sleep.
   - Reduce Motion and VoiceOver accessibility labels.

## Pull Requests

- Keep changes focused and minimal.
- Never commit `.build/`, `*.app/`, `.DS_Store`, signing certificates, or secrets.
- Fill out the pull request template and note which macOS version and hardware you tested on.
