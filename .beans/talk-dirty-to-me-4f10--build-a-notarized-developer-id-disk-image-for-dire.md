---
# talk-dirty-to-me-4f10
title: Build a notarized Developer ID disk image for direct distribution
status: completed
type: task
priority: high
created_at: 2026-12-16T03:40:09Z
updated_at: 2026-12-16T06:06:43Z
---

Keep the preview safe and verify the stable path.

- [x] Confirm available local identities and protected signing inputs.
- [x] Rehearse the production archive, DMG and verification steps.
- [x] Check the Developer ID signature, team and secure timestamp for the app, all nested components and custom disk image.
- [x] Check the exact signed app and stapled disk image, including Apple acceptance.

Initial inventory found three Apple Distribution and one Apple Development identity. No Developer ID Application identity was available. The main-only signing and homebrew environments have no secrets. The signing environment requires owner review. A local Keychain identity and notarytool profile can support an independent build without changing the hosted gate.

The test disk image opens in Finder with custom bilingual art and the same signed Preview 8 application. The stable app and nested Sparkle components pass an ad hoc re-sign rehearsal. The Mac still reports no valid Developer ID Application identity. Xcode reports that the team Account Holder must complete the operation.

The first Xcode archive stripped the global decoder symbol. The archive target preserves external symbols. The second ARM64 archive passed the complete package check with io.gamov.TalkDirtyToMe. The local preflight exited 2 with the expected missing Developer ID diagnostic and made no Apple submission.

The Apple-independent work passed. The protected and local paths share the nested signer. A disposable rehearsal verified archive extraction, a real mounted installer, signed appcast and restored application after ejection. The production ticket check remains open pending Account Holder issuance of a Developer ID Application identity and notarytool credentials. No public release was requested from the signing environment.

A valid Developer ID Application identity is now present. A separate copy of the stable 0.1.0 build 9 archive passed signing, timestamp and package checks. Its signed-only disk image passed the read-only mount, Finder layout and SHA-256 checks. Apple notarization is a separate step. The first check found no Keychain profile for this app. No credentials were exported.

The mounted app matched all 87 file digests and six links. All seven Mach-O files had the hardened runtime and the same timestamped Developer ID team signature. Gatekeeper reported Unnotarized Developer ID and the release check rejected the image with exit 65 for the missing ticket. The separate 0.1.0 build 10 ZIP passed make verify check-package check-release DISTRIBUTION=stable with 129 core, 75 native and 182 release checks. make check-local-signing still requires an authorized notarytool Keychain profile. No submission or publication took place.

## Summary of Changes

The local Keychain preflight passed. Signed the tested stable 0.1.0 build 10 ZIP from main 3eff153 using the Developer ID identity. Apple accepted both the app and its custom installer with zero reported issues. Stapled and validated both tickets. The app and disk code hashes matched the Apple ticket records. Gatekeeper accepted the image and the extracted app after ejection as Notarized Developer ID. SHA-256 verification passed. The installed preview was untouched. This was a local build under ADR 0059. The separate protected signing job still needs its own credentials before a hosted release.
