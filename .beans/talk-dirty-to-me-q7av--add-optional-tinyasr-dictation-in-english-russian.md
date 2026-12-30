---
# talk-dirty-to-me-q7av
title: Add optional TinyASR dictation in English, Russian and Ukrainian
status: completed
type: feature
priority: normal
created_at: 2026-12-30T05:17:36Z
updated_at: 2026-12-30T06:01:57Z
---

Integrate the tested Telegram TinyASR language pack and on-device detector. Keep current defaults, existing models, saved settings and delivery protections. Use prerecorded speech only.

- [x] Map build, distribution, storage, engine, language and UI boundaries. Pin the inputs and document the decisions.
- [x] Verify the pinned runtime build, native bridge and packaged licenses on arm64.
- [x] Integrate recoverable verified downloads, storage reporting and backward-compatible settings.
- [x] Exercise local recognition in all three languages, Auto, keyboard overrides, silence, cancellation and recovery.
- [x] Expose the choice in the app and onboarding. Check reports, profiles and benchmarks.
- [x] Verify real audio replays, native UI, CI-equivalent preview and stable builds, release tooling and documentation.

## Boundaries and checks

- Make and XcodeGen build the pinned arm64 Rust library, C headers and licenses for the app, benchmark and native integration tests. Verify static symbols, signed resources and clean generation with make runtime bench integration-test dmg and make verify check-package check-release DISTRIBUTION=stable.
- The bundled Models.json supplies one tinyasr revision, three exact gzip basenames, byte counts and SHA-256 digests from models/ at TelegramMessenger/TinyASR. ModelManager is the only writer for both the app and model-tool. Keep the existing private staging, progress, resume, verification, publish and removal contract. ModelStore supplies bounded, validated in-memory weights to the decoder. Verify with make core-test, model-tool install/verify and isolated corruption and resume tests.
- Settings, onboarding, menu and profile changes still flow through PreferencesController and PreferenceStore. Revision 12 is required only for TinyASR in the current choice or saved profiles. Preserve earlier records. SpeechRequest freezes the language for one clip. Display EN/RU/UK, keyboard or Auto on this model. Verify make core-test integration-test and native controls.
- LocalEngines serializes the same model for practice, dictation and DictationBench. Detect only among English, Russian and Ukrainian once per recording when Auto is active. Hand detected Ukrainian to TranscriptProcessor for safe formatting. Keep manual hints, original text, vocabulary and final delivery rules. Verify against prerecorded FLEURS, silence, wrong hints, model switching and cancelled work. No microphone, automatic installation or changes to user apps.
- Document changes in the source README, changelog fragment, benchmarks and revision contracts. Exercise npm test in Tests/Site and source delivery checks. Signing and public releases remain separate.

## Runtime evidence

[ADR 0082](../docs/adr/0082-tinyasr-distribution.md) records the verified build and optional three-file install. [ADR 0083](../docs/adr/0083-tinyasr-dictation.md) records one language per recording, how Auto works and preference compatibility. The sparse source checkout took about 1.3 MB. The arm64 Swift test linked TinyASR C API 10. The clean upstream build passed 32 tests and two documentation tests. Altering a header, Rust source, Cargo manifest or license or introducing build.rs blocked a disposable build.

## Download and settings checks

The model tool installed the pinned pack in a disposable external location. All three archives and expanded files matched the earlier study. An interrupted second download resumed with the exact byte range. A corrupted third file failed verification and was the only retry. Fixture tests cover exact gzip size, trailing data, unsafe links, malformed catalogs and preference revisions with and without saved profiles.

## Integrated results

The Release DictationBench used the ordinary LocalEngines and Natural formatting with microphone and internet denied. Fixed and Automatic modes ran on the same 647 English, 775 Russian and 750 Ukrainian FLEURS test files. Counts matched the independent study for all 4,344 decodes. Fixed versus Auto edits were 1,200 vs 1,200 on 14,573 English words, 1,019 vs 1,243 on 15,098 Russian words, and 948 vs 954 on 14,371 Ukrainian words. The Mac UI suite verified explicit selection, the separate 39.2 MB download, profiles and Welcome shortcuts. All three example languages keep the original preference until a model button is pressed.

## Build and package

The preview build linked TinyASR, TinyLID and GigaAM on arm64. A separate consumer verified the compressed app and bundled notices with no build directory. Altering a comparison notice failed verification. The source checker verified the upstream Apache license text and pin. DMG verification and the clean consumer found no weights or decoder dynamic library.

## Behavior checks

Fourteen real-time replays with a private app, temporary pasteboard, channel 2 of a generated stereo stream and three prerecorded FLEURS examples exercised fixed hints, keyboard layouts, menu and bar changes, app assignments, Automatic fallback and Clean mode. Each inserted the independently resampled transcript once, restored the private board and kept settings. One English example had four edits after a 48 kHz round trip and three in the 16 kHz file. The other two had none. No live microphone or user windows were involved.

A 60-second repetition yielded 102 words. Three in-flight cancellations followed by retries, ten decodes interleaved with five unloads, TinyASR → GigaAM → TinyASR, model removal, same-length corruption of each archive, repair and re-verification all passed. The unchanged GigaAM copy passed verification. Unsupported CLI hints and pause/context requests failed. Automatic Ukrainian bypassed Qwen in Clean mode.

## Narrow display fixture

- [x] Keep the 725 × 550 and 790 × 610 assertions intact when a narrow primary display constrains newly presented windows. In the initial stable run both tests read width 624, identical to the primary visible frame. The other 143 tests passed. Exercise the real window before replacing test content and verify both distributions again.

A private AppKit fixture reproduced the 624-point constraint on first presentation. Ordering the test window before setting its size preserved the original expected dimensions. Both the stable and preview test suites passed with this change. The production window is unchanged.

## Summary of Changes

Added TinyASR for English, Russian and Ukrainian with one optional verified download, Welcome shortcuts, keyboard and recording overrides, profiles, automatic language detection and the Ukrainian formatting safeguard. Existing selections stay intact. The decoder and detector run on device. The source tree, package and docs carry both model and decoder references.

The final release benchmark reproduced all six error counts in a second 4,344-decode pass. make lint lint-release, make integration-test dmg DISTRIBUTION=preview and make verify check-package check-release DISTRIBUTION=stable passed. Counts were 253 core, 143 preview, 145 stable, 187 release and 16 site checks, plus the independent runtime, app and installer checks above. A clean standalone native build from a path containing spaces rejected missing attribution or revision text. See [validation](../docs/VALIDATION.md#tinyasr-on-2026-12-30) and [benchmark details](../docs/BENCHMARKS.md#tinyasr). No signing or public binary release was requested.
