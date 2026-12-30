# 0084. Open release notes for the installed Mac version

## Status

accepted

## Date

2026-12-30

## Context

The [signed update channel](0060-signed-updates.md) carries the latest build. A user who deferred that update needs instructions for the version already on their Mac. Opening a browser during dictation can change the destination.

## Decision

Use the same **What’s New…** command in both menus of a stable app with updates configured. Derive the GitHub tag from the bundle’s marketing version using the stable version format in `scripts/release-lib.sh`. A click opens that tag in the default browser. Validate readiness when drawing the menu and again on action. Leave the signed feed, automatic check preference and Sparkle’s release notes setting unchanged.

## Consequences

GitHub serves the notes assembled from the pending changelog fragments. Reading them requires a connection. The browser request includes the version in the path. The app sends no audio, text or editor information. A missing or invalid version hides the command. If the browser cannot open, show the exact address so the user can retry.
