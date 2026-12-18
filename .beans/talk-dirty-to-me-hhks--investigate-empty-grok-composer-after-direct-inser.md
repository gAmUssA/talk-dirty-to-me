---
# talk-dirty-to-me-hhks
title: Investigate empty Grok composer after direct insertion
status: todo
type: bug
priority: high
created_at: 2026-12-18T17:58:36Z
updated_at: 2026-12-18T17:58:36Z
---

A user on Talk Dirty to Me 0.1.3 (59) and macOS 27.0.1 saw an unconfirmed insertion warning in the Grok chat field. No text appeared before the user could copy. The diagnostic reported Direct insertion, Web editor, Single range and Secure Input off. The exact host and type of field still need confirmation. The user asked to defer this investigation until after the model work.

- [ ] Reproduce in an isolated draft or fixture and identify the host and editor capabilities.
- [ ] Distinguish an available delivery path from a confirmed write in the diagnostic.
- [ ] Verify the correction with the failing field and control cases. Preserve secure-field checks, target checks and manual Copy when the result is ambiguous. Do not retry uncertain writes automatically.
