---
# talk-dirty-to-me-78ts
title: Stabilize destination name checks during native test launch
status: completed
type: bug
priority: high
created_at: 2026-12-15T09:17:27Z
updated_at: 2026-12-15T09:24:21Z
---

The core run for 3bd916f reproduced a Rex fixture reporting .paste(nil) while the helper registered its name between two independent AppKit lookups. Keep production delivery conservative and test the captured identity without relying on a race.

- [x] Establish when AppKit provides the test owner name and confirm the correct process still receives paste
- [x] Make the direct and terminal assertions deterministic while retaining name, ownership and fallback checks
- [x] Repeat the native fixture from fresh processes and pass the full local release suite

The failed run returned `.paste(nil)` for the in-process Rex fixture immediately before `NSRunningApplication.current.localizedName` returned a value. All event and recipient assertions passed. The test runner looked up its own name through two independent AppKit calls during launch. The SDK marks both the process lookup and its display name optional. The public path rejects our own PID before capture. Twenty-four additional cold starts passed both original fixture tests, including all four terminal hosts. The panel already handles a missing name by showing only the action.

The shared AppKit fixture now establishes the SwiftPM host and reads its name before creating controls. Both the real direct-insertion and terminal tests require a name and check it against the exact planned action. The fixture also checks that the process identifier agrees. A separate test supplies an unassigned PID, requires the named lookup to fail and verifies Insert, Paste, Copy only, read count, zero keys and an unmodified private clipboard. No change to the app, its permissions or ADR 0052.

## Summary of Changes

Stabilized the owner-name check in the native SwiftPM fixture. The direct and terminal paths now require a name from the fixture and verify the captured owner. A separate unavailable-owner case checks the unnamed action, clipboard and focus-read count. This changes only tests. The app still uses the captured process ID under [ADR 0052](../docs/adr/0052-delivery-preview-and-pending-text.md).

The focused tests passed in 64 fresh processes with all four terminal hosts. Sixteen fresh runs of all 108 core tests passed. The full isolated release check then passed 108 core tests, 55 native tests and 67 script checks. No live input was sent to another app.
