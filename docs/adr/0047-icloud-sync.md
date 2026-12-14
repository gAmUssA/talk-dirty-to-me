# 0047. Evaluate optional iCloud sync separately from history

## Status

proposed

## Date

2026-12-14

## Context

A person using two Macs might want the same names and spellings on both. A transcript can be much more sensitive than a vocabulary entry. Today the app requires no account, and the [application plan](../APP-PLAN.md) keeps dictation local. Enabling [local history](0046-local-history.md) must never opt someone into a cloud transfer.

## Decision

Explore a [private CloudKit database](https://developer.apple.com/documentation/cloudkit/ckcontainer/privateclouddatabase) with disposable data. Start with a user-selected [vocabulary](0035-glossary-scope.md). Require explicit opt-in on each device. Consider sharing selected history entries only as a separate later decision. Never sync recordings, model weights, folder permissions, clipboard contents, app identifiers or pending results.

Keep sync outside capture, recognition, cleanup and delivery. Local use must work offline, signed out, or after a quota error. Validate account changes, conflicts, duplicate events and offline edits on two Macs. Deletion and expiry must win over an older device reconnecting. Explain the difference between disconnecting one Mac and deleting shared records.

Before acceptance, document the versioned schema, account isolation, protection of text, retention and erase behavior. Verify entitlements and provisioning in a development container. Update the privacy promise, consent screens, data contracts and distribution checks before any user data leaves a Mac.

## Consequences

Sync adds network, account and recovery failure modes. This proposal adds no entitlement, cloud container or network path. Local history can ship independently. Track the feasibility test in `x9nk`.
