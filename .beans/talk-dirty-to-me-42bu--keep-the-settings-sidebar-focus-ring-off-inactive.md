---
# talk-dirty-to-me-42bu
title: Keep the Settings sidebar focus ring off inactive pages
status: completed
type: bug
priority: normal
created_at: 2026-12-15T13:02:26Z
updated_at: 2026-12-15T13:22:27Z
---

Clicking Storage can leave a blue keyboard outline on Overview. Keep selection unambiguous and the keyboard focus indicator available.

- [x] Reproduce the mismatch in the running Settings window
- [x] Correct focus across initial display, pointer navigation and keyboard navigation
- [x] Exercise the real window and verify screenshots, keyboard access and release checks

On macOS 27.0.1 with Keyboard Navigation enabled, the running Settings window reported Overview focused while Storage was selected. The same issue happened after a link to AI Models and a pointer click on Privacy. The next Tab went to Dictation because Overview retained focus. The original 55 native tests passed without detecting this.

The sidebar now moves focus with its selected page and uses the existing rounded selection instead of drawing a second outline there. Other rows retain the system keyboard indicator. Direct menu and setup navigation update focus after the destination mounts, and clicking a selected row returns focus to it.

The new native test initially failed six focus checks. The corrected window passed the mouse, Shift-Tab, Space, repeat selection and direct opening checks. A second isolated run simulated the app reporting that Keyboard Navigation was off and caught a stale focus value after a menu change. Updating an already focused sidebar in that case fixed it without changing any system preferences.

## Summary of Changes

Fixed Settings sidebar focus in the existing SwiftUI view. The selected row uses its rounded highlight. Keyboard traversal still shows the standard macOS indicator on another row until activation. No settings format, global keyboard preference or architecture changed.

The native regression passed in six fresh test processes after reproducing the original failure. A separate launch of the Settings window with isolated preferences verified light and dark appearances, direct opening on Storage, reselecting Storage, Shift-Tab, Space and entry through the menu and guide. The run with simulated limited keyboard access also passed after the fix. The release checks passed 108 core tests, 56 native tests and 67 packaging checks.
