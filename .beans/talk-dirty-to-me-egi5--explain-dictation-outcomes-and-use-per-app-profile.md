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
- [ ] Persist and validate opt-in app assignments with upgrade and downgrade coverage.
- [ ] Freeze the effective profile at recording start and preserve manual selection and delivery safeguards.
- [ ] Add accessible assignment and override controls and test the real interface.
- [ ] Evaluate paired bilingual examples and document findings and limits.
- [ ] Run local regression suites, lint, package checks and update release notes.

## Contracts and verification

- DictationKit's insertion service owns delivery evidence. One synchronous receipt describes the actual attempt, then a delayed verification for posted paste. Keep the original InsertionResult, confirmedPaste and PasteIssue adapter for existing tests and InsertionTrial. Swift test covers private pasteboards, focus, confirmation, blocked and no-retry paths.
- The coordinator owns one volatile report per real delivery. Only the active request and its own paste completion may update it. Settings and the waveform menu review, copy or clear fixed fields. History, Pending Copy, Last Dictation and Check Editor remain independent. Run make integration-test for controller and mounted controls.
- PreferenceStore owns the record. PreferencesController writes the opt-in assignment table, pause state, removals, reset and manual choices. The session resolves one verified editor at preparation from the saved snapshot. Engine and output receive only that session's settings. No new writer in menu or settings and no application monitoring. Swift test covers older records, invalid references and rollback. Run make integration-test for selection and model readiness.
- Use existing benchmark and delivery harnesses on isolated fixtures. Record the exact scope of device coverage. Verify native packaging with make verify check-package check-release DISTRIBUTION=stable.

DeliveryReceipt and PasteReview distinguish direct attempts, actual posting, delayed caret evidence, protected transitions and restoration trouble. Six receipt tests include a local AppKit editor, a refused AX attribute and private pasteboards. The first native run passed 118 tests including six new report lifecycle and redaction checks.

Mounted the report from the menu and Overview. The native screenshots and controls covered both appearances, clearing, preview and explicit copy to a private clipboard. Pending Copy, Copy Last and History stayed independent. make test passed 219 core and 119 native tests.
