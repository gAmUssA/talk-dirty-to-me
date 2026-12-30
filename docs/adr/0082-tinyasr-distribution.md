# 0082. Ship the TinyASR runtime and download one verified pack

## Status

accepted

## Date

2026-12-30

## Context

The [three-language comparison](../BENCHMARKS.md#keyboard-language-comparison) identified a small offline model for English, Russian and Ukrainian. Apple's speech APIs cannot decode Telegram's weights. The published 0.1.0 crate predates the version 10 C interface used in the study. A normal source checkout also includes unrelated weights.

## Decision

Build [TinyASR and TinyLID](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) as one arm64 static library. Fetch only the pinned manifest, source, headers and license. Verify their combined SHA-256 before building with Cargo offline. Use the same Swift import and library in the app, tests and benchmark. Keep the Apache and Silero notices in the source tree and include them in the app so a fresh signing checkout can verify the package without rebuilding it. Keep the Swift package independent of Rust.

Offer the [Telegram pack](https://huggingface.co/TelegramMessenger/TinyASR/tree/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239/models) as one optional model. Map exactly three local filenames to the upstream `models/` directory. Keep the original gzip files on disk. Use the [existing installer](0072-resumable-model-downloads.md) for byte accounting, resume, verification, publication and removal. On a cold load verify the compressed bytes in memory, then use the system zlib decoder with exact output lengths. Pass owned bytes to the native loaders.

## Consequences

The 39,215,792 bytes downloaded also determine installed size. Storage needs no extracted cache, installer migration or spare working directory. Loading allocates temporary memory. A revision change must recheck source, archive sizes, hashes, model languages, compatibility and licensing. Building the Mac targets requires Cargo. Running the app does not.
