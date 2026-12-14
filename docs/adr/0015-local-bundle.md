# 0015. Sign a local menu bar app for direct use

## Status

accepted

## Date

2026-12-14

## Context

Microphone access and login items rely on a consistent bundle identity. Insertion into other apps requires Accessibility consent. A public distribution would require separate credentials and external submission.

## Decision

Build an arm64 macOS application with a fixed bundle identifier, hardened runtime, audio input entitlement and no App Sandbox. Use Xcode local signing by default. Include a microphone purpose string and request access only on explicit actions. Offer launch at login through SMAppService. Keep model weights outside the application.

## Consequences

The bundle can be exercised on the build Mac without a signing account. A rebuild with an ad hoc identity may require renewed privacy consent. Distribution to others requires Developer ID signing and notarization as a separate release.
