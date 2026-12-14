# 0013. Keep feedback outside the editing application

## Status

superseded by 0040

## Date

2026-12-14

## Context

The active document must retain focus while recording and while a user interrupts a recognition job. A normal window becomes key when it appears. A menu alone cannot show live audio.

## Decision

Use a menu-bar-only AppKit lifecycle and a separate nonactivating, non-key floating panel for status, stop, cancel and manual copy. Open the settings window only for onboarding or explicit navigation. Use SwiftUI with system appearance, Reduce Motion, Reduce Transparency and accessible labels.

## Consequences

The app has no Dock icon. Activation reopens settings and the menu remains the way to quit. Audio metering only refreshes during recording. A missing permission leaves a clear path to settings.
