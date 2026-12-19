# 0068. Identify the Grok Bot composer and VS Code editor before pasting

## Status

accepted

## Date

2026-12-19

## Context

The 0.2.0 insertion service found an editable web text area with one selection in Grok Bot and Visual Studio Code. Both advertised writable selected text and a writable value. Direct insertion left the text and caret unchanged in both apps. A second attempt could duplicate a delayed edit. Both apps can put other inputs next to the editor. In VS Code the integrated terminal also advertised a writable selection.

## Decision

Extend [0066](0066-web-editor-paste.md). In the two exact hosts below, require an editable `AXTextArea` inside an `AXWebArea`, a known window, one valid range and the following class names on the focused control.

| Host | Required entries in `AXDOMClassList` |
| --- | --- |
| Grok Bot (`com.anysphere.sand`) | Both `tiptap` and `ProseMirror` |
| Visual Studio Code (`com.microsoft.VSCode`) | Monaco’s `native-edit-context` or `inputarea` |

Reject `xterm-helper-textarea`, missing metadata and unrecognized web inputs in these hosts. Never inspect field contents to identify an editor. Keep the [protection checks](0062-secure-input-and-focused-controls.md) and the existing rules for native fields and other apps.

Show the planned method in [Check Editor](0065-editor-diagnostics.md). When temporary paste is enabled, recheck the original focused control and its eligibility before and after preparing the [clipboard](0011-clipboard-lease.md). Post one Command-V to the original process. Require the expected caret for confirmation. Never retry or send Return.

## Consequences

If the editor changes its markup, the user can choose Copy. This also applies when temporary paste is off or the clipboard cannot be preserved. Clipboard managers may observe a temporary paste. The app discards class names after inspection. See the [live checks](../VALIDATION.md#check-grok-bot-and-visual-studio-code).
