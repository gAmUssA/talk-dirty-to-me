---
# talk-dirty-to-me-ty26
title: Promote the verified stable Mac download on gamov.io and GitHub
status: completed
type: task
priority: high
created_at: 2026-12-16T06:35:41Z
updated_at: 2026-12-16T13:29:01Z
---

Switch the product site, README and installation checks together after the first hosted release. Follow ADRs 0043, 0048 and 0059. Leave Preview 8 available until the hosted DMG and tap are verified.

- [x] Cover the stable links, verified DMG checksum, Homebrew install and upgrade, and removal of the preview-only workaround.
- [x] Explain switching from the preview and reauthorizing access.
- [x] Match the published DMG, byte count, checksum, tag and cask.
- [x] Check small and large windows, keyboard, clipboard fallback and the rendered site.

Before editing the site the new test caught the preview cask. A second check found almost no gap between Install and the brand at 320 pixels. With both addressed, 13 local browser tests passed. The draft uses the local release candidate only for layout and isolated command checks. Replace its digest and size with the public download before committing the promotion.

The site and README separate the preview migration from the stable commands. The tap also needs its preview-only guidance replaced once the stable cask exists. Bash and zsh verified the checksum command with a matching, damaged and missing local DMG under a path with spaces. No quarantine command runs.

Updated the preview switch steps to refresh an existing tap before uninstalling the preview. Confirmed the shared model directory and History archive against ADR 0059 and the data stores. All 13 Chrome tests passed. Inspected the expanded migration and verification steps at 320 and 1280 pixels. Across 62 layout checks with two font settings, the smallest header gap measured 17.7 pixels. Every non-release destination responded and in-page links reached their sections. Recheck both public downloads and the live page on deployment.

The Mac WebKit engine also passed expanded controls, all three manual copy paths, spelling and writing styles at 15 window widths between 320 and 1920. The 320px header gap was 17.75 px. Build 40 was canceled before signing to include the Secure Input fix in the first public DMG.

Added Safari paste and protected-field guidance to the install section and README. A no-script test caught the missing guidance before the edit. All 13 site tests, 62 browser layouts and 15 WebKit widths passed afterward. The 320 and 1280 pixel install sections were also inspected visually.

## Summary of Changes

Changed the product page, README, release guide and browser tests together. Both install links point to v0.1.0 at 40fdd2e. The public DMG contains 26,503,254 bytes (26.5 MB). Its SHA-256 264dc66091783ffd856ff8cf801fcecd6bc2d030293852b5d5d817bad924c238 matches the signed DMG, the published checksum and the merged stable cask. Build 44 used local signing under ADR 0064. The preview migration is separate from the stable commands. The checksum command only reads the download.

The final files passed all 13 Chrome tests, 62 layout checks and 15 WebKit widths. Both Bash and zsh accepted the release and rejected a missing and corrupted copy under a path with spaces. Verified local links, public asset metadata and the public tap. The live page check runs after deployment.
