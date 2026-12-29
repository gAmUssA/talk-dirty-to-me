---
bump: minor
---

### Added

- In **Settings → Profiles**, choose **Assign App…** to [use a saved model, language and style in a specific app](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0079-application-profiles.md). Choosing a profile manually pauses assignments. Resume them from the waveform menu.
- With app profiles on, Talk Dirty to Me can [load the selected model while you speak](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0080-prepare-speech-during-recording.md) to shorten the wait after a switch.
- Open [**Last Dictation Report…**](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0078-last-dictation-report.md) from the waveform menu or Overview to see the editor, attempted delivery, outcome, model and processing time. The report stays in memory and excludes your words and app names.

### Fixed

- If a destination becomes protected while preparing a paste, dictation discards the text even if the previous clipboard cannot be restored.
