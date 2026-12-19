---
bump: patch
---

### Fixed

- Dictation could leave the Grok Bot message box and VS Code editor empty. With **Privacy → Allow temporary paste** on, Talk Dirty to Me now [pastes once in these editors](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0068-grok-vscode-insertion.md). With it off, choose **Copy** after dictating.
- **Check Editor** labels the planned delivery method. If the clipboard cannot be preserved, the app explains that choosing **Copy** will replace it.
