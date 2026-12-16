---
# talk-dirty-to-me-qxcj
title: Recover previous dictations from optional local text history
status: completed
type: feature
priority: high
created_at: 2026-12-14T17:20:43Z
updated_at: 2026-12-16T00:45:07Z
---

Preview 8. Let people recover a phrase after an editor drops it. Preserve the default of no archive. See ADR 0046 and the app plan.

- [x] Validate Copy Last with an explicit opt-in and a short retention choice
- [x] Define the versioned local text record, expiration and migration before saving
- [x] Offer search, copy, delete and clear all with a pause switch
- [x] Exclude audio, Practice, cancellation, blocked, discarded and unconfirmed results
- [x] Test expiration, restart, deletion and disabled behavior without touching personal data

The memory-only experiment shipped in nn88 with a fixed ten-minute lifetime and an explicit switch. ADR 0053 covers this separate step. Searchable on-disk history and sync require their own consent and storage decisions.

ADR 0058 and the local data contract define the encrypted v1 archive and separate key, consent at recording start, expiry, migration and explicit erasure. No migration of settings or model files is required.

make lint core-test passed 126 tests and make lint integration-test passed 65 native tests. The store rejected conflicting writers, corruption, oversized files, missing keys and unknown versions. Tests used controlled dates, temporary directories, isolated keys, private clipboards and synthetic phrases. Paused, cancelled, blocked, discarded and unverified output created no entries. A successful explicit Copy redeemed the original recording consent once.

The 68 native tests include reopening Settings, enabling from Privacy, pausing, resuming, filtering bilingual text, copying to a private clipboard, deleting a result and confirming Clear All from a filtered list. Visual checks at the minimum window size found an unnecessary Show More action on an already visible phrase.

The ordering regression originally opened an invalid archive. The Keychain retry regression originally left a key after removal failed. Both now pass. make lint test passed 126 core tests and 72 native tests, including the two retention decisions, late matches, clipboard fidelity, lock recovery and Retry Key Removal. No real microphone, editor data, login key or personal pasteboard was used for these History checks.

## Summary of Changes

Implemented ADR 0058. History is off by default. Enabling it stores at most 100 encrypted phrases on the Mac with a separate local key. Only confirmed delivery or an explicit successful pending copy can save text. Search can reveal a matching word near the end of a long phrase. Copy returns the entire phrase. Retention, pause, erase and retry are available in Settings. Sync stays out of scope.

The final window run passed 73 native tests, including the window-local Command-F and Escape checks. The revised helper text measured 6.01 to 1 in Aqua and 7.01 to 1 in Dark Aqua. A signed app on a consenting Mac is still needed for login Keychain and live editor validation.
