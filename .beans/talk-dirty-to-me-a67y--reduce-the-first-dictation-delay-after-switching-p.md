---
# talk-dirty-to-me-a67y
title: Reduce the first dictation delay after switching profiles
status: completed
type: task
priority: normal
created_at: 2026-12-29T05:59:17Z
updated_at: 2026-12-29T06:42:23Z
---

Keep the first dictation after a profile change responsive. In a disposable recording coordinator, the same short clips took 543 ms after switching to GigaAM Multilingual and 31 ms on repeat. GigaAM-Dev 10K took 174 ms and 14 ms. Model inventory took 1.35 ms. Check whether the existing loader can absorb that cost during recording.

- [x] Measure cold, repeated and overlapping recognition in a disposable Release build with prerecorded audio.
- [x] Check quick releases, cancellation, model readiness, the manual default and shutdown.
- [x] Choose a bounded loading policy from the results, record its constraints and add regression coverage.
- [x] Run the native and release checks and document the measured limits.

## Contracts and verification

The dictation coordinator owns the moment recording starts and its immutable preferences. ModelLibrary owns preparation and retirement. LocalEngines serializes all model loads, unloads and speech requests. Settings and Practice must keep their existing launch behavior. Do not change storage, permissions, downloads or editor targeting. Run make core-test and make integration-test with the existing lint and packaging gates. Verify a repeated switch using StudioStack models, test-only preferences, a private pasteboard and no microphone or external posts.

No overlap gave 540 and 173 ms median processing time on a switch. Starting without a wait took 543 and 174 ms. Allowing 180 ms brought these to 363 and 23 ms, and 750 ms gave 47 and 28 ms. Each condition checked 48 changes, 48 repeats, a paused manual selection and an unassigned editor. Additional controls hold the simulated delay fixed.

Boundary map for the recording overlap. DictationSession provides a frozen snapshot only during a profile-resolved local recording, including a return to the manual default. The coordinator asks ModelLibrary to preload after capture and feedback start. The library owns the one loading task, readiness and shutdown. LocalEngines remains the only writer of the model cache. Recording should prepare speech alone. The full path stays the default for startup, preferences, folder changes, transfer completion, refresh, Measure and DeliveryProbe. The app’s files, model validation and user settings stay the same. Verify the snapshot with make core-test, the library and callers with make integration-test and make bench, then verify package and release checks.

All 232 core and 130 native tests passed. A real load cancelled during the Multilingual switch retired without a late result, clipboard change or preference change. The first timing comparison across builds matched all 288 first transcripts and 288 repeats. The immediate release was slower in this batch, including already loaded controls. Repeat matched conditions in alternating order with one binary to account for machine load.

[ADR 0080](../docs/adr/0080-prepare-speech-during-recording.md) keeps one serialized recognizer. Warm only installed local speech after capture begins. Let active transfers and existing loads finish. Skip early stops and Practice. A missing drive is reported without disabling future retries. A damaged test cleanup model confirms that only the full path touches it.

The same Release binary ran 18 alternating batches. All 864 switches and 864 repeats matched reference outputs. After 750 ms the median wait fell from 787 to 58 ms for Multilingual and 235 to 24 ms for Dev 10K. An immediate stop showed no consistent gain. [Timing and limits](../docs/VALIDATION.md#first-phrase-after-a-change-of-model) include p95. The seven installed models matched in 42 real-time stereo file replays and 14 further recognitions after a cancelled load. The microphone stayed off.

## Summary of Changes

Start loading the chosen speech model after the recording indicator appears. Reuse one verified recognizer and keep setup, cleanup, transfers and retirement separate. See [ADR 0080](../docs/adr/0080-prepare-speech-during-recording.md).

The four individual guard removals each triggered a regression in an isolated copy. All 19 focused tests passed after restoring the source. The final preview passed 128 native checks and the stable build passed 232 core, 130 native and 187 release checks. Both images mounted. The 16 site checks passed. Twelve report states fit the window and responded to Return. All 40 text samples across light and dark windows at two display scales reached a contrast ratio of 4.5 or higher.
