---
bump: patch
---

### Added

- Choose **Check for Updates…** from the app or waveform menu to find new signed releases. **Automatically Check for Updates** is off by default. You choose when to install each update. [How updates work](https://github.com/gAmUssA/talk-dirty-to-me/blob/main/docs/adr/0060-signed-updates.md).

### Upgrading

- Versions 0.1.0 and 0.1.1 need one manual upgrade. Quit the app and replace it in Applications with the copy from this DMG. For a Homebrew installation, run `brew update && brew upgrade --cask --greedy talk-dirty-to-me` instead.

### Changed

- The setup guide explains how to open Privacy and preview an editor report before sharing it. The website and README include the disk image checksum and the Homebrew command for updating this app.
