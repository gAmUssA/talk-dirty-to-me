---
# talk-dirty-to-me-qodm
title: Build and release Talk Dirty to Me 0.2.2
status: completed
type: task
priority: normal
created_at: 2026-12-23T02:15:30Z
updated_at: 2026-12-23T02:56:15Z
---

Ship the editor detection fix from PR #36 through the protected stable workflow. Preserve the existing app, model store and preferences on this Mac.

- [x] Confirm the source, patch notes, release channels and protected environment.
- [x] Verify the hosted checks, tested archive, stable identity and Sparkle configuration.
- [x] Confirm the signing review and Apple acceptance of the app and disk image.
- [x] Check the public GitHub files, signed Sparkle update and clean Homebrew installation.
- [x] Update and test the installation guides and record release evidence.

[PR #36](https://github.com/gAmUssA/talk-dirty-to-me/pull/36) merged at ed6be56. The main push passed in [run 76](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51211420266). The 0.2.2 notes include the [editor readiness fix](../docs/adr/0069-editor-readiness.md) and the installation guide. GitHub and the public cask are on 0.2.1. Only main can enter signing, with a separate review for this run.

The local 0.2.2 (77) rehearsal on macOS 27.0.1 passed lint, 173 core, 85 preview, 87 stable and 187 distribution checks. The stable ZIP passed the arm64, macOS 15, bundle ID, catalog, license and entitlement checks. Its projected Sparkle settings match all four previous signed feeds. The cold build reported the known MLX header and transcribe.cpp warnings.

The previous public DMGs and appcasts passed signature verification. A Sparkle probe with a separate preferences domain found build 69 from build 64, saw 69 as current and rejected a mismatched key. All 14 browser tests passed on the draft guides. The new assertion failed on the old text as expected.

[Run 77](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768) passed the same 532 checks for ed6be56. The downloaded signing input matched GitHub’s artifact digest. The tested app ZIP has SHA-256 `e6e4a4a9cdc4bb0eef73ee37ad016d75d06dbf44cbaf0d5070578913c5c3a1a2`. The arm64 app reports 0.2.2 (77), `io.gamov.TalkDirtyToMe` and macOS 15. The embedded Sparkle framework and projected signed update settings match the preceding stable release. The protected signing review is scoped to run 77.

After approval for run 77, [the signing job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768/job/158245176774) recorded two accepted Apple submissions. Both stapled tickets validated. Gatekeeper accepted the signed image and app. The executable UUID and full Info.plist matched the tested build and projected Sparkle settings.

The [public release](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.2.2) matched the notarized files. The DMG has 26,571,892 bytes and SHA-256 `69e6a6ab9d15490b1a5d777ae40a0c4f5fd117e36bf368fdcd9f2db0a4ca2a76`. Its signed feed offered 77 to 54, 59, 64 and 69, reported 77 as current and rejected a different key. [Tap PR #17](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/17) merged the matching cask. [A clean Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51226332768/job/158248403881) installed it and validated the signed app, entitlements, updater configuration and ticket. All four workflow jobs passed.

## Summary of Changes

Published 0.2.2 (77) through GitHub, Sparkle and Homebrew. Updated both installation guides to use the public DMG and checksum. Explained the second check for a late cursor and how to avoid switching fields mid-dictation. All 14 Chrome tests passed locally, including both guides and narrow displays. The checksum command accepted the public DMG and rejected a modified copy. Recorded [release checks](../docs/VALIDATION.md#stable-022) for the behavior in [ADR 0069](../docs/adr/0069-editor-readiness.md). No new architecture decision was needed.
