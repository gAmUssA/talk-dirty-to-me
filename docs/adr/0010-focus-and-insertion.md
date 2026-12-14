# 0010. Bind insertion to the original editable field

## Status

accepted

## Date

2026-12-14

## Context

Voice input can take several seconds. The person may switch workspaces, move the caret, or enter a secure field during inference. Keystroke injection into whichever app currently has focus can disclose private text.

## Decision

Before recording, check secure input and capture the foreground process, AX element and exposed selection range. Block known secure fields. Recheck before delivery and before a targeted paste. Prefer AXSelectedText replacement. Offer manual copying for missing access, changed focus, unknown roles or inconclusive delivery. Never retry an ambiguous write.

## Consequences

Accessibility permission is optional for transcription. Some editors will require manual copy. Direct replacement avoids moving focus or overwriting the clipboard. New adapters must apply the same checks.
