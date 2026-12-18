---
# talk-dirty-to-me-9qwe
title: Verify 0.1.3 and update the Mac download guide
status: completed
type: task
priority: normal
created_at: 2026-12-18T12:37:25Z
updated_at: 2026-12-18T12:47:28Z
---

[PR 27](https://github.com/gAmUssA/talk-dirty-to-me/pull/27) fixed web field delivery in Claude Desktop and Chrome. Publish the verified build and keep the installation instructions aligned with the public assets.

- [x] Check the merge and confirm the tested release input, bundle identity and Sparkle pin.
- [x] Verify both Apple acceptances and the signed DMG.
- [x] Match GitHub, the public feed, the older Sparkle client and the clean Homebrew install.
- [x] Update the download links, hash and web editor instructions.
- [x] Test both the site and Mac delivery paths and record the evidence.

[Run 59](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995) used the same merged commit as [run 58](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232463484). Each passed 150 core, 81 preview, 83 stable and 187 distribution checks. The SHA-256 of the downloaded Actions artifact matched both the metadata and the upload log. The included app ZIP was verified before signing.

[Signing](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995/job/154941640073) completed with two Apple acceptances. The signed artifact matched its uploaded digest. The image matched its checksum and passed stapled ticket, Gatekeeper, Finder and distribution policy checks. The DMG contains 26,547,024 bytes with SHA-256 a94c9938e11443fd270701f1e055bd3686490c42ef26f2326ae74abd81d3dbad. The signed feed passed verification and rejected a repeated build number. Two guide assertions failed before the instructions changed. All 13 browser tests then passed.

The three [published files](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.3) matched the signed artifact. In an isolated Sparkle check against the live feed, the 0.1.2 client settings found build 59. The current client reported no update and a mismatched key failed. The [merged cask](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/14) matched the version, URL and digest. The [clean install](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/50232495995/job/155142559747) passed. The installed app on the development Mac was left in place.

## Summary of Changes

The README and [install page](https://gamov.io/talk-dirty-to-me/#install) use the verified 0.1.3 DMG and checksum and explain the temporary paste setting and Copy option. The page calls out clipboard managers. [Validation](../docs/VALIDATION.md#stable-013) records the release and links to the Claude Desktop and Chrome editor checks. [ADR 0066](../docs/adr/0066-web-editor-paste.md) covers the delivery behavior.

All 13 local browser tests passed with the final links. The same checksum block in each guide accepted the public download in zsh and Bash, and rejected a damaged copy. The clean Mac install and all four release jobs passed. The Sparkle check used isolated preferences and did not install an update.
