---
bump: minor
---

### Fixed

- If a browser shows a cursor before sharing its text field, [Check Editor waits briefly and checks again](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0070-browser-editor-checks.md). Each dictation still checks the destination afresh.

### Added

- **Settings → Dictation → Check Input** shows levels for ten seconds and [remembers the channel you choose for each microphone](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0071-microphone-channels.md). The recording panel warns after three seconds of digital silence.
- [Pause and resume model downloads](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0072-resumable-model-downloads.md) in Setup and Storage. Storage shows how much is saved and lets you discard unfinished downloads. The app checks free space on your chosen drive before downloading.
- DictationBench can [generate repeatable noise tests and time delivery](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0073-delivery-and-noise-benchmarks.md) in its own text fields. Reports separate confirmed insertions from missing, duplicate, misdirected and unconfirmed results.
