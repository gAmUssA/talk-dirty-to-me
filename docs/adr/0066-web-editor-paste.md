# 0066. Choose temporary paste before editing Claude Desktop and Chrome web fields

## Status

accepted

## Date

2026-12-18

## Context

Talk Dirty to Me 0.1.2 found a web editor with a single selection in Claude Desktop. Both the selected text and value appeared writable. In a separate blank chat, direct insertion left the composer empty. One targeted paste inserted the exact test phrase. In an offline Chrome profile, replacing `AXSelectedText` returned success in two text areas, a rich editor and a blank message box. No field changed or emitted an input event. Trying another write after an ambiguous result could duplicate a dictation.

## Decision

Extend [the Safari rule](0063-safari-page-insertion.md) to the exact bundle identifiers `com.anthropic.claudefordesktop` and `com.google.Chrome`. Apply it only to a standard text control inside an `AXWebArea` with an identified window, one valid selection and evidence that the field itself is editable. Keep [protected field and Secure Input checks](0062-secure-input-and-focused-controls.md).

Use the same decision for [Check Editor](0065-editor-diagnostics.md), the recording preview and delivery. With temporary paste enabled, use the [clipboard lease](0011-clipboard-lease.md) and send one Command-V to the original process. With it off, offer Copy. Recheck the web context along with the control, window and selection before writing and after preparing the clipboard. Stop if the destination changes. Check the [resulting caret](0057-editor-confirmation.md) without reading the text or retrying the write.

## Consequences

Web fields in these apps require a clipboard the app can safely preserve. Clipboard managers can retain a pasted phrase. A rich editor may adjust spaces or formatting. Native controls, other browsers and other Electron apps keep their existing delivery rules. Extend the list only after reproducing the failure in the host and checking its paste behavior.
