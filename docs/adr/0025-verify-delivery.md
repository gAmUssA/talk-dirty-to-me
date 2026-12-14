# 0025. Check protected controls and confirm paste without reading text

## Status

accepted

## Date

2026-12-14

## Context

An AppKit password field’s accessibility cell can carry the secure subrole while its editor reports a plain text area. Posting Command-V provides no acknowledgement. Retrying an uncertain paste risks duplicating text. Reading the full destination to check it would expose unrelated content.

## Decision

Extend ADRs 0010 and 0011. Inspect roles, subroles and protected status up to the window, with a depth bound and per-element messaging timeout. Reject protected input. Use manual copy for failed or cyclic inspection. Distinguish a posted paste from a successful direct write. After the clipboard lease, check the original element, PID and expected UTF-16 caret displacement. Report uncertain delivery only for the most recently finished request. Invalidate that request on new input, cancellation or quit.

## Consequences

No external document contents enter the app. Paste that converts text, moves focus, hides the selection or takes longer than 550 ms can produce a manual recovery prompt after success. The user must inspect the field before copying. The app never sends a second paste automatically.
