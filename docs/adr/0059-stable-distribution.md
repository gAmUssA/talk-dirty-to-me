# 0059. Give the stable app its own identity and share the signing steps

## Status

accepted

## Date

2026-12-15

## Context

Published previews use `com.gamov.TalkDirtyToMe`. The stable identity is `io.gamov.TalkDirtyToMe`. Changing every build would break preview permissions and strand existing preferences. An Apple Distribution certificate for the Mac App Store cannot sign a direct download. The owner also needs a way to rehearse notarization before configuring the hosted signing environment.

## Decision

Extend [0041](0041-macos-distribution.md) and [0042](0042-release-and-cask.md). Use a stable XcodeGen overlay for the new identity. On first load with no stable record, validate the preview's `dictation.preferences` and save a copy using the current schema. Leave existing records and unrelated defaults alone. Retain the shared model directory and encrypted history service. Let macOS manage permission and login item decisions.

Use one nested signing, submission, stapling and verification path. The local target uses an existing Developer ID Application identity and a named notarytool profile. The protected workflow imports credentials in a disposable environment. Only that workflow publishes. Verify the team and timestamps for every nested executable, the app and the DMG.

## Consequences

Preview settings remain available after migration. Later changes stay separate. Reauthorize the stable app if prompted, including access to the history key. Replace the previous app before running the other channel. A local build can exercise Apple's real service without exporting credentials or changing GitHub. An accepted submission and ticket for each artifact are still required. See [Releasing](../RELEASING.md).
