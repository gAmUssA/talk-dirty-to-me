---
# talk-dirty-to-me-ls4g
title: Make Claude Desktop dictation reliable in web editors
status: completed
type: bug
priority: high
created_at: 2026-12-18T04:12:57Z
updated_at: 2026-12-18T04:50:12Z
---

A 0.1.2 (54) user on macOS 27.0.1 saw an insertion error in Claude Desktop. The report says Direct insertion, Web editor, Single range, Secure Input off. Rex and Codex in Rex still work.

- [x] Trace direct delivery and reproduce the failure using disposable text.
- [x] Cover the failing web editor, consent, focus, secure fields and duplicate prevention.
- [x] Fix delivery and keep diagnostics, recovery and existing routes consistent.
- [x] Verify the change on macOS and document the decision and remaining limits.

The user confirmed that no text appeared. The 147 baseline core tests passed. A read-only check of installed Claude Desktop 19.39161.1 reproduced the exact 0.1.2 classification. The window and AXTextArea were stable. Both setters were reported available and explicit editability was absent. The six focused tests failed before the fix. They also exposed an allowed route change if the same element loses its AXWebArea before writing or while the clipboard is prepared.

The first code change recognizes only com.anthropic.claudefordesktop for Claude and selects the existing verified web paste path before writing. The six focused tests now pass. A read-only check on the installed app predicted temporary paste. Check Editor, recording preview and the delivery service use the same captured capability. A changed web context between checks stops the write. A separate-process nonpersistent WebKit fixture verified the exact text at a blank caret and two selected ranges, including rich text, restored its private clipboard, and refused protected and read-only targets.

An offline Google Chrome 159.0.8154.113 profile reproduced the symptom in two text areas, a rich editor and an empty message field. Direct writes returned AX success, left the caret unchanged and produced zero input events. Red tests for Chrome exposed the same incorrect plan. The exception now uses exact bundle IDs for Safari, Claude Desktop and stable Chrome. Other Chromium apps, native controls and Rex keep their previous paths. I stopped a Claude check before writing when the starting composer could not be verified empty.

All seven focused tests now pass, including a Rex regression that failed when a web wrapper changed on the same terminal pane. Only a change in the web paste rule now invalidates the control. On macOS 27.0.1, the offline Chrome profile received one input event per editable field from a single targeted Command-V. Both selection replacements preserved the surrounding words. Chrome used nonbreaking spacing at the bold boundary. The blank composer, both text areas and the selected rich text contained the literal bilingual phrase. Each paste confirmed, released the clipboard and sent no Return. The protected and read-only fields stayed unchanged. The first native run passed 80 preview tests including the report for this field. Claude’s New Chat opened a distinct control that did not pass the empty-draft check. No sample or cleanup keystrokes were sent there.

On a user-prepared blank Claude Desktop chat, the 0.1.2 service returned the unconfirmed warning and the field stayed empty. The candidate predicted temporary paste, posted one Command-V and inserted the exact bilingual synthetic text once. No paste warning was observed. The first cleanup check was inconclusive. A second read-only check verified the draft was empty and contained no sample. No message was sent or recording made. The real SwiftUI toggle and app report now have regression tests. The toggle test failed with the old control, then passed using the native switch.

## Summary of Changes

Claude Desktop and Chrome now share Safari’s temporary-paste decision for verified web fields. A switch in web delivery during capture stops the edit. Opting out keeps Copy, and the native and terminal paths retain their behavior. ADR 0066 documents the scope and validation procedure. All 150 core tests, the focused Privacy switch test, editor report and recording preview checks, and Swift lint passed. Chrome and Claude were checked with synthetic text. Recognition and microphone input were outside the live check.
