# 0055. Switch speech settings together on explicit selection

## Status

superseded by 0079

## Date

2026-12-15

## Context

Changing from a bilingual message to a terminal can take several settings changes. Choosing GigaAM through the recommendation could also inherit a monolingual override from a previous engine. A drive check can finish after the app and its menu open.

## Decision

Extend [0021](0021-language-choice.md) and [0037](0037-static-gigaam-runtime.md). The dedicated English + Russian setup action and the GigaAM recommendation set GigaAM and Multilingual in one save, preserving the style. Show Speech for explicit download or drive access. General setup, a normal launch and replaying an example leave existing selections alone.

Let users name a combination of speech engine, effective language and style. [Revision 7](../../Sources/DictationKit/STATE.md#preferences) stores at most eight combinations in the existing preferences record. The settings controller is the only writer. The waveform menu and Settings derive the active profile from an exact match. Removing a name leaves current settings and files unchanged. Profiles leave cleanup engine, microphone, privacy, shortcuts, pause handling and vocabulary independent.

Switch only by explicit action while idle. Refresh the relevant inventory before committing. Recheck availability and that the user has not changed settings in the meantime. If the model is missing, keep the current selection and offer Storage. Never trigger a download. Preserve the [first-volume check](0033-first-volume-check.md). A newer local scan cancels and replaces the previous one. Waiting callers follow the replacement until it finishes. Folder changes and quit invalidate scans. Loading still requires the usual model verification.

## Consequences

A recording keeps its own snapshot. A profile name cannot grant access, change a recording in progress or weaken a destination check. The user must choose a profile when switching apps. The app does not observe launches or persist associations with other apps. Automatic selection would need another decision and explicit consent.
