# 0011. Use a short local clipboard lease for paste fallback

## Status

accepted

## Date

2026-12-14

## Context

A synthetic paste may be consumed asynchronously. A blind clipboard restore can overwrite something the person copied meanwhile. Universal Clipboard can distribute private data to other devices.

## Decision

When enabled, snapshot a bounded set of ordinary pasteboard items before replacing it. Decline concealed, promised, unreadable or oversized data. Write the transcript for the current host only and send Command-V to the verified PID. Restore only if the pasteboard change counter still matches. An explicit copy is separate and stays local.

## Consequences

The clipboard is briefly occupied. Clipboard monitors may observe the paste. Apps that consume paste slowly may require manual copy. Refuse a second lease until the first ends and restore any live lease on quit.
