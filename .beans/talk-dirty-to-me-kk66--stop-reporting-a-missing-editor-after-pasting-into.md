---
# talk-dirty-to-me-kk66
title: Stop reporting a missing editor after pasting into Rex
status: completed
type: bug
priority: high
created_at: 2026-12-15T14:45:25Z
updated_at: 2026-12-15T15:00:16Z
---

A live test identified Rex correctly and inserted the phrase. The app then showed a missing-editor error. Keep confirmed, blocked and uncertain delivery distinct without retrying a paste.

- [x] Trace where the message follows a successful paste and reproduce it.
- [x] Fix the feedback and cover terminal, protected, stale and unavailable targets.
- [x] Verify with isolated native and package checks, record a safe live validation path and document any contract change.

A live Rex dictation reached the correct pane and then showed an editor warning. With a private pasteboard and intercepted events, the new regression produced three failures in the existing code. A backward caret, a larger than expected advance and an omitted range after the paste all took the persistent failure path. This reproduces the symptom without reading terminal output. The live pane’s exact Accessibility response remains unknown.

The captured destination now distinguishes a terminal pane from a search field. After sending Command-V, a matching pane with inconclusive caret movement retains the pending phrase without updating the panel. Moved or unavailable focus asks for a brief check of the original pane. No changes to validation before posting, direct insertion, clipboard ownership, secure input or the requirement for exact confirmation before Copy Last.

The 37 focused tests passed, including protected input after posting and the unchanged editor checks. Five local AppKit launches combined the live Accessibility resolver for the test process, a temporary read-only text view, private pasteboard, intercepted Command-V and the app’s own output state. A wrapped cursor, unchanged cursor, existing notice, changed pane and expected movement each produced one line with no automatic Return. This stand-in did not access a real Rex pane.

## Summary of Changes

Separated the terminal pane’s identity from its reported caret after a paste. The same pane can now redraw without an editor warning. Copy Text and Discard Text remain available for uncertain input, and a lost pane gets a short reminder to check the original destination. The app never retries a paste. ADR 0056 records the feedback contract and the validation guide covers a wrapped line and a pane change.

The release checks passed 110 core tests, 58 native tests and 67 packaging checks. Swift formatting, lint, workflow checks and all 19 release fragments passed. The five isolated AppKit runs verified a single key pair, the original pane, recovery state and clipboard restoration. A fresh microphone-to-Rex run with the new build still needs the interactive user session.
