# 0078. Report the last delivery from observed operations

## Status

accepted

## Date

2026-12-29

## Context

[Check Editor](0065-editor-diagnostics.md) predicts a method at one cursor. Focus can change, an editor can decline a write and a posted paste can lose its target. Reusing that prediction or a localized error in a support report could misrepresent the result or leak private data.

## Decision

DictationKit returns a typed receipt after attempting delivery. Record whether a direct write was attempted and whether paste was actually posted. A posted paste stays pending until the existing delayed verification runs. Report clipboard restoration trouble independently. Keep the previous insertion API as an adapter. Never retry a write to collect evidence.

The coordinator keeps one report in memory for real dictation. Bind updates to the request, clear on the next real attempt, explicit removal or quit, and suppress protected outcomes. A restoration failure during a protected transition still discards the text. Display the clipboard warning without offering Copy. Practice and editor checks do not create reports. Measure processing on a monotonic clock from stopping the recording through recognition and cleanup. Use the effective speech engine.

Only fixed classifications, numeric build and OS versions and elapsed time may appear in the report. Exclude text, audio, app and profile identities, paths, clipboard contents, raw errors and accessibility objects. Copying the report is explicit and uses the same local clipboard guard as Check Editor.

## Consequences

Support can distinguish a skipped write from a request with uncertain results. Confirmation depends on the original control and its caret. It cannot prove the contents of a document. The report has no archive, telemetry or dependency on History or Copy Last.
