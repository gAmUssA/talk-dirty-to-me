---
# talk-dirty-to-me-leg6
title: Explain Check Editor failures and let users copy a private report
status: completed
type: feature
priority: normal
created_at: 2026-12-16T16:26:16Z
updated_at: 2026-12-16T17:03:56Z
---

Make the 0.1.1 editor checks actionable in Rex, Safari, Telegram and Apple Notes. Keep the existing password, focus, clipboard and recovery protections. Follow up on the system Secure Input case from talk-dirty-to-me-wy0k and Safari delivery in talk-dirty-to-me-hc4l.

- [x] Trace failure reasons, delivery and clipboard ownership. Record the privacy contract in an ADR.
- [x] Cover the diagnostic model, exact reasons and safe output with targeted tests.
- [x] Show guidance and offer manual report copy without losing pending dictation.
- [x] Exercise the editor matrix, password and focus changes using controlled fixtures and available live apps.
- [x] Verify the native UI, private clipboard behavior, preview, stable build, release checks and documentation.

Baseline at 2a78281. Only NativeEditorTests failed, with 132 failed assertions under a locked desktop. A separate hidden AppKit fixture had a first responder but no key window and received AXApplication instead of a focused editor. Keep the original checks intact and verify on an unlocked desktop. No personal field or clipboard content was read.

## Contract map

EditorFocus and ForegroundEditor produce a single focus decision. TextInsertionService preserves the reason for Check Editor and retains the existing EditorCheck, Destination, recording, focus validation and confirmation contracts. Run make core-test.

DictationCoordinator owns the manual inspection, and Feedback, the waveform menu and the nonactivating panel consume it. The user can review fixed diagnostic facts before explicitly copying them. App labels stay local. The clipboard writer also serves Copy Text, Copy Last and History. A report must never cancel a paste, consume pending text or enter History. Run make integration-test for both distributions and exercise the mounted controls.

The README, validation guide, changelog and ADR document this path. No storage schema, permission prompt, release credential or workflow changes.

[ADR 0065](../docs/adr/0065-editor-diagnostics.md) records the one-inspection and explicit-copy contract. The unchanged baseline stable build passed all 75 native integration tests.

The first 15 focused Swift tests passed. Integrated checks accepted only numeric versions, kept app labels out of the report, retained the cause of Secure Input blocks and rejected stale or unreviewed copies. The menu preserved the pending transcript, Copy Last and History on an isolated pasteboard.

The stable native suite passed all 81 tests, including mounted light and dark editor panels. The preview matched the copied bytes, the panel stayed non-key, and granting access brought back the original pending copy action.

While checking copy isolation, I found that ClipboardLease.copy could interrupt an in-flight paste if a caller missed its guard. The clipboard writer serves TextInsertionService.copy, which the coordinator uses for reports, pending text, Copy Last and History. Refuse an overlapping explicit copy at the writer and leave the active clipboard restoration intact. Check with a private pasteboard through the public service and make core-test. This reinforces ADR 0011 within ADR 0065.

The clipboard regression exposed five failed assertions before the guard. With the guard in place, 51 editor and clipboard tests passed. The preview and stable integration suites passed 79 and 81 tests, both disk images mounted, and 182 release checks and 13 browser tests passed. A process-only probe recognized the installed Rex, Safari, Telegram and Notes application identities and rejected simulated foreground mismatches. The locked desktop prevents a live field and speech trial. It remains tracked separately in the local consent checklist.

After unlock, all 147 core tests passed twice, including every original AppKit assertion and the new direct, search, terminal and password checks. The first isolated WebKit runs had an unconfirmed paste and intermittent startup focus. Once the fixture requested its Accessibility windows and waited for the test field, three consecutive runs confirmed nine exact bilingual edits with private clipboard restoration. Read-only and protected controls stayed unchanged. Only app identification used the four running applications. Live microphone and personal editor trials remain a separate consented check.

The final preview passed 79 native tests. The final stable run passed 147 core tests, 81 native tests and 182 release checks. Both DMGs passed mounting and checksum verification. The 13 browser tests passed, and all 142 local documentation references resolved. Four tests failed as expected with the report safeguards removed in temporary copies and passed with the production sources restored. Strict Swift and release lint passed.

## Summary of Changes

Check Editor now shows the predicted delivery method or the reason that verification failed. A separate preview and explicit copy action share fixed facts and version numbers. Names, cursor offsets and personal content stay out of the report. An overlapping clipboard write cannot cancel a paste. The menu and nonactivating panel preserve pending dictation, Copy Last and History.

ADR 0065 records the contract. The validation guide distinguishes process identification, automated AppKit and WebKit checks and a live microphone trial in each application. The latter remains on the separate consent checklist.
