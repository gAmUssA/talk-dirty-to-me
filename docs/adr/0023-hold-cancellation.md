# 0023. Accept Escape while the recording shortcut is held

## Status

accepted

## Date

2026-12-14

## Context

This supersedes ADR 0012. Carbon matches exact key modifiers. A process-local event probe reproduced an accidental finish when Escape was pressed with the push-to-talk modifiers still down. A global event tap would require observing unrelated input.

## Decision

Keep a single Carbon application event handler and RegisterEventHotKey presets. Pair key presses and releases, reject repeats and preserve the last working binding on conflict. Register plain Escape only during an active session. While starting a held session, also register Escape with the preset’s modifiers. Remove both on completion. Disarm the pending release after cancellation so it cannot finish another recording.

## Consequences

A conflict can leave one cancellation key unavailable. Report it in settings and keep the panel and menu controls available. Test both registrations, cancellation, late releases and conflict cleanup. Never subscribe to a general keyboard event stream.
