# 0044. Resolve the focused editor before each write

## Status

superseded by 0049

## Date

2026-12-14

## Context

Applications can report a window, a text fragment or a composite editor as the focused element. One range attribute can be missing. A selectable read-only view also has a caret. The first version mapped these failures and missing Accessibility consent to the same Copy message. Blindly selecting the first text field in a window could put a transcript in the wrong draft.

## Decision

Extend [0010](0010-focus-and-insertion.md), [0025](0025-verify-delivery.md) and [0028](0028-caret-and-paste-ownership.md). Query the foreground app, then system focus or the focused window’s explicit focus link if necessary. Follow a wrapper’s focus link only when the target belongs to that wrapper. Allow a focused text fragment to resolve to its enclosing text editor. Inspect at most 32 ancestors for protected input. Reject cycles, foreign owners and unverifiable protection. Never enumerate sibling fields or read document text.

When the user requests dictation or **Check Editor** in an Electron app, use its [documented accessibility flag](https://www.electronjs.org/docs/latest/tutorial/accessibility) to expose the renderer to an authorized client. This is process-local. Never prompt for access from a background probe.

Require an edit capability and one valid UTF-16 range. Reconcile the single and multiple range attributes. Verify the process, containing window when exposed, control, role and original selection before writing. Use only the verified current control. Confirm both direct replacement and optional paste by the expected caret displacement. Keep the clipboard lease and never retry an uncertain write.

## Consequences

Check Editor shares the detector without recording, writing or using the clipboard. The Copy panel explains permission, selection and editor failures. An editor that masks its selection, reformats text, or reports a delayed update can still require a manual check. Known secure input blocks delivery. The app stores no editor identity or content on disk.
