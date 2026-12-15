---
# talk-dirty-to-me-qxcj
title: Recover previous dictations from optional local text history
status: todo
type: feature
priority: high
created_at: 2026-12-14T17:20:43Z
updated_at: 2026-12-15T07:31:39Z
---

Proposed only. Let people recover a phrase after an editor drops it. Preserve the default of no archive. See ADR 0046 and the app plan.

- [x] Validate Copy Last with an explicit opt-in and a short retention choice
- [ ] Define the versioned local text record, expiration and migration before saving
- [ ] Offer search, copy, delete and clear all with a pause switch
- [ ] Exclude audio, Practice, cancellation, blocked, discarded and unconfirmed results
- [ ] Test expiration, restart, deletion and disabled behavior without touching personal data

The memory-only experiment shipped in nn88 with a fixed ten-minute lifetime and an explicit switch. ADR 0053 covers this separate step. Searchable on-disk history and sync require their own consent and storage decisions.
