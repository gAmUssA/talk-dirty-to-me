---
# talk-dirty-to-me-hc4l
title: Deliver dictation to verified Safari page editors
status: completed
type: bug
priority: high
created_at: 2026-12-16T09:08:15Z
updated_at: 2026-12-16T09:16:20Z
---

A synthetic WKWebView reported direct replacement was supported but never changed the control. This leaves one of the reported destinations unusable even after checking the field correctly.

- [x] Reproduce the write from a separate process against the local editor fixture
- [x] Add regression coverage for Safari, other editors and protected controls
- [x] Apply the temporary paste setting to verified Safari web text inputs
- [x] Validate delivery, manual copy, cancellation, protection and native builds
- [x] Record the boundary in an ADR and update validation and release notes

## Summary of Changes

The Safari page adapter now uses the existing temporary paste preference for verified web fields. Native fields retain direct insertion. Unsupported editing evidence and protected controls cannot start a paste. ADR 0063 records the choice.

Two regression tests initially recorded 15 failures. Three Safari tests and seven related Secure Input tests passed with the fix. The full local run passed 140 core, 73 preview, 75 stable and 182 release checks. A separate process checked an isolated WebKit fixture with the production resolver and a private pasteboard. The original direct writes reported success without a change. Routing the paste event to the WebKit Services receiver replaced each selection once, confirmed each caret and restored the previous clipboard. The rich editor kept the surrounding bold brackets. The new phrase was plain text. Actual Safari shortcut delivery remains in the consented live trial tracked in talk-dirty-to-me-c2hd.
