---
# talk-dirty-to-me-8k9l
title: Release 0.5.0 and show English, Russian and Ukrainian on the Mac site
status: completed
type: task
priority: normal
created_at: 2026-12-30T08:32:02Z
updated_at: 2026-12-30T21:25:20Z
---

Publish the stable app, verify the actual download and show how to try the new languages, app assignments and delivery report. Keep the current public download unchanged until the clean Homebrew install passes.

- [x] Map release inputs, user instructions and website behavior. Exercise the current site before editing it.
- [x] Add the Ukrainian example and a short guide to version 0.5.0. Test keyboard interaction, motion, responsive layout and no-script reading.
- [x] Verify the protected release build, signed GitHub release, app and disk image tickets, Sparkle discovery and clean Homebrew install.
- [x] Use the public file’s version, size, URL and checksum in the website and README. Update validation records and exercise the installer and checksum instructions.
- [x] Run the local release and website suites on the final content before submitting to Pages.

## Contracts and proof

- Mac app release CI assembles changelog fragments and the main commit into a tested app. The protected signing job produces a signed, stapled DMG and signed feed. The publisher verifies the release, writes the Homebrew cask and a clean runner installs it. Use gh run watch, verify-github-release.sh, scripts/dmg.sh verify, the built release feed tool and an isolated Sparkle check. Keep the version, build, app identity and pinned key consistent from the tested app through the public file.
- The site and README describe the public release to Mac users. Their install links, size, checksum and verification command must refer to those same bytes. Verify an independent download, compare the tap and check the command with good, missing and modified test files.
- The static example and controls in site/index.html supply the initial sentence and language values to site/demo.js. That script writes the demo, replay state and language of the live announcement. site/style.css controls layout. Preserve the existing mixed, English and Russian examples, focus and reduced motion. All examples use prepared text. Verify with npm test in Tests/Site, screenshots at phone and desktop widths, and SITE_URL=https://gamov.io/talk-dirty-to-me/ npm test after Pages deploys. No new runtime dependencies, stored preferences or microphone access.

## Baseline

The current site passes all 16 Chrome tests at the 0.4.1 download. Its prepared examples offer English, Russian and a mixed sentence. The README still labels the 0.5.0 features as source-only. The model, language choices and app menus match the app at a009fe0. PR #48 adds the installed version’s What’s New command (ADR 0084). The landing page can keep the same static files and native radio controls. No website storage, telemetry or audio input is needed.

## Site and compatibility checks

A Chrome run on the original site found three options and no version guide. The revised page adds Ukrainian, a shortcut to replay it, keyboard navigation and the new language on the live announcement. All 19 Chrome tests passed. A temporary WKWebView harness with a nonpersistent data store passed 24 checks at 12 widths with scripts on and off. Reviewed 320, 375, 881 and 1280 pixel screenshots and corrected the narrow desktop layout. ADR 0085 covers cached pages. No model, browser microphone or external script is used for the demo.

The settings reader built from v0.4.1 saved a fixture with a profile and microphone channel. The current reader preserved it on load. The previous reader accepted all four restored fixtures after clearing the new features and left seven incompatible records unchanged. Updated the instructions to cover hidden language choices, assignments and profiles. The draft still points to the last verified 0.4.1 download until release verification.

## Additional checks

Replayed the 2,172 prerecorded Google FLEURS test clips twice with the Release DictationBench from a2c6923. The three model files matched the catalog. The sandbox blocked outbound network and microphone access. All 4,344 results used TinyASR without fallback and the six word error counts matched docs/BENCHMARKS.md. Selecting Russian reduced word errors on 775 clips by 224 out of 1,243, or 18% relative to automatic detection. Linked that evidence in the guide.

Forced colors removed the selected state once focus moved away. Added a two-pixel system highlight border and a regression test. A temporary layout check exercised the four examples in Chrome and Brave at 122 viewport widths, with and without forced colors. It verified the microphone notice on the untouched page, then replay and the live announcement. No clipping or overlap was detected.

## Build 107

PR #48 and its main merge e34ba06 passed all 731 Mac and release checks. The [0.5.0 workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770) uses that exact commit. An independent local build with the requested marketing version and build number passed package checks. The clean build reported known C++ warnings in MLX and transcribe.cpp and a metadata notice for the absent AppIntents dependency. Swift warnings remained errors. An isolated native probe using the projected package settings verified the versioned link from both menus with external navigation and microphone access blocked.

## Release gate and static guide

All 731 checks passed in the release job at e34ba06. The signing input matched the job digest, expected executable, app identity, key and version. GitHub requires the protected signing review before notarization.

The Chrome suite grew to 20 passing tests with forced colors. A stricter version assertion then caught the deliberate split between the draft 0.5.0 summary and the current 0.4.1 download. Keep those aligned before publishing.

A new no-script check failed because the Ukrainian sentence disappeared along with its replay button. Added the practice sentence with Ukrainian language metadata. Both focused Chrome tests and all 24 WebKit checks passed. The example and replay also passed seven touch layouts across Ukrainian, Russian and English browser locales. The documentation check resolved 182 local links across seven files.

## Published 0.5.0

[Run 107](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52723028770) finished all four jobs. The [tag and notes](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.5.0) match e34ba06 and the five assembled fragments. The public DMG, checksum and appcast match the signed artifact byte for byte. Both Apple submissions were accepted. Both tickets, Gatekeeper, the Mac distribution check, mounted app UUID and projected update settings verified. [Tap PR 21](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/21) changed only the stable cask. Its version, URL and checksum match the public DMG, which installed on a clean Mac runner.

All eight older Sparkle builds (54 through 94) discovered 107 from the live feed. Build 107 reported itself current and rejected a mismatched key. These isolated probes used update discovery only.

## Download guide and installation

The website and README now use the tagged DMG (27,521,856 bytes, 27.5 MB on the page) and its SHA-256 `5d5a826905f3d9abee4702e0ff49d0f19aeadfcd148763b96c5dfb78db792b3e`. The two command blocks matched the known checksum command exactly. With isolated home directories containing spaces, Bash and Zsh accepted the public DMG and rejected a modified copy and a missing file. The Finder layout, Applications link and installer artwork verified after mounting read-only. The release evidence is in docs/VALIDATION.md.

## Final local validation

The release checkout for the site passed lint, all 731 Mac and distribution checks, image checksums for preview and stable and all 20 website tests. Both native menus passed with the actual public app settings. An unsigned-in request returned the corresponding GitHub release notes. WebKit passed all 24 layout checks with the final version and checksum. The Chrome and Brave sweeps and seven touch layouts also passed.

## Summary of Changes

Published Talk Dirty to Me 0.5.0 (107) on GitHub, Sparkle and Homebrew. Updated the product page, README and release validation guide to match the public files. Added the Ukrainian practice sentence, keyboard and touch replay, version checks and guidance on language selection, per-app profiles, delivery diagnostics and returning to 0.4.1. Recorded website compatibility in ADR 0085.
