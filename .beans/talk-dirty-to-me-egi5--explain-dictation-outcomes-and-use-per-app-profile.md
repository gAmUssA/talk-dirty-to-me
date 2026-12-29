---
# talk-dirty-to-me-egi5
title: Explain dictation outcomes and use per-app profiles
status: completed
type: feature
priority: high
created_at: 2026-12-29T04:31:05Z
updated_at: 2026-12-29T05:52:21Z
---

Capture actual delivery results without saving speech or document data. Let people assign saved profiles to apps and keep manual control. Exercise live editor paths and compare mixed English and Russian prompts.

- [x] Map capture, recognition, delivery, recovery and preference contracts and define ADRs.
- [x] Report the actual attempt, outcome, timing and model with privacy-safe reasons and tests.
- [x] Add the report to the menu and review UI with explicit copy and clear controls.
- [x] Exercise the delivery changes in disposable editors and document remaining device checks.
- [x] Persist and validate opt-in app assignments with upgrade and downgrade coverage.
- [x] Freeze the effective profile at recording start and preserve manual selection and delivery safeguards.
- [x] Add accessible assignment and override controls and test the real interface.
- [x] Evaluate paired bilingual examples and document findings and limits.
- [x] Run local regression suites, lint, package checks and update release notes.

## Contracts and verification

- DictationKit's insertion service owns delivery evidence. One synchronous receipt describes the actual attempt, then a delayed verification for posted paste. Keep the original InsertionResult, confirmedPaste and PasteIssue adapter for existing tests and InsertionTrial. Swift test covers private pasteboards, focus, confirmation, blocked and no-retry paths.
- The coordinator owns one volatile report per real delivery. Only the active request and its own paste completion may update it. Settings and the waveform menu review, copy or clear fixed fields. History, Pending Copy, Last Dictation and Check Editor remain independent. Run make integration-test for controller and mounted controls.
- PreferenceStore owns the record. PreferencesController writes the opt-in assignment table, pause state, removals, reset and manual choices. The session resolves one verified editor at preparation from the saved snapshot. Engine and output receive only that session's settings. No new writer in menu or settings and no application monitoring. Swift test covers older records, invalid references and rollback. Run make integration-test for selection and model readiness.
- Use existing benchmark and delivery harnesses on isolated fixtures. Record the exact scope of device coverage. Verify native packaging with make verify check-package check-release DISTRIBUTION=stable.

DeliveryReceipt and PasteReview distinguish direct attempts, actual posting, delayed caret evidence, protected transitions and restoration trouble. Six receipt tests include a local AppKit editor, a refused AX attribute and private pasteboards. The first native run passed 118 tests including six new report lifecycle and redaction checks.

Mounted the report from the menu and Overview. The native screenshots and controls covered both appearances, clearing, preview and explicit copy to a private clipboard. Pending Copy, Copy Last and History stayed independent. make test passed 219 core and 119 native tests.

Revision 10 stores opt-in assignments and pause state with strict app IDs and profile references. Tested legacy revisions, bad records, duplicate IDs, deletion, downgrade, saved channel validation, session freezing and Spotlight separately. The focused Swift suite passed 22 tests.

Resolve against the verified destination before opening audio. The assigned model refreshes its inventory, fails closed if missing and appears in recording feedback. A manual choice pauses assignments only after successful selection. The native suite passed 122 tests, including failure, reset, profile-name redaction and busy behavior.

125 native tests passed. The real sheet and waveform submenu worked in isolated fixtures. Tested pause, resume, replacing the assignment through the SwiftUI menu and removal, including light/dark screenshots. The system app chooser was configured without launching a selected application. The preview benchmark rebuilt against the project lock.

The coordinator must recheck the same assigned editor after model inventory and permission waits, immediately before starting audio. DictationKit produces the decision with its existing focus and security checks. The delivery receipt also needs to preserve a protected transition if restoring the private clipboard fails before posting. The coordinator must suppress the report and recovery text while still surfacing the restoration error. Exercise both in swift test and make integration-test.

The Release benchmark reproduced 1,883/2,093 mixed words with GigaAM and the English hint. Even picking a word from any of five GigaAM outputs reached only 1,927. On three additional synthetic voices the fixed list raised exact case-sensitive spellings from 103 to 143 of 192. Thirteen ambiguous names slipped into the unhinted Russian controls. See docs/PROFILE-ACCURACY.md for the paired results and weaknesses.

With the microphone off, DictationBench delivery confirmed all 384 real model outputs in the isolated AppKit editor. Twelve targeted private paste trials inserted once, restored or retained a newer copy, and rejected protection and focus changes. Live app ownership and intercepted key pairs matched Chrome, Brave, VS Code and Rex. ChatGPT focus metadata matched read-only. Claude had no open foreground window. An extra two-field Chrome run stopped for user input. Confirmed the same-selection switch in real AppKit controls. See docs/VALIDATION.md for remaining device limitations.

The final make integration-test dmg DISTRIBUTION=preview passed 125 native tests with a mounted image. make verify check-package check-release DISTRIBUTION=stable passed 230 core, 127 native and 187 release checks. A disposable copy with seven checks reverted failed the targeted tests as intended. The restored copy passed all 17. Tests/Site npm test passed 16 and the local link check resolved all 29 new destinations. Release notes use a minor fragment. The additional FLEURS split comparison found gains in both speaker groups, from 240 to 337 of 409 marked words and 17 to 25 of 32. Neither measures spontaneous bilingual speech.

## Summary of Changes

[ADR 0078](../docs/adr/0078-last-dictation-report.md) covers private delivery evidence and [ADR 0079](../docs/adr/0079-application-profiles.md) covers opt-in app selection. The waveform menu and Overview show one clearable report without transcript or app data. Settings assigns a saved profile to the verified editor for one request. Manual choices pause assignments. Documented the paired accuracy study, editor checks and remaining consent-dependent trials. No automatic learning, new default or microphone test.

## Visual and delivery checks

The new report and profile controls rendered supporting text at 3.08 to 3.10 against their light backgrounds. The SwiftUI views own the visual treatment. The report and settings data contract stays unchanged. Reuse the app’s adaptive detail color, inspect mounted controls in both appearances and repeat make integration-test and make verify. Include the 48 additional file-based coordinator checks in the device evidence.

- [x] Bring profile and report text above 4.5 in both appearances and verify the mounted controls.
- [x] Confirm the coordinator replay and repeat preview and stable verification.

Measured the actual PNGs from the 127 passing integration checks. Supporting text now reaches 4.89 on the light Profiles form and 4.94 on the light report. The same text reaches 6.89 and 7.68 in dark mode. All 20 sampled regions cleared 4.5. Confirmed the earlier 117 cold-build warnings are confined to the pinned MLX Metal headers in talk-dirty-to-me-jbt0.

The disposable adapter ran 48 cases before and after the contrast change. Each verified the real model, typed result, private clipboard, independent recovery and unchanged saved settings. The final build passed all 125 preview tests, 230 core tests, 127 stable native tests and 187 release checks. All 20 sampled text regions cleared 4.5 again. The archived score files reproduced all 88 paired comparisons, excluding new timing values.
