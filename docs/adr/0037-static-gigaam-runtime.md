# 0037. Link GigaAM statically and release Metal resources before quitting

## Status

accepted

## Date

2026-12-14

## Context

The dynamic framework in [0036](0036-gigaam-multilingual.md) passed signature verification. At launch, macOS rejected the ad hoc app and library because they lacked matching Team IDs. [0015](0015-local-bundle.md) requires the hardened runtime. A separate quit test with a warm decoder also reproduced a ggml assertion when Metal shut down before the model released its resources.

## Decision

Supersede 0036. Keep its verified Q8_0 download, preference compatibility, explicit selection, recommendation and language hints. Store the model separately from the trial. Serialize recognition in the existing inference actor, disable decoder logs and release each session after one request. Copy the weights into memory so removing a drive cannot invalidate a mapping.

Use [CMake FetchContent](../../Native/GigaAMRuntime/CMakeLists.txt) to verify the [transcribe.cpp 0.6.0 source](https://github.com/handy-computer/transcribe.cpp/tree/fcdf11ce393741db1bf7a84c9d3b6d74c6684866) by SHA-256. Build arm64 archives with embedded Metal kernels. Link these archives into the app, benchmark and native tests. Keep Swift package tests and model management independent of this build. Retain library validation and the existing audio-only entitlement.

Retire the previous engine on folder changes. At quit, cancel active work and stop accepting new warm-ups. Defer AppKit termination until the inference actor has released warm models, including any still retiring from earlier folders.

## Consequences

The first native build needs uvx, a local Python interpreter and a project-local CMake 3.31.6 tool. Build output stays under `.build`. Clean builds take longer. The signed app needs no external decoder framework or build tools at launch. Recheck a cold launch, quit during loading and quit after warm-up whenever the decoder changes.
