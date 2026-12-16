---
bump: patch
---

### Fixed

- Dictation can now reach a verified editor when another app keeps macOS Secure Input on. Protected fields and their parents still block recording. Check Editor explains when it cannot verify the field. See ADR 0062.
- Check Editor recognizes a read-only web input even when WebKit reports that it can replace selected text.
