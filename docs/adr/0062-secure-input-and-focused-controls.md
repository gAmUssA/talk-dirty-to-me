# 0062. Distinguish Secure Event Input from a protected editor

## Status

accepted

## Date

2026-12-16

## Context

Preview 8 refused ordinary dictation in Rex, Safari, Telegram and Notes before inspecting focus. [Secure Event Input](https://developer.apple.com/library/archive/technotes/tn2150/_index.html) can remain active while the application that requested it is in the background. Apple provides [no supported way to identify the owner](https://developer.apple.com/forums/thread/848711). A process lookup cannot establish whether a particular field is protected.

## Decision

Extend [0010](0010-focus-and-insertion.md), [0025](0025-verify-delivery.md) and [0057](0057-editor-confirmation.md). Check Editor and recording use the same focus inspection. A [secure role or subrole](https://developer.apple.com/documentation/applicationservices/kaxsecuretextfieldsubrole) or protected content on the control or an ancestor always blocks dictation.

While the system signal stays on, require a resolved standard text control in a window. Keep the selection, ownership, nested focus, Spotlight and terminal rules. A generic container, missing permission or failed inspection cannot start a recording or offer a new copy. Explain that the field could not be verified. Ordinary manual recovery still works when the signal stays off.

WebKit can advertise a writable selection for a read-only input. For a standard text control inside a web area with no explicit editability flag, also ask whether its value is settable. An explicit negative answer makes the field read-only. Never read or replace the whole value.

Sample the signal around inspection and when rechecking focus. Bind its state to the captured editor and compare again before writing, before posting a paste and at confirmation. If it changes, stop. Never resend, recover or save an unconfirmed protected result. Leave the system setting untouched.

## Consequences

An unrelated process can keep Secure Input active without making every ordinary field unusable. A change in the signal can discard an otherwise valid dictation. The samples cannot detect changes entirely between reads. A terminal can hide a prompt while continuing to report an ordinary pane. Avoid dictating secrets. The detector reads no field text, keystrokes or window titles.
