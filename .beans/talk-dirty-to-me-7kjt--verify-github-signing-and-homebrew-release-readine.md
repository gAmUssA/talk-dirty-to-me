---
# talk-dirty-to-me-7kjt
title: Verify GitHub signing and Homebrew release readiness
status: in-progress
type: task
priority: normal
created_at: 2026-12-16T06:28:20Z
updated_at: 2026-12-16T06:34:09Z
---

Confirm the approved signing setup for the first hosted stable build using ADRs 0041, 0042 and 0059. Keep credential values and notarization logs out of the repository.

- [x] Inspect environment names, deployment restrictions and matching team metadata.
- [x] Verify the proposed release version, source and cask contracts against main.
- [x] Confirm that the companion tap has a dedicated credential in the Homebrew environment.
- [ ] Verify the protected signing run and both Apple submissions.
- [ ] Verify the public release, matching cask digest and clean install after approval.

All five expected Apple secret names are present in the signing environment. The repository team ID matches the notarized test build. Both deployment environments allow only main. Signing requires owner review. These checks prove configuration presence only.

The current main commit 3eff153 passed the Mac and site push jobs. The 0.1.0 release notes assembled from 23 fragments. No tag, draft or stable release occupies that version. Homebrew parsed a cask rendered with the local notarized test image digest. The version, URL, architecture, deployment target, app and conflict with Preview passed. A hosted run must use its own exact DMG digest. The public companion tap allows squash merges and contains the preview only. The Homebrew token has not been configured.

Offline checks passed for notarization (37), publishing (32) and release metadata (22). scripts/release-notes.sh 0.1.0 produced an earlier preview note about history that conflicts with the new optional History feature in ADR 0058. Before publication clarify changelog.d/bilingual-preview.md and the conditional Sparkle wording in changelog.d/stable-installer.md. No updater signing pair was configured at preflight. The Mac app manual workflow has no separate signing-only mode. The hosted credential values remain untested until owner review and the actual protected run.

The owner added HOMEBREW_TAP_TOKEN in the protected Homebrew environment. Its value and permissions remain private. The release workflow will confirm access before publishing the DMG.

Rehearsed the stable notes with scripts/release-notes.sh 0.1.0. The 23 fragments now explain the switch from the Homebrew preview and the default History setting. Removed outdated preview instructions and clarified that the signed update feed is optional.
