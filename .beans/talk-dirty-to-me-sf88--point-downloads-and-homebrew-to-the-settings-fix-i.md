---
# talk-dirty-to-me-sf88
title: Point downloads and Homebrew to the Settings fix in Preview 6
status: completed
type: task
priority: normal
created_at: 2026-12-15T14:23:44Z
updated_at: 2026-12-15T14:30:02Z
---

Offer the verified change from talk-dirty-to-me-42bu to people using the development preview. Keep stable signing and the installed app untouched.

- [x] Publish the signed prerelease from verified main and compare the public download with the sealed build.
- [x] Verify the updated preview cask and its install artifact from a clean Mac runner.
- [x] Align the product page, README and validation notes. Check links, the published checksum and the browser tests.

Preview 6 targets the verified merge 55b59e1. The [Mac run](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49556046000) passed 108 core tests, 56 native tests and 67 packaging checks. The public [release](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.6) and local DMG matched byte for byte. All 33 mounted files matched the signed app. Gatekeeper rejected the unnotarized image and app as expected on this Mac.

The [pull request install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49562647544) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49562921604) passed. The archived image and checksum matched the public release. The merged cask retained the app path and showed an upgrade from Preview 3.

## Summary of Changes

Published Preview 6 as a development prerelease. Updated the preview cask, README, product page and validation record to use its verified image. The download instructions now distinguish returning to Preview 5 from returning to an earlier settings format.

The signed public download, Homebrew artifact and checksums matched. The optional test command matched across the release notes, README and page. Eight isolated shell cases verified its scope and failure paths. The updated page passed 11 browser tests, checks at 13 WebKit widths and 17 link interactions. The local build passed 108 core tests, 56 native tests and 67 packaging checks. No change to the stable release, user settings or signing policy.
