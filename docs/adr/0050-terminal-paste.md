# 0050. Paste a single line into a verified terminal pane

## Status

superseded by 0051

## Date

2026-12-14

## Context

A terminal displays selectable output and accepts keyboard input from the same view. [Ghostty](https://github.com/ghostty-org/ghostty/blob/332b2aefc6e72d363aa93ab6ecfc86eeeeb5ed28/macos/Sources/Ghostty/Surface%20View/SurfaceView_AppKit.swift#L2209-L2228) and [iTerm2](https://github.com/gnachman/iTerm2/blob/4838e5ab2c88366dd64cfb0612bf9f27b72733eb/sources/Accessibility/iTermTextViewAccessibilityHelper.m#L321-L366) expose a text area. Edit flags can be absent or false. Replacing selected output would be inappropriate. A newline could submit shell input.

## Decision

Supersede [0028](0028-caret-and-paste-ownership.md). Keep one valid, unchanged UTF-16 range and editing capability for ordinary editors. Require the original process, element, role, subrole and containing window when exposed. Continue to block secure input, protected ancestors and ambiguous or failed reads.

Only a directly focused, enabled text area in a window of `com.apple.Terminal`, `com.googlecode.iterm2` or `com.mitchellh.ghostty` may use the terminal rule. Reject selected output. Use temporary paste only. Terminal and Spotlight destinations require a single line free of control characters. A terminal pane or [Spotlight](0049-spotlight-focus.md) field may explicitly omit its range if that remains true at every check. A missing range never permits direct replacement.

Verify focus again after preparing the local clipboard and check its change counter immediately before sending one Command-V to the target PID. Never press Return or retry. Restore the previous clipboard only while we own it. Confirm expected caret movement where possible. For an unchanged terminal or hidden range, briefly offer Copy and keep the unconfirmed text in the existing in-memory slot until copied, discarded, replaced by a new dictation or cleared at quit.

## Consequences

This can target an interactive program as well as a shell. The app cannot see a private shell mode, custom key binding or every password prompt. Focus and clipboard checks cannot be atomic with the event. Users can disable temporary paste or choose manual Copy. No transcripts, terminal contents or window identities are written to disk by this change.
