---
# talk-dirty-to-me-wy0k
title: Restore dictation when unrelated apps enable secure input
status: completed
type: bug
priority: critical
created_at: 2026-12-16T08:38:04Z
updated_at: 2026-12-16T09:00:01Z
---

A user reports “Dictation is blocked in secure fields” for ordinary fields in Rex, Safari, Telegram and Apple Notes. Keep actual protected fields blocked, including nested and changing focus. Do not collect field text, prompts, recordings or document names.

- [x] Trace every source of the message and reproduce the cross-app failure with synthetic fixtures.
- [x] Fix the shared detection path and preserve protections for real and ambiguous secure targets.
- [x] Verify ordinary editors, terminals, search overlays, focus changes and blocked password cases.
- [x] Document the decision and sign-off checks for a replacement release.

Preview 8 queried IsSecureEventInputEnabled before looking up the foreground control. This Mac reported true and then false during separate read-only checks. Apple documents this as an any-process signal. A regression test against the old guards blocked five verified ordinary controls representing Rex, Safari, Telegram, Notes and Spotlight. No user field was read. A separate duplicate-start path also shared the secure-field message. Build 40 was canceled while awaiting signing approval so the fix can land before publication.

The detector now reads the current control before deciding how to use the global flag. Verified ordinary fields need a standard text role, valid selection or a permitted range omission and a containing window while the flag is active. An identified protected field or parent always blocks. Unresolved Secure Input has its own diagnostic. The original signal is carried through delivery and confirmation. An app switch during capture cannot downgrade that protection to Copy.

An isolated WKWebView loading Tests/Manual/Editor.html exposed an additional false positive. Both the read-only input and normal editors reported writable selected text and no editable flag. Only the read-only input returned false for whether AXValue could be set. The first candidate therefore reported a read-only web field as a verified editor under Secure Input. Stopped the local build before Apple submission. Add a targeted WebKit regression and repeat the fixture with ordinary text, rich text, the read-only input and the empty secure field.

The old WebKit decision failed four assertions for read-only text and text areas. After the targeted check, 137 core tests passed with warnings as errors. A separate native WKWebView fixture confirmed both text areas, a rich editor, read-only input, explicit password block and recovery after leaving the password field under both simulated signal values. Native AppKit fixtures exercised direct insertion, Spotlight and terminal delivery with both values. Passwords, incomplete evidence under Secure Input, changes during inspection and changes around paste did not offer a new copy. Preview integration passed 73 tests. The live microphone and real third-party windows remain in talk-dirty-to-me-c2hd.

Documented the detection boundary in ADR 0062 and added manual and automated checks to docs/VALIDATION.md. The first stable release notes include both fixes. Checked 91 local documentation links. Stable integration passed 75 tests. Publication is tracked separately in talk-dirty-to-me-7kjt.

## Summary of Changes

Use the current control and its ancestors to identify protected fields. Treat system-wide Secure Event Input as a requirement for stronger evidence. Block transitions before delivery and confirmation. Distinguish unresolved focus from password fields and prevent WebKit read-only controls from advertising editable selections. Tests use in-process controls and private pasteboards. No permission, preference, clipboard history or keyboard protection setting was changed.
