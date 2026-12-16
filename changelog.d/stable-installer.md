---
bump: minor
---

### Added

- Open a disk image with a red waveform, English and Russian instructions and a shortcut to Applications. See ADR 0061.
- In-app update checks require a signed Sparkle feed. This release uses Homebrew or a new disk image for upgrades. See ADR 0060.
- The stable app imports valid dictation preferences from the preview on first launch. If macOS asks again, grant Microphone access to record and Accessibility access to type into other apps. See ADR 0059.
