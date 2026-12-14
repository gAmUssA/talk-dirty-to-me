---
# talk-dirty-to-me-7tku
title: Support safe dictation at Terminal, iTerm2 and Ghostty prompts
status: in-progress
type: bug
priority: high
created_at: 2026-12-14T19:03:49Z
updated_at: 2026-12-14T19:21:19Z
---

The Homebrew build of Preview 2 misses terminal windows. Resolve the focused pane with no command submission or unintended paste. Preserve the Copy option.

- [x] Investigate terminal focus and paste capabilities across all three hosts
- [x] Define the privacy, safety and delivery contract in an ADR
- [x] Implement delivery and test accepted and rejected inputs and focus changes
- [ ] Verify the signed preview and its Homebrew installation

Preview 2 requires edit flags and caret movement. The Apple Terminal, iTerm2 and Ghostty bundles have distinct IDs. Ghostty 1.3.1 SurfaceView_AppKit exposes AXTextArea and a zero range without a selection. iTerm2 PTYTextView and iTermTextViewAccessibilityHelper expose a text area and a zero-length cursor range. Local command-line tools lack Accessibility access, so the live user session was left untouched.

The user confirmed the read-only message at a terminal. In Preview 2 this means the editor was found and failed supportsEditing, after the permission and secure checks.

ADRs 0049 and 0050. Strict lint and make test passed with 86 core and 33 native tests. A real process-local AppKit panel accepted a bilingual query. A read-only terminal fixture captured a single Command-V pair for its own PID on a private pasteboard. Pane changes, permission loss, selected terminal text, clipboard races, line breaks and controls stopped automatic delivery. Real cross-app tests still require a consenting desktop session.

The expanded suite passed all 88 core tests, including a visible zero-range terminal, an omitted range, a window-only focus report and loss of focus immediately after posting. The app showed the brief Copy prompt without becoming key. Light and dark Privacy captures include the terminal behavior.
