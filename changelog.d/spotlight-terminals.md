---
bump: patch
---

### Fixed

- Use the focused Spotlight search field when another app still reports an editor. Dismissing the search before delivery keeps the text available for Copy. See ADR 0049.
- Paste one line into the original Terminal, iTerm2 or Ghostty pane when temporary paste is enabled. The app leaves Return to you. A brief Copy prompt appears when the pane cannot confirm a paste. See ADR 0050.
