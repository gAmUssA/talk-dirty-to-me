---
# talk-dirty-to-me-btlo
title: Recognize the focused ChatGPT editor without guessing a target
status: completed
type: bug
priority: high
created_at: 2026-12-25T23:39:05Z
updated_at: 2026-12-25T23:59:18Z
---

Talk Dirty to Me 0.3.0 (82) on macOS 27.0.1 reports Copy only with Editor details unavailable in ChatGPT. Preserve private fields, target identity checks and the copy fallback.

- [x] Reproduce the decision on the installed app or a faithful isolated case without capturing a conversation.
- [x] Exercise the failure and adjacent protected, read-only and changed-focus cases in tests.
- [x] Correct the verified cause in the shared inspection path and record any architectural decision.
- [x] Validate the result on macOS, run repository checks and document remaining limits.

## Evidence

A read-only check of the installed ChatGPT 26.1215.61830 (`com.openai.codex`) found a focused AXTextArea with ProseMirror and ProseMirror-focused, writable selected text and value, one range, AXWebArea at parent 27 and the active window at parent 35. The 0.3.0 protection walk stops after 32. A matching fixture returned `.unavailable(.inaccessible)`, the reported reason. A separate system-wide query from a command-line test helper returned cannotComplete. Keep that error distinct from an absent attribute. No text, window titles or clipboard contents were collected.

Before the fix, `swift test -Xswiftc -warnings-as-errors --filter chatGPT` failed with five issues. The 35- and 64-parent composers had no resolved editor. Protected parents beyond 32 also returned unknown. The expanded tests cover disabled and read-only controls, conflicting selectors, other hosts, cycles, foreign parents, missing metadata, a changed window, Secure Input, terminal substitution, clipboard recovery and no repeated paste. The first corrected run passed all 50 focused tests.

[ADR 0074](../docs/adr/0074-chatgpt-composer.md) records the scoped depth change and paste decision. With AppKit initialized, both focus queries succeeded. The same ChatGPT main conversation had 33 parents to its active window. The original code reported inaccessible and captured Copy only. The patched path chose temporary paste, or Copy when disabled. This check was read-only. A separate truncated-path regression now requires a window even when the web ancestor is missing from a short path.

## Summary of Changes

Fixed editor detection in the main ChatGPT Mac conversation. Check Editor and dictation now use the same focused text area and protected path checks, and respect Allow temporary paste. Unknown web controls still fall back to Copy. Added regression tests, the Privacy explanation and [validation steps](../docs/VALIDATION.md#chatgpt-mac-composer).

Local checks passed with 200 core, 94 preview, 96 stable and 187 release checks. Both app packages and local disk images passed verification. Lint and diagnostics passed. In an offline Chromium fixture a direct write returned success with no inserted text. Six simulated pastes through a private pasteboard each inserted once, confirmed the caret and restored the pasteboard. ChatGPT was inspected read-only. Delivery into an actual chat remains untested.
