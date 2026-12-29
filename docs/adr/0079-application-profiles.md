# 0079. Resolve an assigned profile once for a verified editor

## Status

accepted

## Date

2026-12-29

## Context

[0055](0055-manual-dictation-profiles.md) requires a manual switch for every change of task. Watching application activations would also change settings while browsing or recording. Spotlight can own the editor while the previous application still appears frontmost.

## Decision

Supersede 0055’s manual-only constraint. Keep its named combinations, inventory checks for manual selection and independent privacy, shortcut, vocabulary and microphone settings. Let a user assign a saved profile to an app they choose. [PreferenceStore](../../Sources/DictationKit/STATE.md#preferences) owns revision 10 with exact bundle identifiers, existing profile names and an enabled flag. Removing a profile clears its assignments in the same save. Removing the last assignment restores the prior applicable revision.

Resolve the editor owner during shortcut preparation. Apply only speech model, effective language and style to that request. Practice, missing identities and unverified destinations use manual settings. Keep all delivery checks. A bundle identifier is a preference hint and never grants permission. A missing assigned model stops recording and offers a path to fix it. Never download a model or overwrite the default automatically.

After waiting for inventory and microphone authorization, verify the assigned editor, window, selection and security state again. If any check fails, stop before opening the microphone. Keep the same assigned profile throughout the recording.

Allow pausing and resuming assignments. A successful manual profile choice pauses assignments, keeping the new settings in effect until the user resumes them. Store no app paths, usage history or application labels.

## Consequences

No observer or app inventory is needed. The first dictation with another model can take longer. Multiple copies with the same identifier share one rule. Older releases reject revision 10. Remove all assignments before downgrading.
