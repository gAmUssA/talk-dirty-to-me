# 0053. Offer one recent phrase in memory

## Status

accepted

## Date

2026-12-15

## Context

A user can lose a draft after successful insertion. Pending [Copy](0052-delivery-preview-and-pending-text.md) only helps with undelivered or uncertain results. The [history proposal](0046-local-history.md) calls for a smaller experiment first.

## Decision

Extend [0007](0007-settings.md). Keep Copy Last off until enabled in Privacy. Default to the waveform menu. Register a global copy shortcut only at the user's request. Preserve the old binding when its replacement conflicts. Store the [shortcut preference](../../Sources/DictationKit/STATE.md#preferences) alone.

The coordinator owns one in-memory slot. A confirmed insertion or successful manual copy can replace it. Confirmation requires the same field and expected UTF-16 caret movement. For paste, wait for clipboard restoration before checking. Hold off a new recording until this check ends. An unconfirmed paste can only become pending. Exclude Practice, failed, blocked, cancelled and discarded results. Keep the text alone without app names or audio.

Keep a phrase for ten minutes measured with a continuous clock, including sleep. Check the deadline again on access. Copying the slot leaves its deadline unchanged. Clear, disable and quit invalidate outstanding confirmations. An opt-in after recording cannot recover older results. A new opt-in starts empty.

## Consequences

Copy Last copies pending text first. It never types or replays into a field. Clearing the recent phrase leaves pending text and anything already copied to the Mac clipboard alone. Users who want to remove pending text choose **Discard Text**. Searchable storage and synchronization remain separate proposals.
