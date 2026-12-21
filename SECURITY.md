# Security Policy

## Overview

Kakapo is a local-only macOS utility:

- Zero network communication
- Zero third-party dependencies
- Zero telemetry or analytics
- Atomic local JSON persistence under `~/Library/Application Support/Kakapo/`
- No shell command execution or privilege escalation

## Supported Versions

| Version | Supported |
| ------- | --------- |
| 1.x     | Yes       |

## Reporting a Vulnerability

If you discover a security issue in Kakapo, **please do not open a public GitHub issue**.

Instead, use GitHub's private **Security Advisory** reporting feature ("Report a vulnerability" under the repository's **Security** tab), or contact the maintainer directly.

Please include:

1. A description of the vulnerability and potential impact.
2. Steps to reproduce (including macOS version and hardware model).
3. Any suggested remediation if known.

You can expect an acknowledgement within a reasonable timeframe and coordinated disclosure once a fix is ready.
