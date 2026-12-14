---
# talk-dirty-to-me-c9dh
title: Resolve the active Spotlight search without targeting the underlying app
status: in-progress
type: bug
priority: high
created_at: 2026-12-14T19:03:49Z
updated_at: 2026-12-14T19:21:19Z
---

The Homebrew build of Preview 2 misses the open Spotlight panel. Diagnose system focus separately from the foreground application. Keep unknown or protected focus safe.

- [x] Inspect the ownership checks, OS behavior and reported reproduction
- [x] Record the focus contract and fix Spotlight targeting and revalidation
- [x] Exercise the resolver, permission failures, focus changes and delivery without looking at personal content
- [ ] Verify the fix in a signed preview and update the public download

Preview 2 resolves the foreground app first. Spotlight is an LSUIElement and can own the system focus without the previous app losing foreground status. The report came from the Homebrew build. Check system ownership before querying any background editor.

ADRs 0049 and 0050. Strict lint and make test passed with 86 core and 33 native tests. A real process-local AppKit panel accepted a bilingual query. A read-only terminal fixture captured a single Command-V pair for its own PID on a private pasteboard. Pane changes, permission loss, selected terminal text, clipboard races, line breaks and controls stopped automatic delivery. Real cross-app tests still require a consenting desktop session.

The final focus checks also exercised a real nonactivating AppKit search panel, a window forwarding focus to its own field and conflicting windows. All 88 core tests passed.
