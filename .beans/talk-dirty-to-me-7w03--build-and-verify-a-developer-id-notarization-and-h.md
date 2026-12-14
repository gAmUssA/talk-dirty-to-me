---
# talk-dirty-to-me-7w03
title: Build and verify a Developer ID, notarization and Homebrew release pipeline
status: completed
type: feature
priority: normal
created_at: 2026-12-14T15:24:06Z
updated_at: 2026-12-14T15:56:02Z
---

Provide a verified Mac installer via GitHub Releases and Homebrew using the same signed app. Keep credentials out of untrusted builds and unpublished output out of release listings.

- [x] Identify publishing destinations, available credentials and CI toolchain
- [x] Record the release, credential and Homebrew contracts
- [x] Implement isolated CI, signing, notarization and disk image packaging
- [x] Implement versioned GitHub release and verified Homebrew installation
- [x] Test success and failure paths including a real local disk image
- [x] Document and verify readiness and any external prerequisites

## Boundaries

A reviewed Git commit and stable release version supply the build number, Info.plist, release notes and artifact names. Xcode and Make produce the locally signed arm64 app. The signing job alone re-signs a verified copy and passes a stapled disk image to GitHub Releases. The cask writer derives the URL and checksum from the same published bytes. CI and local rehearsal validate scripts, app metadata, the mounted image and the cask. Local ad hoc builds remain separate. Check with make verify check-package, make check-release and make dmg, then the protected release jobs when credentials are configured.

The project directory has no origin. GitHub shows no matching source or tap under the signed-in owner, and this machine has no usable Developer ID Application identity. Signing must fail closed without credentials.

## Preflight

The xcode-27 hosted image includes Xcode 27.2, macOS 27.2 SDK, jq and Homebrew. Test build 0.7.2 (42) round-tripped its version. The read-only preview mounted and passed codesign, resource, entitlements and SHA-256 checks. Ad hoc code failed the Developer ID certificate requirement. Plan for private signing secrets in the signing environment. Proposed repository and tap names follow the existing owner convention. No public repositories created.

Both public repositories now exist with main as default branch. The signing environment requires owner review and only permits main. The tap environment permits main. No credentials were stored. The tap instructions PR merged and its main branch matches the confirmed merge.

See [ADR 0041](../docs/adr/0041-macos-distribution.md) and [ADR 0042](../docs/adr/0042-release-and-cask.md). Clean source build passed both Swift linters, 61 Swift package tests and 28 native tests. The local disk image and 62 offline release checks passed, including real Homebrew parsing and Apple identity rejection. External API fixtures check the release and tap contracts.

## Summary of Changes

The manual stable release checks main, validates the archive, signs the app and disk image, requires Apple acceptance twice, verifies downloaded bytes and installs the published cask on a clean runner. The protected GitHub environments are configured without credentials. Local tests passed on a clean source copy. Production Apple and GitHub publication remain gated pending credentials.
