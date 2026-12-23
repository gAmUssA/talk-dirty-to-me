---
# talk-dirty-to-me-cyrx
title: Build and release Talk Dirty to Me 0.3.0
status: completed
type: task
priority: normal
created_at: 2026-12-23T20:16:22Z
updated_at: 2026-12-23T23:17:44Z
---

Ship the reliability changes from PR #38 through the protected stable workflow. Leave the installed app, microphone permissions and model store untouched.

- [x] Confirm the source, version, notes and available release channels.
- [x] Verify all hosted checks, the tested archive, app identity and Sparkle settings before signing.
- [x] Confirm protected review, signing, both Apple submissions and notarization tickets.
- [x] Verify the public release, signed Sparkle feed, Homebrew tap and clean cask installation.
- [x] Update the public download instructions, run the website tests and record release evidence.

[PR #38](https://github.com/gAmUssA/talk-dirty-to-me/pull/38) merged at 88f58e6 and [run 81](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51420486542) passed. Confirmed matching main, two pending release fragments, the prior 0.2.2 public download and tap, matching Sparkle public key and the main-only signing and Homebrew environments. Started [release run 82](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289) for 0.3.0. The release uses the existing architecture and [publication process](../docs/RELEASING.md#publish-a-stable-version).

Rehearsal on the release commit. Built 0.3.0 (82) locally in a separate folder with `make package check-package DISTRIBUTION=stable RELEASE_VERSION=0.3.0 RELEASE_BUILD=82`. The ad hoc app passed the arm64, deployment target, hardened runtime, entitlements and resource checks. A copy of its Info.plist accepted the expected Sparkle settings. The local disk image mounted and all 187 checks in `scripts/run-tests.sh` passed. Builds 54, 59, 64 and 69 discovered 77 in an isolated Sparkle check. Build 77 reported itself current and rejected a different public key.

[The build job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/job/158915459982) passed 197 core, 94 preview, 96 stable and 187 distribution checks. Downloaded [artifact 17704099302](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/artifacts/17704099302). Its SHA-256 matched GitHub and the job log. The inner ZIP SHA-256 is `0e868a416b130f886f7a861733f6b962c2792cc046460d16683cfbcd79285f68`. Verified io.gamov.TalkDirtyToMe 0.3.0 (82), arm64, macOS 15.0, entitlements, resources, Sparkle 2.11.0 and the expected signing configuration with the existing public key. Requested a review of the signing environment for this run.

Both local disk images for 0.3.0 (82) passed verification in separate folders. The first preview packaging attempt stopped when another Xcode project started. Retried after it finished. Confirmed the preview omits Sparkle and uses com.gamov.TalkDirtyToMe. Verified the existing local app executable, ZIP, DMG and checksum were unchanged. `make lint lint-release` passed. The new Chrome test failed against the old install page and passed after the guide changes in a private draft.

Extra local checks exposed an intermittent SwiftPM helper-name comparison. The unchanged release commit passed all 197 core and 96 stable native checks on rerun. The separate [fixture fix](talk-dirty-to-me-kvy6--stabilize-the-editor-inspection-fixture-during-rel.md) passed 24 fresh launches and ten complete core runs. It changes only the test and its tracking record. The release still uses the tested GitHub archive from 88f58e6.

The signing environment approved only [run 82](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289) at 88f58e6. [The signing job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/job/158939122066) recorded two distinct accepted Apple submissions. Verified the SHA-256 of [the notarized artifact](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/artifacts/17716407448). The DMG and app passed Gatekeeper and ticket validation. The mounted app passed `syspolicy_check distribution`. Its executable UUID and complete Info.plist matched the archive and expected signing configuration. Verified the custom background, icon and Applications shortcut.

[Release v0.3.0](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.3.0) points to 88f58e6. Downloaded all three assets anonymously. They matched the notarized files byte for byte and each GitHub digest. The DMG is 26,729,739 bytes with SHA-256 `6279782c8e65155b871d0c540ad8037889069bc7ab39f7a2a0334ea4d0a0c38b`. The signed latest feed matched the tagged one. Isolated Sparkle checks using the original frameworks found 82 from 54, 59, 64, 69 and 77. Build 82 reported current. The wrong public key failed. The tap [merged PR #18](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/18) and matched the generated cask at the merge and on main. The [clean install](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51428644289/job/159027320867) and the release verification script passed.

## Summary of Changes

Published 0.3.0 (82) to GitHub, Sparkle and Homebrew. Updated both download links and the checksum command in the [README](../README.md) and [Mac installation page](../site/index.html). The guide explains Check Input, Pause and Resume, and when Check Editor tries again. The checksum command accepted the public file and rejected a modified copy. All 15 Chrome tests passed in a clean dependency install. Checked the layout at 320, 881 and 1280 pixels.

Recorded [release evidence](../docs/VALIDATION.md#stable-030). [ADR 0070](../docs/adr/0070-browser-editor-checks.md), [0071](../docs/adr/0071-microphone-channels.md), [0072](../docs/adr/0072-resumable-model-downloads.md) and [0073](../docs/adr/0073-delivery-and-noise-benchmarks.md) cover the shipped decisions. This publication uses the existing release process. The Sparkle tests stopped at discovery. The local install and microphone settings stayed untouched.
