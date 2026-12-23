# 0069. Wait once for the original editor to report its caret

## Status

accepted

## Date

2026-12-22

## Context

In an isolated Mac window, a text view exposed its selection 22 ms after it gained focus. Immediate inspection missed it. Starting over from the foreground app also accepted a *different* field in that window. A custom read-only view exposed a selected-text setter that had no effect. See the [comparison and experiments](../ZVUKEY.md).

## Decision

Supersede [0057](0057-editor-confirmation.md). Keep the four-link limit, container and owner checks, protected ancestors, agreement between focus sources, active window check and Spotlight priority. If a focused wrapper reports no focused child, follow its own window’s explicit focus link only to a descendant of that wrapper. Exclude Spotlight and terminals from this fallback. A failed query cannot count as an absent link. Never search siblings. An absent system focus or the verified window may advance to the exact control already identified in that window, except in Spotlight and terminals. Reject other changes.

During an explicit check, capture or delivery, allow one immediate retry of a busy initial system query. Require the same live foreground app, its application element and a distinct focused element. The final focus check gets no retry. When Chrome exposes no control, a request for the application role can wake its renderer. A successful request grants no permission to edit.

For a standard editable control with a window and an explicitly omitted range, require affirmative editability or a settable value. With [Secure Input](0062-secure-input-and-focused-controls.md) off, wait 60 ms once and repeat the full inspection. Require the same process, window, control and editor kind, and a single collapsed caret. A newly selected span cannot replace an unknown original range. Preserve the existing terminal and Spotlight exceptions. Before delivery require the recorded selection too. Cancellation discards the request.

Derive [Check Editor](0065-editor-diagnostics.md) and its report from one inspection. Never read field text. Keep the final check after staging a paste. After a successful direct write with an unchanged range, check the expected UTF-16 caret movement once more after 100 ms. Never resend or press Return.

## Consequences

Ready fields require no delay. A late caret can add one wait before recording or delivery. Very slow or conflicting reports still require Copy when safe. Protected or unverifiable secure targets stay blocked. Unconfirmed delivery never counts for Copy Last or History. Keep the app name local and remind users to check the destination before copying an uncertain paste.
