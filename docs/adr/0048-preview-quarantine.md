# 0048. Limit the local testing shortcut to a verified preview

## Status

accepted

## Date

2026-12-14

## Context

The development preview carries an Apple Development signature. It has no notarization ticket. A [quarantined download](https://developer.apple.com/forums/thread/772398) triggers additional macOS checks on first use. A general command that clears extended attributes could affect unrelated software or a different copy of the app.

## Decision

Extend [0041](0041-macos-distribution.md), [0042](0042-release-and-cask.md) and [0043](0043-product-site.md). Offer an optional, manual command for a trusted preview downloaded from its GitHub release. Use one specific DMG name in Downloads. Check the pinned SHA-256 before removing only `com.apple.quarantine` from that file. Keep the check and the removal together in the README, product page and preview notes. A missing or mismatched file stops the command.

Keep the [macOS safety warning](https://support.apple.com/en-us/102445), source build and option to wait for a notarized release visible. The app, installer, Homebrew cask and CI never remove quarantine. Stable distribution still requires Developer ID signing, notarization, stapling and Gatekeeper verification.

## Consequences

Each preview needs its own filename and digest. Test both against the public release and cask. Remove the shortcut when the installation instructions switch to a stable release. Matching a checksum confirms the bytes. It cannot establish that the publisher is trustworthy, replace an Apple security review or change typing permissions.
