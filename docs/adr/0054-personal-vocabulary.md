# 0054. Apply personal spellings after local recognition

## Status

accepted

## Date

2026-12-15

## Context

[The glossary experiments](../HEX-MEASUREMENTS.md#vocabulary-and-false-insertions) improved some names. Certain decoders also echoed words the speaker never said. A decoder prompt would leave GigaAM users without the same correction options. People need to see what will change and be able to undo a choice.

## Decision

Adopt the deterministic spelling pass in [0035](0035-glossary-scope.md). Leave decoder hints experimental. Every speech engine feeds the same transcript formatter. Apply the saved list once to Natural or to a completed Clean pass. Verbatim, Clean with no editor and a failed cleanup keep their original text. Approval of a cleanup edit happens before spelling corrections. The word list never enters a speech or cleanup prompt.

Use a preferred spelling with at most one explicit alias. Match complete words and phrases regardless of case. Preserve accents and scripts. Choose the longest match at the current word and never process a replacement again. Keep punctuation and surrounding text. Skip backtick spans and preserve connected paths, flags, addresses and identifiers. Do not learn from other apps, clipboard contents, keystrokes or corrections.

[PreferenceStore](../../Sources/DictationKit/STATE.md#preferences) owns the optional list in revision 6. The settings controller is the only writer. The first explicit save enables it. Pause keeps the list intact. Removing the final entry removes the list. A request uses a snapshot. Release the snapshot on completion or cancellation.

Practice can show what changed and let the user save a spelling and preview it on the same sample. Reapply to the original formatted sample only after a successful save. Keep unsaved inputs and the Practice result transient. Neither is sent to recovery, a document or an archive.

## Consequences

This can fix a recurring transcription or capitalization. A missing or different word still needs a matching alias. A homonym will also match, so use specific phrases, test them in Practice and pause the list or use Verbatim for exact input. Terms saved on the Mac may be sensitive. Deletion, pause, a short list and a visible preview limit exposure. Any future speech prompt or sync needs a separate decision.
