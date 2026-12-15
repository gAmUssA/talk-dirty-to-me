---
# talk-dirty-to-me-dolu
title: Show the destination and keep pending dictation recoverable
status: completed
type: feature
priority: high
created_at: 2026-12-15T07:11:24Z
updated_at: 2026-12-15T09:16:20Z
---

Help users see where dictation will go and keep an undelivered phrase available if a subsequent recording fails. Ship and verify the next development preview.

- [x] Reproduce the lost pending text and cover cancellation, secure fields, permission and copy failures
- [x] Make Check Editor available with pending text and separate discarding from cancellation
- [x] Show the captured app and intended insertion method while recording with an accessible time warning
- [x] Document the destination and recovery contracts and verify the native experience
- [x] Verify the combined changes, publish the development preview, validate Homebrew and the public page

The original native code failed four assertions covering blocked and interrupted attempts. After separating pending text from message dismissal, all 38 integration tests passed. The clipboard test used a private pasteboard. A separate three-test Swift run checked the captured editor plan, Spotlight and terminal pane routing.

ADR 0052 records the pending slot and destination plan. Three focused Swift tests passed. All 40 native tests and both Swift linters passed. The nonactivating panel kept its original key window. Inspected the opaque panel at full size with Rex, Visual Studio Code, Copy only and Practice. Added a VoiceOver announcement when the last ten seconds start.

## Summary of Changes

[App PR 9](https://github.com/gAmUssA/talk-dirty-to-me/pull/9) added the destination indicator, final ten-second warning and pending text recovery. Copy Last, vocabulary, named profiles and bilingual setup shipped alongside them. ADRs 0052–0055 record the behavior. The settings readers from Previews 1–4 passed all eight upgrade and rollback cases using isolated data.

Local checks and both Mac builds passed 107 core tests, 55 native tests and 67 release checks. [Preview 5](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.5) points to 76ed6ee. [Homebrew PR 6](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/6) and its main branch run both passed clean installations on hosted Mac runners. The public download, cask and Actions artifact matched the signed image. Gatekeeper rejected this unnotarized Apple Development build. See docs/VALIDATION.md for the live checks that still require consent.

Checked the public release page and all 11 external destinations from the product page. The new spelling example passed the 11 browser tests, WebKit checks at 13 widths and a separate 121-width layout sweep. The sweep originally caught three layouts where the spelling toggle moved. The Homebrew install heading had no anchor in the published release, so [tap PR 7](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/7) puts the compatibility warning directly in the cask and README.
