# 0074. Verify the ChatGPT Mac composer through its window

## Status

accepted

## Date

2026-12-25

## Context

In the ChatGPT Mac app, the focused message box was 33 or 35 parent links below its window. The 32-link protection check in [0049](0049-spotlight-focus.md) ended early and 0.3.0 offered Copy. Stopping at a web area could miss a protected ancestor. A matching [isolated Chromium editor](../VALIDATION.md#chatgpt-mac-composer) also accepted a selected-text write without inserting text.

## Decision

Supersede [0049](0049-spotlight-focus.md) for the depth limit only. Keep Spotlight’s system-focus priority, ownership checks and the [focus and selection rules](0069-editor-readiness.md). Keep the 32-parent limit except for a focused `AXTextArea` in `com.openai.codex`. For that control, require a window and inspect up to 64 parents. Paths longer than 32 must include an `AXWebArea`. Check every ancestor for protection. Reject cycles, foreign owners, failed reads and incomplete paths.

Extend [0068](0068-grok-vscode-insertion.md). For ChatGPT web fields require an editable text area with both `ProseMirror` and `ProseMirror-focused` on the focused control. Reject `xterm-helper-textarea`. Check Editor, recording and delivery use the same decision. With temporary paste enabled, recheck the target before and after staging the clipboard, send one Command-V and check the resulting caret. Never retry a write or press Return. With paste off, offer Copy.

## Consequences

Deeper chats can qualify without searching the page or reading messages. A changed editor class or an unverified path can still require Copy. The existing [clipboard lease](0011-clipboard-lease.md) restores the clipboard unless it changes. Clipboard managers may retain the text.
