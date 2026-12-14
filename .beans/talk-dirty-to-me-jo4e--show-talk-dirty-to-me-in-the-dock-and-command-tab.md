---
# talk-dirty-to-me-jo4e
title: Show Talk Dirty to Me in the Dock and Command-Tab with working reopen
status: completed
type: feature
priority: normal
created_at: 2026-12-14T15:24:06Z
updated_at: 2026-12-14T15:51:08Z
---

A live session confirmed the dictation flow. Keep the menu bar available, expose the app to macOS navigation and preserve the editor target.

- [x] Trace activation, window lifetime and menu behavior
- [x] Record the new application policy and implement it
- [x] Verify the signed local build, reopening and focus-safe behavior

## Boundaries

Info.plist and Application.main currently force accessory mode. Launch Services and AppKit should use regular activation. AppDelegate, the waveform menu, Setup Guide, and application commands all use one SettingsWindow. Reopening must retain navigation and restore a minimized window. Closing must leave StatusMenu and the global shortcut running. The recording panel stays nonactivating and separate from window restoration. Check with make verify check-package, native window tests, Launch Services activation and a real reopen.

## Summary of Changes

Removed the accessory policy and LSUIElement. Added Window commands and restored the existing window on activation. Preserved the menu, current page, guide and nonactivating recording panel. All 28 native tests passed. An isolated signed test copy registered as Foreground and regular, stayed in the background when opened with -g, and returned the same window on repeated opens. The earlier package failed the new foreground policy guard as expected.

The UI contract is recorded in [ADR 0040](../docs/adr/0040-dock-and-app-switcher.md).
