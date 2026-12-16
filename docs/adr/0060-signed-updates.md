# 0060. Offer signed Sparkle updates on the stable channel

## Status

accepted

## Date

2026-12-15

## Context

Direct downloads need a way to discover fixes after installation. Homebrew can replace its own installations. Building a separate installer and signature protocol would duplicate Sparkle's macOS integration. A background restart can interrupt dictation or lose a pending result.

## Decision

Link [Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0) only to the stable app and its tests. A release with no configured key leaves updates inactive. Pin the public key and HTTPS feed before Developer ID signing. Allow manual checks and opt-in periodic checks. Require user approval to install. Disable profiling, package updates, automatic installation, unsigned fallback and pre-extraction key rotation. Recheck readiness before checks and relaunch.

Use one signed RSS feed with a single item and a strictly increasing build. Bind the channel to [the stable ID](0059-stable-distribution.md). Sign the stapled DMG and then the feed with the same Ed25519 key. Verify both with CryptoKit. Compare draft, tagged and latest downloads. Once a feed exists, fail publication if it disappears, the key changes or the build goes backwards. Declare `auto_updates` only for a cask with Sparkle enabled.

## Consequences

The app sends no audio or dictation data to GitHub. Update checks expose ordinary network request metadata. The owner must retain the signing key. Loss requires a manually distributed recovery build and a reviewed change to the channel. Keep the framework, helper layout, license, signing tools and release checks synchronized. See [Releasing](../RELEASING.md#enable-signed-updates).
