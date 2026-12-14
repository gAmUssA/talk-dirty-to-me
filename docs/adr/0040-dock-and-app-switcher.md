# 0040. Keep the Dock, app switcher and menu bar available together

## Status

accepted

## Date

2026-12-14

## Context

The menu bar was the only way to find the running app. Both Launch Services and the launcher requested an accessory application. Toggling that policy as windows open and close would make the app disappear again after setup.

## Decision

Supersede [0013](0013-menu-and-feedback.md). Use the normal AppKit application policy for the process lifetime. Keep the status item and the single settings window. On foreground activation, restore the window and its current page. The initial route still prioritizes recovery and setup. A background launch after setup can wait for activation.

Closing the window keeps the shortcut registered. Continue to use a nonactivating, non-key panel for recording, cancellation, feedback and copy. Recording events never open Settings. Keep the accessibility and system appearance behavior of the panel.

## Consequences

The app occupies a Dock slot while running. People can use the Dock or Command-Tab to find it, Command-W to dismiss its window and Command-Q to stop it. Reopening preserves an unfinished guide. A shortcut used in another app leaves that app in control of the editor.
