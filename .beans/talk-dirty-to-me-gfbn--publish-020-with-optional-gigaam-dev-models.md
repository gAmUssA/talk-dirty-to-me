---
# talk-dirty-to-me-gfbn
title: Publish 0.2.0 with optional GigaAM-Dev models
status: completed
type: task
priority: high
created_at: 2026-12-18T23:31:18Z
updated_at: 2026-12-19T00:14:12Z
---

Release the reviewed GigaAM-Dev build through the protected Mac workflow. Keep the current model selection and installed weights intact.

- [x] Confirm the merged commit, release notes, prior release and green Mac and website builds.
- [x] Check the 0.2.0 workflow tests, signing input digest, app metadata and Sparkle settings.
- [x] Verify both notarization tickets, GitHub assets, signed feed and the clean Homebrew installation.
- [x] Update the README, validation record and landing page with the verified release, then run local checks.

The app and site push runs 50369776804 and 50369776751 passed for PR #29 at 1b5df29. The previous release was v0.1.3. The minor GigaAM-Dev fragment and the updated installation guide both appear in the 0.2.0 release notes.

Run 64 targets 1b5df29. Fresh downloads of both optional models matched their distinct SHA-256 digests and identical sizes of 255,076,352 bytes. The signed 0.1.3 feed and DMG verified with the configured Sparkle key. A discovery probe using isolated Sparkle preferences offered 59 to build 54, treated 59 as current and rejected an incorrect public key before publication.

Local 0.2.0 (64) rehearsal of the app at 1b5df29 passed 153 core tests, 84 preview tests, 86 stable tests and 187 release checks. In a disposable model folder on StudioStack, model-tool installed both downloads, accepted the right hashes and rejected both swapped files. With network access denied, both transcribed the Milena sample as “Проверь Claude Code GitHub Actions.” The missing conjunction matched the result in docs/GIGAAM-DEV.md.

A new Chrome test failed on the previous guide, then passed with separate directions for the optional models and Multilingual v2. All 14 browser tests passed on the draft. The two guides and validation record match the independently downloaded public DMG, release URL and checksum.

Run 64, job 155536948005 passed all 510 checks. GitHub artifact 17278480959 matched its SHA-256. The tested ZIP digest was 602dae2a198d58c3891d978f167b68b913c94f261d6e6cf766e9ef71ad63130f. The stable app has the correct identity, version, build, catalog, licenses and Sparkle framework. Applying the configured public key to an isolated copy of its plist reproduced the 0.1.3 updater settings.

All four jobs in run 64 passed on the first attempt. Apple accepted the app and DMG. Gatekeeper, both stapled tickets and the public Sparkle signatures passed. The signed artifact matched all three public files. The release probe offered build 64 to 54 and 59, reported 64 as current and rejected the wrong key. Tap PR #15 merged at 17c88a3. Job 155554447431 installed and checked the public cask on a clean Mac.

## Summary of Changes

Published [0.2.0 (64)](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.2.0) through [run 64](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50410947213). The signed appcast and [Homebrew cask](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/15) point to the same 26,560,241-byte disk image. Updated the installation guide, website and validation record. Added a browser test for choosing the optional models and switching back to Multilingual v2.

[ADR 0067](../docs/adr/0067-gigaam-dev-models.md) covers model identity and preference compatibility. The Sparkle checks verified update discovery only. No in-place upgrade or change to the installed app was made.
