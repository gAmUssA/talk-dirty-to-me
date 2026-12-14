# 0026. Sign Release with the declared entitlements only

## Status

accepted

## Date

2026-12-14

## Context

The locally signed Release artifact contained the debugger entitlement even though the project declared only microphone input. [Xcode can inject base entitlements](https://developer.apple.com/documentation/security/resolving-common-notarization-issues) when a build is copied directly, as in our local packaging workflow.

## Decision

Extend ADR 0015. Disable base entitlement injection on the app’s Release configuration. Keep the hardened runtime and audio input entitlement. After signing and after ZIP extraction, verify the signature and compare the signed entitlement property list with Resources/Dictation.entitlements. Preserve Xcode’s Debug defaults.

## Consequences

The packaged build has no debugging entitlement. Intentional new capabilities need a documented reason and a matching entitlement file. Use Debug builds for debugger attachment. Local signing still requires explicit macOS permission and can prompt again after changes.
