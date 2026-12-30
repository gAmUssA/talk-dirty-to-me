---
# talk-dirty-to-me-urp2
title: Follow the active keyboard for dictation with an explicit language override
status: completed
type: feature
priority: normal
created_at: 2026-12-30T00:01:36Z
updated_at: 2026-12-30T01:08:54Z
---

Add opt-in keyboard-based language selection for supported engines. Preserve saved settings and verified app profiles when the user overrides a recording. Do not publish a signed binary.

- [x] Establish engine support and safe fallbacks with prerecorded inputs. Map preference, profile, capture, recognition and UI boundaries. Write the ADR.
- [x] Verify keyboard selection and request freezing, language recognition, unsupported and ambiguous layouts, and upgrade compatibility.
- [x] Expose the choice and override without stealing the original editor, including guidance and accessible feedback.
- [x] Test the saved options and one-recording override in isolated windows and recordings, with no microphone or writes to user apps.
- [x] Run the full app, preview, package and website checks. Document the measured scope and limits.

## Boundary map

- macOS Text Input Sources supplies its first BCP 47 tag on the main thread once before any async editor check, only if the settings or an active assignment could use the keyboard. A pure parser returns a supported hint or no hint. Verify with the read-only TIS probe and make core-test.
- Setup, AI Models, recommendations, profile save/apply and reset go through PreferencesController and PreferenceStore. Persist only the language choice with existing profiles and settings. Gate new values at revision 11 and preserve v1–10 behavior. The app and Practice use the same selection. Verify with make core-test integration-test.
- DictationCoordinator hands the layout snapshot and the verified app profile to DictationSession. Only the live recording control can override that request. The panel and accessibility labels reflect the choice. Stop freezes it for SpeechRequest, LocalEngines, cleanup and vocabulary. No changes to insertion, history, keyboard, clipboard or reports. Verify with make core-test integration-test and an isolated editor replay.
- Corpus owns the optional Ukrainian sample group, with schema 3 only for manifests containing uk. Fixtures and NoiseFixtures write through Corpus, Measure and DeliveryProbe validate, Options accepts only supported Whisper probe codes. Existing manifests and summary structures remain usable. Verify with make bench integration-test and prerecorded DictationBench probes for en, ru and uk.
- Validate release integration using make verify check-package check-release DISTRIBUTION=stable, make integration-test dmg DISTRIBUTION=preview, npm test in Tests/Site and review of the assembled fragment. No new production library or automatic downloads.

## Session and language evidence

54 focused Swift tests passed. The primary-tag probe read only input-source metadata, with 17 English, four Russian and three Ukrainian layouts available. The GigaAM GGUF language table omits uk. The pinned Whisper decoder accepted uk on actual clips, with 100 errors across 1,423 reference words for the first 70 FLEURS readings. ADR 0081 sets the contract.

To keep the non-key recording panel accessible, the menu bar will also provide a language submenu. Idle choices go through PreferencesController and affect the default. During capture the same submenu sends the request ID to DictationSession, exactly like the panel. Stale actions must leave both untouched. Verify with make integration-test and isolated replay.

## Isolated replay

Ten recorded FLEURS checks passed on Apple silicon. The app handled the live selection, stop, model request and insertion into a disposable NSTextView. The test fed the capture buffer instead of opening a microphone and passed paste events directly to the fixture with an isolated pasteboard. A TIS layout fixture provided the keyboard tag without changing the system. This verifies the in-process path and request isolation, not external app delivery. First-run, preferences, accessibility and preview checks are running.

## Checks on the feature

244 core tests and 137 preview integration tests passed with zero skipped. The native welcome picker leaves the example unsaved until confirmed, then chooses Whisper with Ukrainian without downloading. Verified high contrast selected labels in light and dark panel captures and repeated all 10 local replays after that change. NoiseFixtures preserved uk, schema 3 and all 17 reference words in both filtered and hum control sets. The new setting only reads the current keyboard's first tag. See [ADR 0081](../docs/adr/0081-keyboard-language.md).

## Verification

The preview and stable targets passed make integration-test dmg DISTRIBUTION=preview and make verify check-package check-release DISTRIBUTION=stable. Results include 244 core, 137 preview, 139 stable and 187 release-tooling checks with no skips. All 16 isolated Chrome checks and make lint lint-release passed. An additional five full coordinator checks used in-process mouse events or the menu and preserved the foreground key window, default preferences and temporary clipboard. Eleven isolated Swift test runs failed as expected with individual guards removed. After restoring the files, all 12 focused tests passed.

Whisper on 750 Ukrainian test recordings made 1,203 word edits with automatic pause splitting, 1,055 without it, and 1,035 with an explicit uk hint. On 70 of those clips, selecting Russian in error caused 1,117 edits compared with 100 for Ukrainian. Preserve Auto by default. Parakeet recognized Ukrainian automatically as well. Its decoder ignores hints.

Eight native tests caught seven deliberate faults in a disposable source copy. All 137 passed on restoring the original code. Five invalid CLI combinations returned the usage error and no output. The recheck matched the results for 2,172 distinct FLEURS recordings, 23 TinyASR trials and the paired Ukrainian comparison. All 176 local study files passed checksum verification.

## Summary of Changes

Added Follow Keyboard Layout in the Mac app and a per-recording language control in the panel and menu. Whisper accepts English, Russian and Ukrainian. GigaAM Multilingual v2 and both Qwen models accept English and Russian. Unknown or unsupported input languages use Auto. Existing preferences stay unchanged until the user makes a choice. Documented the decision in ADR 0081 and the language comparisons in [Benchmarks](../docs/BENCHMARKS.md#keyboard-language-comparison). Kept TinyASR in a separate local prototype.
