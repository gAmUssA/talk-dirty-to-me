# 0057. Reconcile editor focus and allow a delayed caret report

## Status

superseded by 0069

## Date

2026-12-15

## Context

A web or IDE editor may be several focus links inside a window. App and system focus can point to different fields within the same window. A renderer can accept a direct write before publishing the new selection. Repeating the write could duplicate text.

## Decision

Extend [0049](0049-spotlight-focus.md) and [0056](0056-terminal-paste-feedback.md). Follow at most four explicit links through windows, split groups, groups, scroll areas and web areas. Each target must belong to every prior container. Keep ownership, protected ancestors, editing, selection and terminal rules. Never enumerate neighboring controls or read their text.

In ordinary apps and terminals, resolve distinct app and system reports to the same control, window and state. A secure report blocks dictation. Reject a conflicting active window or changing system focus. Spotlight keeps its system focus priority. Check Editor may show the application name without storing it.

After a successful direct write with an unchanged range, allow a single new observation after 100 ms. Require the original control and expected UTF-16 caret movement. A cancelled request loses the result. For an unconfirmed paste, remind the user to check the original field or pane in the Copy Text menu item. Never resend or press Return.

## Consequences

Nested editors can work without relaxing selection checks. Ambiguous reports still lead to Copy. An unchanged direct write may take another 100 ms to report. An uncertain write never counts as confirmed for Copy Last or History.
