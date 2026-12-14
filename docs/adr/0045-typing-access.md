# 0045. Check typing permission for the running copy

## Status

accepted

## Date

2026-12-14

## Context

System Settings can show a familiar app name while the running process reports no Accessibility access. [macOS uses the app’s signing requirement](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac) to track privacy permissions. An ad hoc build and an Apple Development build can share a bundle identifier and differ in that requirement. [The permission prompt runs asynchronously](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions). An old warning can also outlive a successful grant.

## Decision

Extend [0015](0015-local-bundle.md), [0041](0041-macos-distribution.md) and [0044](0044-editor-focus.md). A process trust check precedes editor discovery. Keep a permission denial distinct from an editor failure until the app displays it. Check again on activation, menu open and explicit refresh. While a denial or its recovery help is visible, check once a second for up to two minutes. Never inspect other windows during these permission checks.

Only an explicit request can show a system prompt. Let the user reveal the running bundle, open the [appropriate privacy pane](https://developer.apple.com/news/?id=oqng0zjk) and recheck. The app never removes grants. A new grant changes the message. It cannot authorize a retry of a pending transcript.

Keep local builds ad hoc by default. Offer an opt-in Apple Development package for repeatable local testing. Limit the signing choice to the app target and verify the team and identity type of the app and its embedded library before packaging. Public distribution still requires Developer ID and notarization.

## Consequences

The user can keep Copy through setup. Changing certificates, switching build types or installing a different copy may require consent again. A successful check of process trust cannot guarantee access to a particular editor. Start a new dictation with the intended field focused.
