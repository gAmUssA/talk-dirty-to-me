---
# talk-dirty-to-me-egi5
title: Explain dictation outcomes and use per-app profiles
status: in-progress
type: feature
priority: high
created_at: 2026-12-29T04:31:05Z
updated_at: 2026-12-29T05:37:02Z
---

Capture actual delivery results without saving speech or document data. Let people assign saved profiles to apps and keep manual control. Exercise live editor paths and compare mixed English and Russian prompts.

- [x] Map capture, recognition, delivery, recovery and preference contracts and define ADRs.
- [x] Report the actual attempt, outcome, timing and model with privacy-safe reasons and tests.
- [x] Add the report to the menu and review UI with explicit copy and clear controls.
- [ ] Exercise the delivery changes in disposable editors and document remaining device checks.
- [x] Persist and validate opt-in app assignments with upgrade and downgrade coverage.
- [x] Freeze the effective profile at recording start and preserve manual selection and delivery safeguards.
- [x] Add accessible assignment and override controls and test the real interface.
- [x] Evaluate paired bilingual examples and document findings and limits.
- [ ] Run local regression suites, lint, package checks and update release notes.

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
