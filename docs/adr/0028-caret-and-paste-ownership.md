# 0028. Require a known selection and an owned paste payload

## Status

superseded by 0050

## Date

2026-12-14

## Context

Two missing selections can compare equal. An invalid UTF-16 range can also match itself. A fresh copy made during the final Accessibility checks can replace the paste payload before Command-V is posted.

## Decision

Extend ADRs 0010, 0011 and 0025. Require valid, nonnegative selection bounds below NSNotFound for capture, preflight and paste confirmation. Compare the original location and length on the same control. Keep the change counter returned when the pasteboard was prepared and check it again immediately before posting. Abandon the paste and offer manual copy on ownership loss. Never restore over another owner.

## Consequences

Editors that hide the caret require manual copy. This avoids reading document text. The clipboard and event APIs provide no atomic send, so a change after the final check remains possible. Keep temporary paste optional and never retry an unconfirmed delivery.
