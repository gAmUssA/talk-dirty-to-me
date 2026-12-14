---
# talk-dirty-to-me-x9nk
title: Evaluate opt-in iCloud sync for chosen dictation data
status: todo
type: feature
priority: deferred
created_at: 2026-12-14T17:20:43Z
updated_at: 2026-12-14T17:20:43Z
---

Proposed only. Treat sharing data between a person’s Macs as a separate choice from local history. See ADR 0047 and the app plan.

- [ ] Validate whether users want their word list, selected transcripts or both
- [ ] Prototype a private CloudKit container with disposable data and an explicit per-device switch
- [ ] Define versioning, account scope, deletion, expiry, offline changes and conflict behavior
- [ ] Verify that a second Mac cannot restore deleted or expired entries or mix accounts
- [ ] Keep the existing local path independent of an iCloud account, network and entitlement

Local history dependency for any transcript sync is talk-dirty-to-me-qxcj. Vocabulary can be evaluated separately under talk-dirty-to-me-g2om.
