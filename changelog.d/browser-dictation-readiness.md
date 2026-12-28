---
bump: patch
---

### Fixed

- Dictation can now [wait briefly for a web editor](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0076-browser-dictation-readiness.md) that appears late in a supported browser or Electron app. Wait for the recording cue before speaking. If the destination changes, the app offers **Copy** when safe.
- [Brave web forms](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0077-brave-web-fields.md) now use temporary paste when enabled. Direct insertion could leave the field empty. With temporary paste off, choose **Copy**.
