# 0070. Recheck an empty browser window only for Check Editor

## Status

superseded by 0076

## Date

2026-12-23

## Context

A browser can draw a caret before it publishes a focused control to Accessibility. There is no field identity to preserve at that point. [ADR 0069](0069-editor-readiness.md) covers a different case where an identified field has yet to report a range.

## Decision

Only an explicit Check Editor can wait for a missing control. Require an exact browser or renderer bundle ID, the same running process and launch, the frontmost app and its focused window. Compare [running application instances](https://developer.apple.com/documentation/appkit/nsrunningapplication/processidentifier) and require the original PID. The [launch date](https://developer.apple.com/documentation/appkit/nsrunningapplication/launchdate) must also stay the same, including when it is absent on both reads for a directly launched browser. All three focus links must be empty or point to the app or window. Failed reads, protected targets and Secure Input cannot initiate this wait.

Request the app role and listen to that process for focus or window changes, with one 300 ms timeout for a missing notification. Cancel on activation or window changes. Reread through the full inspection path and check the window and process again. A late field can use the usual bounded caret check. Return only a diagnostic and local app label.

## Consequences

The report can tell a missing browser control from a missing selection. There is no tree search, persistent observer, additional paste host, or write from a check. Starting dictation always captures a fresh destination. A recording without an original field still falls back to Copy when safe.
