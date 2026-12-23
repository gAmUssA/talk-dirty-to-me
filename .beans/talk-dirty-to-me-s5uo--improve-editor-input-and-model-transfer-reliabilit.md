---
# talk-dirty-to-me-s5uo
title: Improve editor, input and model transfer reliability
status: completed
type: task
priority: normal
created_at: 2026-12-23T17:41:26Z
updated_at: 2026-12-23T19:09:22Z
---

Apply the Skyfall review without changing recognition defaults. Keep all editor and model safety checks.

- [x] Diagnose the native test session and map app, state and verification boundaries.
- [x] Recover missing browser accessibility in explicit checks without retargeting a recording. Record the editor ADR and test it.
- [x] Add an input channel check, choice and in-recording silence warnings. Record the audio ADR and test them.
- [x] Resume verified model transfers on the chosen volume. Record the transfer ADR and test failure and recovery.
- [x] Add repeatable background-noise and delivery measurements. Keep the existing recognition policy.
- [x] Verify the complete app, docs and release readiness.

## Scope and proof

The login session was locked with Accessibility granted. Native key-window checks require the user to unlock the console. Keep user settings unchanged.

- ForegroundEditor and TextInsertionService produce focus snapshots. DictationCoordinator can retry an explicit diagnostic only. A check never grants a destination for a later recording.
- PreferencesController owns channel selection and writes preferences. Microphone supplies levels and health for setup, settings, practice and recording, with one input per utterance.
- ModelManager is the writer for install, resume, discard and removal from ModelLibrary and ModelTool. ModelStore and its readers continue to see verified installations only. Staging must survive interruption on the same volume.
- DictationBench writes isolated noise fixtures and measurements for evaluation. Keep shipping recognition unchanged.
- Verify with make core-test, make integration-test, make bench, targeted CLI and UI checks and make verify.

## Editor

[ADR 0070](../docs/adr/0070-browser-editor-checks.md) confines the new wait to Check Editor. The diagnostic returns no writable target. The 27 selected Swift tests passed with warnings as errors, including changed windows, failed links, late ranges, cancellation and protected targets. All 86 native integration tests passed with no skips. The App Intents service logged a connection error in the test host without failing tests. Live checks need an unlocked desktop.

## Microphone

[ADR 0071](../docs/adr/0071-microphone-channels.md) and the preference contract document the per-device selection. Both AVAudio tap interfaces passed stereo routing and probe-only tests. The 25 focused Swift tests and 87 native integration tests passed. The live Core Audio default input UID resolved back to the same device five times without recording audio. A physical multi-input microphone was not exercised.

## Locked-session regression

The complete run passed 179 of 191 core tests. The same 12 AppKit tests needed an unlocked session. An isolated application showed AXApplication as both focused elements while the first responder existed in a non-key window. Require a distinct, unprotected AXWindow before starting any readiness wait. The 55 selected focus, model and record tests passed after adding the guard.

## Transfers

[ADR 0072](../docs/adr/0072-resumable-model-downloads.md) replaces ADR 0039. Setup and Storage share pause and resume. Storage confirms discard and shows obsolete revisions. Both clients use the same directory lock, volume identity and checked HTTPS range response. Test fixtures cover replacement while writing, stale revisions, bad content, partial integrity, cancellation, insufficient space and concurrent installers.

All 32 selected model and record tests passed. A fresh installer resumed a real GigaAM-Dev download twice on a separate external test folder after 20,986,786 and 21,013,499 bytes. Both files reverified at 255,076,352 bytes. Removed only the test copies. Native integration passed 87 tests with no skips.

## Setup and Settings

Pressed the channel 2 and channel 1 buttons in a hosted settings window with controlled levels. Verified the selection on disk for just that device and checked the selected row screenshot. A fresh Setup and Storage pair reported the same GigaAM-Dev partial, with 254 MB remaining. Explicit discard restored the Download action. The cancellation test now waits for a stream event instead of a delay. The native suite passed with 95 stable tests, including the covered delivery window.

## Measurements

[ADR 0073](../docs/adr/0073-delivery-and-noise-benchmarks.md) documents the benchmark boundaries. Rebuilding the two 10 dB controls on the same machine produced 202 identical files. Three passes of 100 clips × three conditions × three decoders agreed on edits and retained terms. The [full results](../docs/BENCHMARKS.md#background-noise-and-delivery) keep synthetic and human results separate. Retained the current pause detector and all defaults.

A covered two-field AppKit window handles the release-to-confirmation trial. The aggregate report separates misses, duplicates, wrong targets and unconfirmed writes. A locked console rejected the run with no measurements. In an isolated source copy, removing the window identity, channel selection, range checking and wrong-target guards made all four regression tests fail. The original sources passed the same four tests. Preview passed 93 native tests and the mounted image checks.

## Review and regression tests

A browser diagnostic can wait twice when a field appears late and still needs a caret. Recheck the original process and window after that last wait. The regression failed before the change and passed in the 27-test follow-up run.

Stopping capture now rejects stalled input even when the next meter update has not run. A controlled past timestamp reproduced a stale recording before the fix. A connected stream of zero samples still reaches the ordinary speech check.

One malformed partial used to prevent a different validated partial from being discarded. The new test failed on that case. Report the damaged model, preserve its files and allow other validated downloads to resume or be discarded. Rechecked both controls in a hosted Storage window. In a separate two-process test on the external drive, one process saved 21,023,837 bytes. A second found the same offset and reverified all 255,076,352 bytes. Removed only the disposable test folder.

## Full model comparison

Repeated all nine configurations for the seven open models with outbound IP blocked. The 81 aggregate reports cover 8,100 timed recognition runs. Counts agreed across all three passes. [The benchmark guide](../docs/BENCHMARKS.md#background-noise-and-delivery) includes the p95 ranges, fixture limitations and reproduction commands. Qwen retained all 60 marked terms on clean fixtures. Multilingual v2 with the English hint made 33 edits across the two noisy sets. No model or profile changed.

In isolated macOS fixtures the event observer allowed a reread on a focus notification or timer and returned a changed result for window changes, app activation and cancellation. All 15 single-process and 12 two-process checks matched. These fixtures exercised synthetic notifications without targeting a user session.

## Recording panel

Checked the actual panel with a long input name and the final countdown. The original single line truncated the name to a few letters. The panel now puts the channel on the warning line and the device below it. Both the default and reduced-transparency views expose the full warning. The destination and countdown remain present during recovery. The preview suite passed 94 checks. A fixed monotonic reference now checks the exact three-second stall boundary.

## Delivery in an unlocked session

The previous key-window prerequisite rejected command-line runs even when both local fields were accessible. Require the local first responder and a unique Accessibility identifier for each test field. The regression failed with the earlier guard. A second mutation without the identifier wrote to an unrelated fixture in the same process. Restoring the guard kept it empty. No changes to the app's destination selection or paste rules.

The stable verification passed 196 core tests, 96 native tests and 187 script checks. With outbound IP blocked, three passes of 100 generated clips on all seven open models confirmed exactly 2,100 single insertions. All 21 field-switch controls stopped a write. See the [stage timings](../docs/BENCHMARKS.md#confirmed-insertion) and [benchmark boundaries](../docs/adr/0073-delivery-and-noise-benchmarks.md).

## Browser identity on direct launches

A disposable browser started directly reported no Launch Services date. The old prerequisite disabled the explicit diagnostic wait for that process. Require the same running application instance, positive PID, unchanged optional date and original window. Only the diagnostic can use the result. A missing date alone never implies a match.

The isolated launch test failed with the required date restored. A fresh Swift test process also exposed an ordering issue in the test fixture. Reuse the native host’s AppKit setup before resolving its PID. Both identity and delivery regressions then passed in eight separate processes. All 94 native preview tests and the preview disk checks passed. [Browser checks and limitations](../docs/VALIDATION.md#local-checks-on-2026-12-23) include the offline Chrome profile and two aborted repeats.

The release notes preview showed three consecutive Added headings for this work. Combined the unsent entries in one minor change fragment so the installer notes list each feature once.

## Summary of Changes

- Restricted the new browser wait to Check Editor and preserved fresh destination checks for every recording. Recorded the rollout and test matrix in ADR 0070.
- Added explicit channel selection per input, a ten-second level check, a digital silence warning and stopped-stream detection in ADR 0071.
- Added validated resumable transfers and discard on the selected drive in ADR 0072. Existing complete models and the default location remain unchanged.
- Added repeatable noisy fixtures and an isolated delivery benchmark in ADR 0073. The comparisons cover 8,100 recognition attempts and 2,100 confirmed deliveries. Retained the current recognizer choices and pause behavior.

Final local verification on the application sources at aa3750d passed `make integration-test dmg DISTRIBUTION=preview` (94 native tests) and `make verify check-package check-release DISTRIBUTION=stable` (197 core, 96 native, 187 script checks). Both local disk images passed checksum and image verification. `npm test` in Tests/Site passed 14 tests. Release notes assembly found two pending fragments and listed each section once. No skips. Native hosts still logged a nonfatal App Intents service connection message.

Isolated browser tests did not send text. Hardware multichannel capture, drive removal during live I/O, and real-world delivery in additional browsers remain manual checks. No new speech engine, dependency, automatic microphone switch or broader paste permission.
