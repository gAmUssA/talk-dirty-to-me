---
# talk-dirty-to-me-4f10
title: Build a notarized Developer ID disk image for direct distribution
status: in-progress
type: task
priority: high
created_at: 2026-12-16T03:40:09Z
updated_at: 2026-12-16T04:30:05Z
---

Keep the preview safe and verify the stable path.

- [x] Confirm available local identities and protected signing inputs.
- [x] Rehearse the production archive, DMG and verification steps.
- [ ] Check the exact signed app and stapled disk image, including Apple acceptance.

Initial inventory found three Apple Distribution and one Apple Development identity. No Developer ID Application identity was available. The main-only signing and homebrew environments have no secrets. The signing environment requires owner review. A local Keychain identity and notarytool profile can support an independent build without changing the hosted gate.

The test disk image opens in Finder with custom bilingual art and the same signed Preview 8 application. The stable app and nested Sparkle components pass an ad hoc re-sign rehearsal. The Mac still reports no valid Developer ID Application identity. Xcode reports that the team Account Holder must complete the operation.

The first Xcode archive stripped the global decoder symbol. The archive target preserves external symbols. The second ARM64 archive passed the complete package check with io.gamov.TalkDirtyToMe. The local preflight exited 2 with the expected missing Developer ID diagnostic and made no Apple submission.

The Apple-independent work passed. The protected and local paths share the nested signer. A disposable rehearsal verified archive extraction, a real mounted installer, signed appcast and restored application after ejection. The production ticket check remains open pending Account Holder issuance of a Developer ID Application identity and notarytool credentials. No public release was requested from the signing environment.
