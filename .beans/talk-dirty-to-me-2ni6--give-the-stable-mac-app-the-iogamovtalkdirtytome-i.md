---
# talk-dirty-to-me-2ni6
title: Give the stable Mac app the io.gamov.TalkDirtyToMe identity
status: completed
type: feature
priority: high
created_at: 2026-12-16T03:47:50Z
updated_at: 2026-12-16T04:30:05Z
---

Preserve the com.gamov preview identity, carry validated preferences forward and keep update and notarization checks bound to the stable app.

- [x] Test an isolated first launch, existing preferences, unsupported records and the preview domain.
- [x] Verify the stable and preview builds, packaging and signing guards.
- [x] Capture upgrade behavior in an ADR and document system permissions.

Two first-launch tests demonstrated nine failed checks on the original loader. The updated loader passed all three migration tests, all 129 core tests and strict Swift lint. It copies only a validated dictation.preferences record, never another app’s updater settings and never over an existing stable record.

Compiled both channels, verified io.gamov.TalkDirtyToMe for stable and com.gamov.TalkDirtyToMe for preview, and exercised layout and signed bundle checks. The installer demo contains exactly the original Preview 8 application.

ADR 0059 and the data and release guides record that per-app permissions and login state remain under macOS control.

## Summary of Changes

The stable XcodeGen overlay uses io.gamov.TalkDirtyToMe. A valid preferences record can cross from the preview exactly once. The preview identity, model paths and history key remain unchanged. Both distribution builds and the arm64 archive passed package verification. The core suite passed 129 tests. See ADR 0059.
