---
# talk-dirty-to-me-7tku
title: Support safe dictation at Terminal, iTerm2 and Ghostty prompts
status: completed
type: bug
priority: high
created_at: 2026-12-14T19:03:49Z
updated_at: 2026-12-14T20:27:06Z
---

The Homebrew build of Preview 2 misses terminal windows. Resolve the focused pane with no command submission or unintended paste. Preserve the Copy option.

- [x] Investigate terminal focus and paste capabilities across all three hosts
- [x] Define the privacy, safety and delivery contract in an ADR
- [x] Implement delivery and test accepted and rejected inputs and focus changes
- [x] Verify the signed preview and its Homebrew installation

Preview 2 requires edit flags and caret movement. The Apple Terminal, iTerm2 and Ghostty bundles have distinct IDs. Ghostty 1.3.1 SurfaceView_AppKit exposes AXTextArea and a zero range without a selection. iTerm2 PTYTextView and iTermTextViewAccessibilityHelper expose a text area and a zero-length cursor range. Local command-line tools lack Accessibility access, so the live user session was left untouched.

The user confirmed the read-only message at a terminal. In Preview 2 this means the editor was found and failed supportsEditing, after the permission and secure checks.

ADRs 0049 and 0050. Strict lint and make test passed with 86 core and 33 native tests. A real process-local AppKit panel accepted a bilingual query. A read-only terminal fixture captured a single Command-V pair for its own PID on a private pasteboard. Pane changes, permission loss, selected terminal text, clipboard races, line breaks and controls stopped automatic delivery. Real cross-app tests still require a consenting desktop session.

The expanded suite passed all 88 core tests, including a visible zero-range terminal, an omitted range, a window-only focus report and loss of focus immediately after posting. The app showed the brief Copy prompt without becoming key. Light and dark Privacy captures include the terminal behavior.

PR #5 merged at 54e54eb. The public preview matched the locally signed bundle in all 33 files. The compressed DMG SHA-256 is 8663bf6ade59601ddcae2a758f8a2123447bc9773417d4841805621157ae412a. A clean Mac installed the proposed Homebrew cask. Homebrew read Preview 3 as newer than the installed Preview 2. No local upgrade was performed.

## Summary of Changes

A focused text area in Terminal, iTerm2 or Ghostty can now use a single-line paste when permitted. The app never sends Return and offers manual recovery if the paste is uncertain. Homebrew PR #4 and its main installation passed. The Actions artifact, signed image and public download matched byte for byte. See ADR 0050 and docs/VALIDATION.md. This preview is unnotarized and still needs a live user session to test real terminal prompts.
