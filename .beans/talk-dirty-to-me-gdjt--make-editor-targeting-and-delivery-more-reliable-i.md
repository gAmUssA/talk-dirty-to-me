---
# talk-dirty-to-me-gdjt
title: Make editor targeting and delivery more reliable in Preview 8
status: completed
type: feature
priority: high
created_at: 2026-12-16T00:05:19Z
updated_at: 2026-12-16T00:13:25Z
---

Harden macOS editor recognition and confirmation without writing to a different field or retrying a paste. Live follow-up stays in c2hd.

- [x] Reproduce gaps in the current resolver and feedback with deterministic fixtures.
- [x] Improve focus resolution and delivery for supported apps while preserving protected fields and Copy.
- [x] Cover changed focus, terminal, Spotlight and editor cases with native tests and verify the user-facing result.
- [x] Document the contract, test evidence and live checks.

The original EditorFocusTests suite with three new regression tests and a stale-window assertion failed with 21 issues on the Preview 7 resolver. It stopped after one wrapper and could prefer a stale app field over a second or secure system field.

An AppKit test reproduced a false direct-insertion warning when a real NSTextView accepted the text and one observation still showed the old caret. The app now makes one delayed read only for a successful direct write with an unchanged range. Isolating the post-write observation from other windows fixed a test-order conflict. make core-test passed 114 tests.

## Summary of Changes

ADR 0057 covers bounded explicit focus links, conflicting app and system reports, protected fields and a single deferred caret observation without rewriting. Check Editor names the app. A quiet terminal recovery carries a reminder in Copy Text. The mounted timer checks caught two singular labels, now corrected. make lint test passed 114 Swift package tests and 59 native tests. Live microphone and third-party app checks remain in c2hd.
