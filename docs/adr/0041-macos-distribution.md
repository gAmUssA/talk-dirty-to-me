# 0041. Distribute one verified app in a signed disk image

## Status

accepted

## Date

2026-12-14

## Context

The local build in [0015](0015-local-bundle.md) works on the build Mac. The app needs no package scripts, privileged helpers or shared system files. Its audience needs a direct download and a Homebrew install. An App Store identity does not establish trust for direct downloads.

## Decision

Keep local builds independent of any developer account. For public stable releases, run the app and package tests before a separate job imports the Developer ID Application identity into a temporary keychain. Check the archive digest, sign the embedded Swift library and then sign the app with its declared entitlement, hardened runtime and secure timestamp.

Require an accepted Apple submission and staple for the app, then build a read-only DMG with an Applications link. Sign, notarize and staple that image. Verify the Apple certificate requirements, team, tickets, Gatekeeper assessments and mounted contents before computing the final SHA-256.

## Consequences

An offline user can keep the app after ejecting the image. Two submissions cost time. A new embedded executable needs explicit signing and verification. Development-signed test builds are separate prereleases, carry no notarization claim and cannot pass the stable release job.
