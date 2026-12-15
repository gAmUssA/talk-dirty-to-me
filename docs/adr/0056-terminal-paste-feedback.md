# 0056. Keep terminal paste recovery available without reopening the panel

## Status

accepted

## Date

2026-12-15

## Context

A Rex user saw the dictated line appear, followed by an editor warning. A terminal can redraw a prompt, wrap a line or omit the cursor range. Its selection can move independently of the number of UTF-16 units pasted. Retrying can duplicate the line. Treating every posted Command-V as confirmed would put uncertain text in Copy Last.

## Decision

Supersede [0051](0051-rex-and-split-panes.md). Retain its supported hosts, split-pane and protected-input checks, single-line rule and clipboard ownership checks. The change applies only after sending one Command-V. Never send Return or retry.

The insertion service identifies a terminal pane from the captured destination. A terminal app’s search field is an ordinary editor. After clipboard restoration, only the original field and expected caret advance confirm insertion. If the same terminal pane still has focus but the caret is inconclusive, retain the phrase for **Copy Text** and **Discard Text** without changing the panel. Preserve any transcription or clipboard warning already on screen.

If focus changed or became unavailable after posting, briefly ask the user to check the original pane. Protected focus offers no recovery. Keep [request ownership](0052-delivery-preview-and-pending-text.md) and the [Copy Last consent rules](0053-copy-last.md). Other editors and Spotlight retain their existing feedback.

## Consequences

The menu can hold a pending phrase that is already visible in a terminal. Users should check the pane before pasting manually. A terminal that ignores Command-V may give no visual indication. The app reads no terminal text, stores no new data and needs no extra permission.
