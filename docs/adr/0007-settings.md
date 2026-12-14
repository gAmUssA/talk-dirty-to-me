# 0007. Version user preferences and keep content transient

## Status

accepted

## Date

2026-12-14

## Context

People need repeatable shortcuts, microphone choice, style and engine settings. Saving audio or transcripts by default would compromise the privacy goal.

## Decision

Encode version 1 preferences as one UserDefaults value. The settings controller is its only writer. Reject unreadable or newer data and require explicit recovery before replacing it. Use the separate model location record for shared storage. Do not persist microphone samples or transcript history.

## Consequences

Preferences last until explicitly reset. New formats require a migration and upgrade tests. Any pending manual copy exists only in app memory until consumed, dismissed or superseded. The user controls clipboard export.
