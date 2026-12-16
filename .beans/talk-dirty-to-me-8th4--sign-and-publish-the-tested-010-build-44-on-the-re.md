---
# talk-dirty-to-me-8th4
title: Sign and publish the tested 0.1.0 build 44 on the release Mac
status: completed
type: task
priority: high
created_at: 2026-12-16T13:10:32Z
updated_at: 2026-12-16T13:29:01Z
---

The owner approved local signing and publication after the protected GitHub job stopped before importing an identity. Keep hosted signing repair separate in talk-dirty-to-me-7kjt. Use the exact tested archive and both Apple submissions. Preserve the installed preview.

- [x] Verify merged source, CI and both archive digests for build 44
- [x] Record the one-release distribution decision
- [x] Verify local Developer ID signing, both Apple tickets and the installed copy
- [x] Compare draft and public release assets against the verified image
- [x] Publish the Homebrew cask via PR and check the installed app in a clean prefix
- [x] Record the version, source, SHA-256 and remaining limitations

The first signing timestamp aged out while Keychain waited for approval, before any Apple submission. Signing the same verified archive immediately after approval worked. Apple accepted the app and the 26,503,254-byte disk image with zero issues. Stapler verified both tickets. Gatekeeper accepted the image and an independent Applications copy. Both Apple logs cover all 14 architecture slices of the seven Mach-O files. The mounted and copied bundles match across 94 files and symlinks. SHA-256 of the stapled DMG is 264dc66091783ffd856ff8cf801fcecd6bc2d030293852b5d5d817bad924c238.

## Summary of Changes

Published [0.1.0 (44)](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0) from 40fdd2e10a0729dbde2aa8a948b7dbb31a643ae2 after local signing. The tag and latest release point to this build. The draft and anonymous public downloads match the signed image and checksum. The DMG has SHA-256 264dc66091783ffd856ff8cf801fcecd6bc2d030293852b5d5d817bad924c238. The public install also passed the distribution policy checks. ADR 0064 records the one-time route.

[Tap PR 11](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/11) merged at 88dacdd. Both hosted preview checks passed and the preview artifact still matches Preview 8. Checked the stable cask before and after merge on the release Mac. A fresh isolated Homebrew prefix and empty cache installed the public version, added the tap and verified the digest. Gatekeeper accepted the installed copy, version 0.1.0 (44), with all 94 files and links matching. The normal Applications folder still has Preview 8.

The isolated prefixes share this Mac. A separate user session and speech trial in the four reporting apps remain manual. This release updates via Homebrew or a new DMG. Hosted signing and an active Sparkle feed remain separate work.
