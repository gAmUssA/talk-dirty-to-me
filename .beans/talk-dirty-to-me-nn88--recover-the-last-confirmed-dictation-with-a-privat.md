---
# talk-dirty-to-me-nn88
title: Recover the last confirmed dictation with a private optional shortcut
status: completed
type: feature
priority: high
created_at: 2026-12-15T07:22:37Z
updated_at: 2026-12-15T07:31:39Z
---

Deliver the memory-only first step from qxcj and ADR 0046. Preserve the no-archive default.

- [x] Add a versioned opt-in and conflict-safe optional global copy shortcut
- [x] Retain at most one confirmed result for ten minutes and forget it on clear, disable or quit
- [x] Keep pending Copy separate and prevent late or unverified deliveries from replacing the previous result
- [x] Connect Privacy, the waveform menu and the keyboard without automatic replay
- [x] Cover expiry, failure, migration and native presentation and document the privacy contract

## Summary of Changes

Added an opt-in slot for one confirmed or copied result, a menu command and three optional global shortcuts. Only the choice persists. Covered expiry with a controlled clock, revoked consent, clipboard failures, pending precedence, private pasteboard delivery and preference migration. Inspected the native Recovery controls. `make lint` and `make test` passed with 95 core and 45 native tests. Real global key conflicts still depend on the user's other apps. See ADR 0053.
