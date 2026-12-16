# 0046. Offer local text history only with consent

## Status

superseded by 0058

## Date

2026-12-14

## Context

An editor can close just after delivery. The pending **Copy** action helps when insertion fails, but it cannot recover a previous completed result. [Hex](https://github.com/anomalyco/hex#what-it-does) offers searchable history and a last-dictation shortcut. Automatically archiving every dictation would change the [in-memory session contract](0003-session-ownership.md).

## Decision

Test a memory-only **Copy Last** option before adding an archive. It would expire at quit or when cleared. A separate, off-by-default history switch could offer short-lived storage, search, copy, pause, delete and clear all. Show the retention period and deletion choices before enabling storage. Copying always requires a user action. A recovered result never replays automatically into a window.

For a prototype, the coordinator would submit final text only after confirmed delivery or successful manual copy. Exclude audio, Practice, cancelled and discarded sessions, protected input, unconfirmed writes and destination metadata. Use one request identity to avoid duplicate entries. Recheck consent before writing. A history failure must leave delivery and Copy available.

Before implementation, specify versioned, per-user storage separate from model folders, retention limits, data protection, upgrades and deletion in the [state contracts](../../Sources/DictationKit/STATE.md). Test expiry during sleep and across restarts. Deleting an entry must also remove its searchable representation.

## Consequences

Recovery would become possible at the cost of retaining sensitive text. Users must be able to turn history off and erase existing data. The proposal leaves the current application unchanged and grants no permission to sync. Track the experiment in `qxcj`.
