# 0052. Preview the captured destination and protect undelivered text

## Status

accepted

## Date

2026-12-15

## Context

Opening the waveform menu can change focus. Checking the foreground app again to label a recording can show the wrong editor, especially in Spotlight. Starting a second recording used to destroy an undelivered phrase before the microphone or secure-field checks succeeded.

## Decision

Extend [0003](0003-session-ownership.md) and [0051](0051-rex-and-split-panes.md). Derive the intended action from the editor captured for this request and the paste setting in its snapshot. Show only the owning app’s display name and action. Withhold the name for Copy only, Practice and protected destinations. Never read a window title or document to populate the panel. The label grants no permission to insert. Revalidate the original destination at delivery.

The coordinator maintains a single pending result in memory. Set it aside during a new editor attempt. Restore it when that attempt is blocked, cancelled or fails. Replace it on a new delivery or when the new text needs manual copy. Practice never consumes this slot. Only a successful explicit copy, explicit **Discard Text**, replacement or shutdown clears it. Dismissing a status message and checking an editor leave pending text alone.

## Consequences

Unsent text can outlive several attempts. No new automatic paste, replay, transcript file or Accessibility request is introduced. The user can inspect another destination without sending the previous phrase there. The panel shows an intention and delivery can still fall back to Copy.
