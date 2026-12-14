# 0002. Split the reusable dictation library from the Mac application

## Status

accepted

## Date

2026-12-14

## Context

Direct SwiftPM builds work for logic tests. MLX requires Xcode to produce Metal resources, and microphone access requires a stable application bundle. A hand-maintained Xcode project would duplicate file lists.

## Decision

Keep shared rules, platform adapters and tests in a local DictationKit Swift package. Generate the native app and benchmark targets from project.yml with XcodeGen 2.46.0. Both use the same inference sources and pinned dependency graph.

## Consequences

Core tests run without a network, model weights or app permissions. Full builds require Xcode with Metal tooling. Keep the package lock alongside the project specification and exclude generated projects and build products.
