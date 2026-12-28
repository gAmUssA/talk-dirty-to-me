# 0076. Verify late web editors before recording and delivery

## Status

accepted

## Date

2026-12-28

## Context

[Check Editor](0070-browser-editor-checks.md) can find a field that the shortcut misses. A blind retry can pick another tab. In two disposable Chrome and Brave tabs with identical titles, switching tabs preserved the window and produced focus changes for a group and then a text area.

## Decision

Supersede [0070](0070-browser-editor-checks.md). Keep its browser list and require a live foreground process, unchanged launch and verified window. Only empty system, app and window focus links can start the browser wait. Failed reads, protected fields and Secure Input cannot qualify. Listen for focus for up to 300 ms. Check Editor still returns only a diagnostic, even on a timeout.

While preparing to record, require one focus notification naming the exact web text control. Reject changes of app, window or focus and intervening input. Compare [aggregate event counts](https://developer.apple.com/documentation/coregraphics/cgeventsource/counterforeventtype(_:eventtype:)) without accessing key values or click locations. Repeat the full inspection after the [60 ms caret wait](0069-editor-readiness.md). Require the same field and one collapsed caret. If a range was already available it must match. A timeout alone cannot select a new destination.

Bind once before microphone start. A different window can block recording if it contains a protected field. It cannot receive the dictation. Releasing a held shortcut or cancelling during preparation discards the request.

Before delivery, an empty window may recover only the already captured web control and collapsed caret. A timeout can trigger this check because the original field is known. Reject a conflicting focus notification even during the caret check, and reject events arriving after the deadline. Keep the final check after staging a paste. Never retry a write. Stop listening when each check ends.

## Consequences

Ready fields have no added wait. A slow renderer can delay the recording cue. Missing evidence falls back to Copy when safe. Protected fields and unverifiable Secure Input still block. Apps may omit notifications or change focus without reporting it. No observer follows the user through a recording, and no previous diagnostic grants permission to write.
