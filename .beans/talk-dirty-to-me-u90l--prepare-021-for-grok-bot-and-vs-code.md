---
# talk-dirty-to-me-u90l
title: Prepare 0.2.1 for Grok Bot and VS Code
status: completed
type: task
priority: high
created_at: 2026-12-19T16:48:20Z
updated_at: 2026-12-19T17:43:57Z
---

Prepare a patch from the verified merge for [editor insertion](../docs/adr/0068-grok-vscode-insertion.md). Keep signing gated on approval for the specific workflow run. Leave the installed Mac app and user data alone.

- [x] Check the merged commit, prior release, signed feed, patch notes and protected signing environment.
- [x] Verify the hosted build, signing input, app identity, updater configuration and archive checksum.
- [x] After approval, check notarization, GitHub assets, signed Sparkle update, Homebrew tap and clean install.
- [x] After publication, update the installation guides and validation record. Test the guides and Mac build.

PR #31 merged at 429a580. GitHub runs 50506838644 and 50509760573 passed the same 514 checks on the branch and the merge. The 0.2.1 notes include the insertion fix and the GigaAM-Dev documentation update. Only main can enter the protected signing environment. The current public DMG, signed feed and updater settings match 0.2.0 (64). A Sparkle probe with isolated preferences discovered 64 from build 59, reported 64 as current and rejected a different key.

The 0.2.1 (69) stable rehearsal on macOS 27.0.1 passed 157 core, 86 native and 187 release checks. Its arm64 app kept the stable ID, minimum macOS 15, catalog and entitlements. The projected updater configuration matched the preceding release. Cold build diagnostics came from the pinned MLX shader headers (117) and transcribe.cpp (3), already tracked separately. No warning flags changed.

A local draft of the README and installation page adds the expected editor settings and explains Planned delivery. The new check failed against the old pages. All 14 Chrome tests passed on the corrected draft. The proposed architecture index links all 68 ADRs and lists each superseding decision.

[Run 69](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50513265512) targeted 429a580. The test job passed 157 core, 84 preview, 86 stable and 187 distribution checks. The downloaded artifact matched GitHub’s SHA-256. The app ZIP inside it had SHA-256 `417f6f8d18822b6312bb33685936013a7398eaf15053100ac67ed3134e237ac0`. The stable app is arm64, targets macOS 15 and has the expected bundle ID and version. Its catalog, licenses and updater framework matched the release inputs. The projected Sparkle settings matched 0.2.0.

The required reviewer approved signing for run 69. Apple accepted both submissions. The public [DMG](https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.2.1/TalkDirtyToMe-0.2.1-arm64.dmg), SHA-256 file and appcast matched the notarized artifact. Gatekeeper accepted the disk image and mounted app, both tickets validated and the signed executable UUID matched the tested build. The public DMG contains 26,560,326 bytes and hashes to `f3634ac839393faaee4f173e25fb891587dee718fb98cf3aea91006ebf48c69e`. [Tap PR #16](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/16) merged the same version, URL and digest. The clean runner installed the public cask and passed distribution checks.

Sparkle with isolated preferences offered build 69 to builds 54, 59 and 64, treated 69 as current and rejected a different public key. This verified discovery without changing the installed copy.

## Summary of Changes

Published 0.2.1 (69) through the protected workflow and verified the DMG, Sparkle feed and Homebrew installation. Updated both installation guides and [release evidence](../docs/VALIDATION.md#stable-021) with the published files and new editor behavior. All 14 browser tests passed on the updated guides. Added [ADR 0068](../docs/adr/0068-grok-vscode-insertion.md) and the preceding web editor decision to the architecture index and restored links to superseded decisions. No new architecture decision was needed for the release.
