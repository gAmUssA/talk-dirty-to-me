---
# talk-dirty-to-me-3lrt
title: Make model selection, downloads and drive usage clear on Mac
status: completed
type: feature
priority: normal
created_at: 2026-12-26T01:34:25Z
updated_at: 2026-12-26T02:14:18Z
---

Implement the reviewed SwiftUI ideas with the existing Mac preferences, transfer, permission and private history controls. Keep live recording, shortcut practice, automatic insertion and Copy intact.

- [x] Map app state and the settings, onboarding and history views. Document durable decisions.
- [x] Show purpose, active choice, availability and download size before switching speech models.
- [x] Unify transfer feedback in setup and storage. Announce verified completion in the app.
- [x] Explain storage by category for the selected drive without double counting or reporting offline totals.
- [x] Clarify optional typing access and improve private history timestamps.
- [x] Verify real light and dark layouts, keyboard access, state transitions and regressions.

## Boundaries and checks

- ModelManager writes files and reports progress to ModelLibrary. Signal verification separately. Preserve the fraction callback and the model tool call. Check publication, resume, interruption and rejection with make core-test.
- ModelLibrary owns transfers and reads the selected folder. Setup, Storage and the model picker request installation. Only explicit choices, the existing bilingual shortcut and profiles change the selected engine through PreferencesController. Keep the existing removal, discard, Apple download and drive permission paths. Check with make integration-test.
- Overview and the guide read permissions from PreferencesController. HistoryRow presents existing opt-in records. Keep DictationHistory and the recording panel independent of settings feedback. Exercise both appearances and run make verify. No persisted format changes.

[ADR 0075](../docs/adr/0075-model-library-presentation.md) records how the app shares presentation state, distinguishes verification and keeps model choice independent of transfer actions.

## Model choice

One native sheet presents all nine speech engines. Install actions call ModelLibrary independently of explicit name selection. The chooser preserves the setup return path, installed and selected states, current text engine, purpose and size. The first native run with these controls passed 100 tests in the preview configuration, including the real settings sheet in both appearances. The core installer checks covered interruption, bad bytes, a resumed file, publication and reuse.

## Drive usage

The preview integration suite passed 103 tests. Storage counts installed speech and cleanup assets plus recognized paused or unused files exactly once. A transfer in progress is excluded and labeled. Offline and deferred external folders show no totals. The tests also cover an invalid sibling and a staged file of the correct length with the wrong bytes. Local verification rejected the corrupt file without a completion notice. Captured and checked the chooser and segmented storage bar at the minimum window size and in both appearances.

## Transfer proof

The shared controls use the installer's verification event and one progress object per attempt. A separate local window check downloaded the pinned GigaAM-Dev model through the chooser in a temporary library. Paused at 45,748,678 bytes, resumed through Storage, rechecked all 255,076,352 bytes and opened Review. The selection and preferences matched the starting values. The isolated run passed 104 native tests including this one-off live check. The regular suite checks interruption, verification and failures without the live network.

## Access and history

Overview counts speech and microphone readiness. The optional typing row opens Privacy without requesting access. History keeps its existing opt-in retention and search behavior, with relative times and exact creation and expiry times for accessibility. The isolated AppKit tests initially ran before launch. With the shared window helper finishing launch, both Overview navigation and Escape from the chooser passed in isolation.

## External drive and handoff checks

The live check also closed the chooser mid-download and paused GigaAM-Dev from AI Models at 58,173,022 bytes. Resuming from Storage verified all 255,076,352 bytes. All 110 native tests passed, including that isolated live case.

NSWorkspace reports volume URLs to Settings. For a matching drive, use the existing coordinator refresh and its ModelLibrary inventory writer. Activation, folder selection, explicit refresh, profiles and transfer completion keep their existing paths. Ignore unrelated volumes and preserve the first-run drive check. Verify disconnect and reconnect with make integration-test.

## Summary of Changes

Implemented one native speech model chooser in Setup and AI Models. Separated selection from downloads, added saved amounts, transfer controls, verification and an in-window confirmation. Storage shows the selected folder’s speech, cleanup, paused and unused assets. Overview distinguishes the two requirements from optional typing access. Private History shows relative times with exact save and expiry dates. No preferences, history format or model defaults changed.

A simulated eject initially left the old total onscreen. With the workspace event handler, the same test passed on eject and reconnect. A local check mounted and ejected a disposable read-only volume and observed both changes in the open window. A separate permissions test reproduced a hidden Discard action when an unrelated model was inaccessible. The corrected UI keeps valid unused downloads available without presenting a total.

The complete Swift suite passed 202 core checks with warnings treated as errors and 112 native preview checks without the one-off network, volume and screenshot fixtures. Verified light and dark appearances, the minimum settings size, keyboard dismissal, optional access, History, and the transfer and storage cases. The offline gallery of native example screens also passed 60 view checks in Chrome and 60 in WebKit.
