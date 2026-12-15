---
# talk-dirty-to-me-dolu
title: Show the destination and keep pending dictation recoverable
status: in-progress
type: feature
priority: high
created_at: 2026-12-15T07:11:24Z
updated_at: 2026-12-15T07:21:33Z
---

Help users see where dictation will go and keep an undelivered phrase available if a subsequent recording fails. Ship and verify the next development preview.

- [x] Reproduce the lost pending text and cover cancellation, secure fields, permission and copy failures
- [x] Make Check Editor available with pending text and separate discarding from cancellation
- [x] Show the captured app and intended insertion method while recording with an accessible time warning
- [x] Document the destination and recovery contracts and verify the native experience
- [ ] Verify the combined changes, publish the development preview, validate Homebrew and the public page

The original native code failed four assertions covering blocked and interrupted attempts. After separating pending text from message dismissal, all 38 integration tests passed. The clipboard test used a private pasteboard. A separate three-test Swift run checked the captured editor plan, Spotlight and terminal pane routing.

ADR 0052 records the pending slot and destination plan. Three focused Swift tests passed. All 40 native tests and both Swift linters passed. The nonactivating panel kept its original key window. Inspected the opaque panel at full size with Rex, Visual Studio Code, Copy only and Practice. Added a VoiceOver announcement when the last ten seconds start.
