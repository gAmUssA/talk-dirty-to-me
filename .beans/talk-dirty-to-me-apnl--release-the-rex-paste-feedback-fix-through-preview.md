---
# talk-dirty-to-me-apnl
title: Release the Rex paste feedback fix through Preview 7
status: completed
type: task
priority: normal
created_at: 2026-12-15T15:59:51Z
updated_at: 2026-12-15T16:05:38Z
---

Publish the verified change from talk-dirty-to-me-kk66 through the development preview. Match all pointers to the same signed image and keep the stable release gated.

- [x] Verify the public DMG and checksum against the tested Preview 7.
- [x] Install through Homebrew on the clean Mac runner and compare its saved artifact.
- [x] Update and validate the downloads, terminal instructions and proof of testing.

The [app build on main](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49577237522) passed. Both assets in the [Preview 7 prerelease](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.7) matched the signed local files. Mounting the public image yielded 33 matching app files. The Apple Development signatures passed. Gatekeeper rejected the unnotarized image and app on the test Mac.

Both the [cask pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49583595962) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49583897850) passed. Homebrew identified an upgrade from Preview 6. The saved Actions DMG and checksum matched the release and local build. The public cask and tap README matched the merge.

## Summary of Changes

Published Preview 7 as a development prerelease and updated the Homebrew preview cask. The README and download page point to its verified image and use the same SHA-256. The validation record explains the reported behavior, the isolated reproduction and how to check a wrapped line in a live Rex session.

The local download page passed 11 browser tests, 13 WebKit width checks and 17 link interactions. Eight isolated shell cases covered the optional local test command. The release checks passed 110 core tests, 58 native tests and 67 packaging checks. The app inputs match the tagged release. The stable channel and notarization requirements are unchanged.
