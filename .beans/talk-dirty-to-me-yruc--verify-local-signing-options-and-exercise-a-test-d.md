---
# talk-dirty-to-me-yruc
title: Verify local signing options and exercise a test download and Homebrew installation
status: completed
type: task
priority: normal
created_at: 2026-12-14T15:48:41Z
updated_at: 2026-12-14T16:44:09Z
---

Keep the production signing gate intact. Exercise the first test release in isolation and document what a tester can verify.

- [x] Check local and alternate Developer ID identity sources and App Store signing setup
- [x] Build a signed test artifact and verify its install path
- [x] Upload the test to GitHub with explicit trust and compatibility limits
- [x] Prove the cask path and leave production signing gated

The user and system keychains have one usable Apple Development and three Apple Distribution identities. No Developer ID Application certificate appeared, including expired names and indexed candidate exports. A local Apple Development dry run succeeded. Cloud-managed identities are a separate service. A test build cannot claim Developer ID notarization.

The app, embedded Swift library and test disk image are signed with Apple Development. codesign, the entitlement comparison and the read-only mounted app passed. syspolicy_check correctly reported a missing notarization ticket. See [ADR 0041](../docs/adr/0041-macos-distribution.md).

The clean pull-request and main checks passed 61 package tests, 28 native tests and 62 release checks. The [first test release](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.1) targets b046d46. The draft files and anonymous public download match the local signed disk image and checksum.

## Summary of Changes

Published a separate Apple Development preview and test cask. [Homebrew on a fresh Mac](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49338308940) installed it and verified the bundle. The GitHub Actions artifact, GitHub Releases download and local disk image match. Production signing still requires protected credentials, approval and notarization.
