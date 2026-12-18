---
# talk-dirty-to-me-q9u1
title: Check disk image tooling after the macOS 27 deprecation warning
status: todo
type: task
priority: low
created_at: 2026-12-18T12:51:03Z
updated_at: 2026-12-18T12:51:03Z
---

While verifying 0.1.3 on macOS 27.0.1, a read-only mount without quiet output warned that `hdiutil attach` and `hdiutil detach` are deprecated. The image mounted, verified and ejected successfully. The packaging and Finder tests still use these commands with quiet output.

- [ ] Check which supported macOS versions provide the suggested `diskutil image attach` and `diskutil eject` operations, including the shadow file used by the Finder tests.
- [ ] Keep read-only validation, writable image creation, hidden mounts and cleanup on failure covered when updating the commands in `scripts/dmg.sh` and `scripts/tests/test_finder.sh`.
- [ ] Run `make check-release DISTRIBUTION=stable` and inspect the resulting Finder layout on a test Mac.
