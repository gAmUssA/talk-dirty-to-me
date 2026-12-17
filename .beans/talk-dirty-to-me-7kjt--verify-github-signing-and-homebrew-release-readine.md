---
# talk-dirty-to-me-7kjt
title: Verify GitHub signing and Homebrew release readiness
status: completed
type: task
priority: normal
created_at: 2026-12-16T06:28:20Z
updated_at: 2026-12-17T00:00:26Z
---

Confirm the approved signing setup for the first hosted stable build using ADRs 0041, 0042 and 0059. Keep credential values and notarization logs out of the repository.

- [x] Inspect environment names, deployment restrictions and matching team metadata.
- [x] Verify the proposed release version, source and cask contracts against main.
- [x] Confirm that the companion tap has a dedicated credential in the Homebrew environment.
- [x] Verify the protected signing run and both Apple submissions.
- [x] Verify the public release, matching cask digest and clean install after approval.

All five expected Apple secret names are present in the signing environment. The repository team ID matches the notarized test build. Both deployment environments allow only main. Signing requires owner review. These checks prove configuration presence only.

The current main commit 3eff153 passed the Mac and site push jobs. The 0.1.0 release notes assembled from 23 fragments. No tag, draft or stable release occupies that version. Homebrew parsed a cask rendered with the local notarized test image digest. The version, URL, architecture, deployment target, app and conflict with Preview passed. A hosted run must use its own exact DMG digest. The public companion tap allows squash merges and contains the preview only. The Homebrew token has not been configured.

Offline checks passed for notarization (37), publishing (32) and release metadata (22). scripts/release-notes.sh 0.1.0 produced an earlier preview note about history that conflicts with the new optional History feature in ADR 0058. Before publication clarify changelog.d/bilingual-preview.md and the conditional Sparkle wording in changelog.d/stable-installer.md. No updater signing pair was configured at preflight. The Mac app manual workflow has no separate signing-only mode. The hosted credential values remain untested until owner review and the actual protected run.

The owner added HOMEBREW_TAP_TOKEN in the protected Homebrew environment. Its value and permissions remain private. The release workflow will confirm access before publishing the DMG.

Rehearsed the stable notes with scripts/release-notes.sh 0.1.0. The 23 fragments now explain the switch from the Homebrew preview and the default History setting. Removed outdated preview instructions and clarified that the signed update feed is optional.

PR #20 merged into 76bba7f. The independent main push (run 49742217570) passed 129 core tests, 73 preview and 75 stable integration tests and 182 distribution checks. Workflow dispatch 49742266903 requested 0.1.0 build 40 from that commit. Signing and public installation require separate proof.

Build 40 passed all matching tests before signing. Checked its 21,237,641-byte GitHub artifact against the published artifact digest, unpacked it and ran check_app with the stable configuration. The tested archive contains 0.1.0 (40) for Apple silicon, minimum macOS 15.0, io.gamov.TalkDirtyToMe, Sparkle without a feed, the Metal library and the expected entitlements. The signing environment requires gAmUssA to review https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49742266903. The signing input expires at 2026-12-17T07:56:18Z. This is a build check only.

The owner reported a cross-application Secure Input false positive on Preview 8 before authorizing build 40. The pending dispatch was canceled before signing. No Apple signing or publication ran for that candidate. A fresh protected run on the corrected main commit is required after talk-dirty-to-me-wy0k. The stable download promotion remains on hold.

Local candidate 13 from 9785224 passed 140 core tests, 73 preview and 75 stable integration tests, 182 distribution checks and all strict linters. The older local signing request for build 12 stopped before any Apple submission to include the Safari delivery fix. The earlier notarized rehearsal remains separate from hosted release evidence.

PR #21 merged at 40fdd2e after Mac runs 49759275224 and 49762032393 passed. The latest head passed all 140 core, 73 preview, 75 stable and 182 distribution checks. Workflow dispatch 49772091168 requests build 44 of 0.1.0 at the merged commit. The prior build 40 never passed the signing gate.

The main push 49771971371 and dispatch 49772091168 both passed every build check with 140 core, 73 preview, 75 stable and 182 release tests on 40fdd2e. Downloaded GitHub artifact 16987632247 (21,243,992 bytes), validated its file list and matched SHA-256 2dfb117527af8b7cd5560b1bb54544e71704869ded062e959c8e9664e3ed7d24. The tested inner ZIP hashes to 7711d5eba22dbb766db29424c123361b6604cdb070fc4e515c7c90141915ae95. check_app passed on the unpacked io.gamov.TalkDirtyToMe 0.1.0 (44) app for macOS 15 or later on Apple silicon. The executable contains both editor updates and links Sparkle 2.11.0 with no feed or public key. Signing requires the owner's review. Neither archive hash is a public DMG hash.

Build 44 attempt 1 received the owner's approval. The signing job stopped at import of the Developer ID PKCS#12 with a passphrase error. No Apple request, public release or cask update ran. The artifact is available for a failed-job rerun. Resolve the matching export and password through a private, local validation before retrying. Keep credentials out of source and diagnostic logs.

The owner explicitly deferred hosted signing after the first attempt and requested local signing for 0.1.0. Leave the protected credentials and workflow unchanged. On a future release, verify the PKCS#12 and its export password together, then use a fresh build number. Do not rerun build 44 after publishing the locally signed release.

Public installation was verified separately in talk-dirty-to-me-8th4. The protected signing check stays open for a future version. The owner approved local signing of build 44. The protected secret values, deployment rules and workflows were left unchanged.

## GitHub release 0.1.1

The owner updated P12_PASSWORD in the signing environment. Main b68dc70 passed run 49861702680. The stable notes contain two fragments and 0.1.1 is unused.

- [x] Verify the hosted 0.1.1 release, public DMG and clean Homebrew installation.

[Mac app run 49](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089) started from b68dc70 for 0.1.1. Its request validation and strict lint steps passed. GitHub restricts both deployment environments to main. The team variable matches the stable signing team. Before publication, the public tap and site still serve build 44. All 13 browser checks passed on the live page.

- [x] Verify the tested archive before signing approval.
- [x] Align the README and website with the verified DMG after publication.

[Build job 153856590310](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089/job/153856590310) passed 147 core tests, 79 preview and 81 stable integration tests, and 182 distribution checks. The downloaded GitHub artifact 17056804545 matched its 21,289,966-byte size and SHA-256 95962b1a12aa0aa705d353e3acede0e31fb856c8150bdc4dee7ca5d259190365. It contained only Talk Dirty to Me.zip, SHA-256 a936bc8b00becdfd4fa852ca966af3de8d90ffb0834721f684c366faeb08f7ae. Both hashes identify build inputs. The unpacked app passed check_app and verify_update_plist for io.gamov.TalkDirtyToMe, version 0.1.1 (49), macOS 15.0 and arm64. The Sparkle feed is inactive. The run still matches main at b68dc70.

The owner approved signing for run 49. [The GitHub signing job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49920233089/job/153877134409) imported the Developer ID identity, signed the tested build, received two Apple acceptances and stapled both tickets. GitHub artifact 17061818841 matched SHA-256 ee050c80cabeddac55afcb4d53d79591fe0ddd8ac0d86d9ba6148ad449c4a9a4. The 26,548,365-byte disk image inside matched its checksum, e373a57a1e8841155aeae9bd484d4b3c489bbdba416edfaab38848839965e9dc.

All four jobs passed on the first attempt. The tag points to b68dc70. Release verification confirmed two assets. Both anonymous downloads matched the signed output byte for byte. The independent check with scripts/dmg.sh verify passed for the image, Finder layout, nested signatures and Apple tickets. Gatekeeper accepted the DMG and syspolicy_check accepted the app. Tap PR #12 merged at baab121 with one changed file. The published cask matched scripts/cask.sh. The tap only runs CI for the preview path. The app workflow installed 0.1.1 on a fresh Mac, checked the digest, entitlements and team, and validated the ticket.

The updated README and site use the same public version, release tag, installer URL and digest. The checksum instructions accepted the downloaded image and rejected a damaged copy. The new browser checks caught the old Check Editor action and a mismatched README. All 13 local browser tests passed with the updated copy.

## Summary of Changes

Released 0.1.1 (49) through GitHub Actions using the protected signing environment from ADRs 0041, 0042 and 0059. Verified both Apple submissions, public assets and the clean Homebrew install. Updated the download instructions, editor guidance and validation record. The build 44 exception in ADR 0064 remains limited to 0.1.0.
