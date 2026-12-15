---
# talk-dirty-to-me-xxxd
title: Recognize focused Rex terminal panes for dictation
status: completed
type: bug
priority: high
created_at: 2026-12-15T05:10:39Z
updated_at: 2026-12-15T06:16:59Z
---

Extend the terminal dictation fix to the Rex app while preserving pane identity, consent and the manual Copy option.

- [x] Establish how the installed Rex client exposes the focused terminal
- [x] Record the focus and delivery contract and implement support
- [x] Test focus changes, unsupported views, selection, permissions and single-line delivery
- [x] Verify the signed app, document the test limits and update the preview

The installed Mac client reports com.superlogical.rex (1.0.1-preview.2) and the pane.paste action. Its bundled GhosttyTerminal SurfaceView exposes accessibility and selection methods. AppKit text area support is present. The command-line test process has no Accessibility grant, so the live focus tree and actual Command-V delivery remain unverified. Use the exact app ID and an unambiguous focused text area. Never invoke a server or a client action to insert a transcript.

ADR 0051 extends the existing terminal path to the Mac client and prevents conflicting pane reports from resolving to a paste. The in-app Privacy page and the validation matrix now include Rex.

Four Swift tests failed on Preview 3, reproducing its read-only warning and a conflicting same-window focus report. All four then passed, including the built-in, iTerm2, Ghostty and Rex IDs. The suite passed 90 core tests. A separate disposable Rex session received two exact bilingual strings through the CLI in separate byte sinks with no newline. No test changed system permissions or sent keys to user applications. See docs/VALIDATION.md for the live test.

## Summary of Changes

[App PR 7](https://github.com/gAmUssA/talk-dirty-to-me/pull/7) added Rex to focused terminal paste and rejected conflicting reports inside split windows. ADR 0051 records the change. The guide explains how to try a local echo tab without running dictated text as a command.

Seven focused tests passed on three consecutive runs. Local verification and the Mac pull request and main builds each passed 90 core tests, 33 native tests and 67 release checks. A process-only test recognized the running Rex client. Two disposable panes accepted separate CLI inputs. Live microphone dictation into Rex still requires an interactive Accessibility check.

Published [Preview 4](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.4) at 7bef6c6. Both [Homebrew PR 5](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/5) and its merged install passed. The public disk image, checksum and Actions artifact matched the locally signed release. All 33 files in the mounted app matched. Gatekeeper rejected the unnotarized Apple Development preview. See docs/VALIDATION.md for the test limits.
