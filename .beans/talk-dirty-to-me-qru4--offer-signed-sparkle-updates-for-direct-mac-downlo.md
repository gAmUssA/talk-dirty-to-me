---
# talk-dirty-to-me-qru4
title: Offer signed Sparkle updates for direct Mac downloads
status: completed
type: feature
priority: high
created_at: 2026-12-16T03:40:09Z
updated_at: 2026-12-16T04:30:05Z
---

Assess Sparkle and support verified updates on the stable channel.

- [x] Check Sparkle compatibility, signing requirements and Homebrew ownership.
- [x] Implement the updater and release tooling with a fail-closed configuration.
- [x] Exercise app, package, release and update checks.
- [x] Document decisions, rollout and recovery.

Sparkle 2.11.0 supports macOS 12 and later and signed appcasts bound to the bundle ID. The package checksum matched the upstream SPM manifest. The app runs on macOS 15+ without sandboxing. A versioned stable Homebrew cask can declare auto_updates. Preview and ad hoc installs must never poll the stable feed.

The real Sparkle 2.11.0 updater started against a test bundle with automatic checks and downloads disabled. All 75 integration tests, 40 signing checks, 32 draft and download checks and 22 cask and release checks passed. CryptoKit and Sparkle independently verified the test signatures. No production feed or key was created.

## Summary of Changes

Added Sparkle 2.11.0 to stable builds, manual checks in both menus and optional background checks. The shared signer pins the key and feed, signs the final DMG and appcast and verifies both with CryptoKit. Publication requires matching draft and public bytes and continuity with the last signed build. The stable build passed 75 native and 182 release checks, including 41 updater checks. A disposable signing rehearsal verified the copied app after ejection. No production key was provisioned or live update published. See ADR 0060.
