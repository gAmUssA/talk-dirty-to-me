# 0081. Resolve the spoken language once per recording

## Status

accepted

## Date

2026-12-29

## Context

People switch keyboards between messages. A saved language hint can then be wrong. Detecting the language from a short recording can miss the first words, and following input changes throughout dictation could change the meaning of a recording in progress. A user can also deliberately speak a different language from the one they type.

## Decision

Extend [language selection](0021-language-choice.md) and [app profiles](0079-application-profiles.md) with an opt-in keyboard choice. Read only the primary language reported by macOS Text Input Sources at shortcut time, before any editor check. Retain only a recognized language for the request. Resolve the saved choice after applying the verified profile. Practice uses the global choice. Never change the input source or switch models.

Allow English and Russian hints on GigaAM Multilingual v2, Qwen and Whisper. Whisper also accepts Ukrainian (`uk`). An unknown or unsupported layout uses that model’s automatic mode. A manual choice in the nonactivating panel overrides only the current recording. Reject stale actions, freeze the final choice at stop and keep Ukrainian out of English and Russian filler cleanup.

[PreferenceStore](../../Sources/DictationKit/STATE.md) uses revision 11 only when the stored override or a profile contains `keyboard` or `ukrainian`. Benchmark manifests use revision 3 only for samples labeled `uk`. Older records retain their existing contracts.

## Alternatives

The [recorded comparison](../BENCHMARKS.md#keyboard-language-comparison) found that Whisper can make large errors when the keyboard and speech disagree. Automatic detection is still useful for people who type in one language and speak another. Parakeet accepts no decoder hint. Telegram’s TinyASR handled all three languages in a small prototype. Its separate language detector frequently had too little evidence in the first second. Defer the additional native runtime and download format. The existing engines support the recording control.

## Consequences

Automatic remains the default. The user can override an incorrect hint without moving the insertion point. The app needs no keyboard observer, input monitoring permission, new runtime or model download. A layout change takes effect on the next recording. Older builds cannot read the new choices until they are removed.
