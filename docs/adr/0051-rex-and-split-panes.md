# 0051. Check pane identity before pasting in Rex and other terminals

## Status

superseded by 0056

## Date

2026-12-15

## Context

[Rex](https://www.superlogical.com/rex/docs/what-is-rex) uses Ghostty and has its own Mac app identity. Its [paste action](https://www.superlogical.com/rex/docs/reference/mac-actions) delivers the clipboard to the focused terminal. Two split panes can report the same window and selection range. During a focus change the application and macOS can point to different panes.

## Decision

Supersede [0050](0050-terminal-paste.md). Retain its editing, permission, selection, clipboard ownership and recovery rules. Recognize exactly `com.superlogical.rex`, `com.apple.Terminal`, `com.googlecode.iterm2` and `com.mitchellh.ghostty`. Use macOS Accessibility alone. Do not invoke the Rex CLI, enumerate sessions or enable remote control.

**Check Editor** and dictation use the same resolver. Only a focused text area in the foreground terminal window qualifies for pane paste. Respect disabled and protected controls. Reject selected output. Require the same process, window, control and range, including a consistently omitted range. If the app reports a different control from the system focus or its explicitly resolved pane, stop. An application or window container alone cannot identify a pane.

With temporary paste enabled, recheck the destination and clipboard before sending one Command-V to the original process. Accept one line without control characters. Never replace terminal output directly, press Return or retry. Leave ordinary fields such as search subject to the usual editing checks.

## Consequences

Changing panes or conflicting focus reports can require manual Copy. Terminal programs can remap paste, hide password prompts or forward input to a remote machine. Checking focus and posting a key event remain separate operations. The app needs no new permissions, stored pane identifiers or transcript history.
