# 0077. Use temporary paste in verified Brave web fields

## Status

accepted

## Date

2026-12-28

## Context

In a disposable Brave profile, four direct writes to a text area and a rich editor left both fields empty. The page received no input events. In four trials using a private pasteboard and simulated paste events, each field received the test phrase once and the app confirmed the new caret. These trials did not exercise the system clipboard.

## Decision

Extend [the web editor rule](0066-web-editor-paste.md) to the exact bundle identifier `com.brave.Browser`. Require an editable text control inside a verified web area, the same window and a single selection. Leave the address bar, other native fields, helper processes and other browser editions unchanged.

Check Editor, recording and delivery share the same decision. When temporary paste is enabled, recheck the destination after [staging the clipboard](0011-clipboard-lease.md) and send one paste. Never retry an uncertain write. When disabled, offer Copy.

## Consequences

Clipboard managers may retain the phrase. If the clipboard cannot be preserved or focus changes, delivery falls back to Copy when safe. The [browser readiness list](0076-browser-dictation-readiness.md) does not grant paste access.
