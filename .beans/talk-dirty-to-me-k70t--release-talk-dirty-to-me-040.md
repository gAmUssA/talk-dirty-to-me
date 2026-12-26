---
# talk-dirty-to-me-k70t
title: Release Talk Dirty to Me 0.4.0
status: completed
type: task
priority: normal
created_at: 2026-12-26T03:51:32Z
updated_at: 2026-12-26T04:46:28Z
---

Publish the merged model library and ChatGPT composer changes through the existing protected workflow. Keep the installed app, settings and private data intact.

- [x] Confirm the tested main commit, channels, version, release notes and site baseline.
- [x] Build on GitHub and verify the exact archive before signing review.
- [x] Verify the Developer ID signatures, notarization, public assets, Sparkle update and Homebrew install.
- [x] Update and test the download links, product page and release evidence with the published digest.

## Candidate

[Run 88](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51886394967) passed 615 checks at `065b609`. All 15 offline browser checks passed against the original download guide. Reviewed the three unreleased notes, signing protection, Sparkle and tap configuration. Dispatched [run 89](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726) on that main commit for 0.4.0.

The protected release workflow produces the DMG, checksum and appcast. Its tap job writes the cask. The README and website publish the URL, version, file size and digest for people downloading directly. Compare the public bytes with `shasum`, then run the site suite offline and with `SITE_URL`. ADRs 0074 and 0075 cover the app changes. Distribution contracts stay unchanged.

## Preflight

The tagged and latest feeds for 0.3.0 matched. Its public DMG, GitHub digest, Developer ID, notarization tickets and cask all verified. The current repository key matched all six signed apps’ settings. Isolated Sparkle clients for builds 54, 59, 64, 69 and 77 found 82. Build 82 reported itself current and rejected a different key. No update was installed.

`make lint lint-release` passed on an isolated copy of the release commit. The 15 baseline tests also passed on the live site. A new browser test failed against the prior guide and all 16 passed with the draft instructions. The current download stays public until the clean cask installation succeeds.

## Tested archive

[The build job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/job/160438560233) passed 202 core, 112 preview, 114 stable and 187 distribution checks. [Artifact 17891429010](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/artifacts/17891429010) matched both the GitHub SHA-256 and the job log. The tested inner ZIP SHA-256 is `fdb4ef1526cc42f7a24e41feaa224b4125873b3151d4c739787b04cf0515e7f0`.

Verified io.gamov.TalkDirtyToMe 0.4.0 (89), arm64, macOS 15.0, hardened runtime, entitlements, model catalog, linked decoder and Sparkle 2.11.0. Configured a copy of the plist and matched every update setting to the prior release. Requested the protected signing review for only this run.

The exact uploaded ZIP also produced an isolated local disk image. It mounted with the custom Finder layout and all 187 checks in `scripts/run-tests.sh` passed again. The original app executable, ZIP, local DMG and checksum stayed unchanged.

## Signing

The protected signing deployment was approved for [run 89](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726) at `065b609`. [Signing](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/job/160448017083) recorded two distinct accepted Apple submissions. [Artifact 17891649078](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/artifacts/17891649078) matched GitHub and the signing log. Verified both stapled tickets, Developer ID chain, custom installer layout, Gatekeeper and distribution policy locally. The mounted app retained the tested executable UUID and its full Info.plist matched the projected configuration.

## Public release

All four jobs in [run 89](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726) passed. [v0.4.0](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.4.0) points to `065b609`. The three anonymous downloads matched the signing artifact and GitHub digests. The public notes matched the three source fragments. The DMG is 26,834,255 bytes with SHA-256 `1ca9b06b3cd3ab32a38d593e17017d7ee309343f48994e3581209fa15a18ec03`.

The tagged and latest feeds matched. Verified both signatures. Sparkle builds 54, 59, 64, 69, 77 and 82 found 89. Build 89 reported itself current and rejected an unrelated verification key. These isolated checks never installed an update.

[Tap PR 19](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/19) merged at `9cfbf04`. Only the stable cask changed. It matches the generated file and public SHA-256. A [fresh Mac runner](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/51892997726/job/160455693705) installed the public cask and verified the app and ticket.

## Summary of Changes

Released Talk Dirty to Me 0.4.0 (89) through GitHub, Sparkle and Homebrew. Pointed both installation guides to the verified release and added instructions for the model chooser, storage, Copy, History and ChatGPT. Recorded the checks in [VALIDATION.md](../docs/VALIDATION.md#stable-040).

All 16 Chrome tests passed on the final local page. The guide command accepted the public DMG and rejected a modified copy. Confirmed the install link and text fit at 375 and 1280 pixels. The browser suite also checks 10 viewport widths from 320 to 1920 pixels. `make lint lint-release` and Node syntax checks passed. No settings, installed apps or model files were changed.
