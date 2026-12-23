---
bump: patch
---

### Fixed

- **Check Editor** and dictation can now [wait briefly for the cursor](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0069-editor-readiness.md) when a text box is still loading. If you switch fields, the app keeps the text available for Copy when safe. It never sends the same dictation twice.
