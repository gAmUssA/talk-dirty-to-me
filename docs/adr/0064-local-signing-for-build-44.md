# 0064. Sign the tested 0.1.0 archive locally for build 44

## Status

accepted

## Date

2026-12-16

## Context

The [main checks](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49771971371) and the [release build](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49772091168) passed on [40fdd2e](https://github.com/gAmUssA/talk-dirty-to-me/commit/40fdd2e10a0729dbde2aa8a948b7dbb31a643ae2). After approval, the signing runner stopped at certificate import. It made no Apple submission and published no assets. The owner chose to defer the hosted repair and publish this build from the release Mac.

## Decision

Make a one-time exception to the hosted signing and publication steps in [0041](0041-macos-distribution.md), [0042](0042-release-and-cask.md) and [0059](0059-stable-distribution.md) for **0.1.0 (44)**. Verify the artifact digest, extract the tested ZIP and keep its version and build number. Use the local Keychain identity and notarization profile with the shared signing code. Require separate Apple acceptance, stapling and verification for the app and image.

Check the source commit again before publication. Upload the image and checksum as a draft. Compare both files before and after publishing. Keep the generated stable cask in its own commit. Include the preview migration instructions in a separate commit on the same launch PR. The tap’s hosted checks exercise the preview. Verify the stable app independently before merge and again from the public tap in a fresh Homebrew prefix. Point the site and README to those same bytes after both channels pass.

## Consequences

The failed signing job remains visible. The [validation record](../VALIDATION.md) carries the independent release evidence. The isolated prefix shares the release Mac’s operating system. No workflow settings or secrets change. The protected workflow remains the default for future releases. Never rerun build 44 over published assets.
