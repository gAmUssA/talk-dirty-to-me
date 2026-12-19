---
# talk-dirty-to-me-hhks
title: Fix failed insertion in Grok Bot and Visual Studio Code
status: completed
type: bug
priority: high
created_at: 2026-12-18T17:58:36Z
updated_at: 2026-12-19T15:41:10Z
---

A user on Talk Dirty to Me 0.1.3 (59) and macOS 27.0.1 saw an unconfirmed insertion warning in the Grok chat field. No text appeared before the user could copy. The diagnostic reported Direct insertion, Web editor, Single range and Secure Input off. At the time, the exact host and field were unknown. The user asked to defer this investigation until after the model work.

- [x] Reproduce in an isolated draft or fixture and identify the host and editor capabilities.
- [x] Distinguish an available delivery path from a confirmed write in the diagnostic.
- [x] Verify the correction with the failing field and control cases. Preserve secure-field checks, target checks and manual Copy when the result is ambiguous. Do not retry uncertain writes automatically.

Reproduced by the user in Grok Bot and Visual Studio Code on 0.2.0 (64). VS Code also reported Direct insertion, Web editor, Single range, Secure Input off.

Live baseline on macOS 27.0.1 with the shipping insertion service and synthetic input. Grok Bot 1.13.1 (com.anysphere.sand, empty Tiptap ProseMirror composer) and VS Code 1.150.0 (com.microsoft.VSCode, isolated Monaco file) both reported Web editor, Single range, Secure Input off, Direct insertion. Each returned the exact warning without moving the caret or changing the text. The integrated terminal in the VS Code fixture used a distinct xterm helper. Grok Bot also exposes a second text area.

ADR 0068 (docs/adr/0068-grok-vscode-insertion.md) limits the new route to Tiptap ProseMirror in Grok Bot and Monaco in VS Code. Check Editor, the recording preview and the two delivery checks use the same editor evidence. Three original delivery tests failed with the expanded matrix on the old service. Three native UI checks failed with the previous report and settings copy. Eleven focused Swift tests and four native checks now pass, including an unconfirmed single paste, a changed renderer, the clipboard setting and a protected clipboard item. The expanded report now says Planned delivery. No recordings, field contents or app names appear in a report.

A local probe built from the candidate used the real Grok Bot composer after checking an empty paragraph, both editor-empty markers, zero selection and foreground identity. A protected clipboard first prevented any paste. With an ordinary copy, one targeted paste inserted the exact bilingual phrase once, the expected caret was confirmed, and the warning callback stayed silent. The probe removed only its verified text, confirmed the empty composer again and restored focus. The opt-out check chose Copy and left the clipboard unchanged. No message was sent and no microphone was used.

In VS Code, a paste trial inserted one phrase into a blank test file. The candidate then replaced only the selected middle word in a three-word fixture in a separate profile. Both saved files matched the expected bytes at the time of the check. Undo restored the selection fixture. No warning followed. Turning off temporary paste offered Copy and left the field and clipboard unchanged.

Follow-up guard check. Editable groups and whole web areas could qualify as custom editors without a text area. The test reproduced this in both hosts. Require the same positive text area evidence for each web path.

## Summary of Changes

Recognize the Grok Bot message area and VS Code editor before choosing temporary paste. The app checks the original destination again, pastes at most once and leaves Copy available if it cannot confirm the result. The report labels the planned method. The new tests reject writable web wrappers and integrated terminals. See [ADR 0068](../docs/adr/0068-grok-vscode-insertion.md) and [the manual checks](../docs/VALIDATION.md#check-grok-bot-and-visual-studio-code).

The live checks used synthetic text. The original service left both destinations blank. A single temporary paste succeeded in each app. Local checks passed for the core library, preview and stable apps, packaging and release scripts. The focused suite passed all 11 tests after expanding the wrapper cases.
