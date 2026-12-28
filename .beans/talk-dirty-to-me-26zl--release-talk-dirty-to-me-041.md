---
# talk-dirty-to-me-26zl
title: Release Talk Dirty to Me 0.4.1
status: completed
type: task
priority: normal
created_at: 2026-12-28T15:58:09Z
updated_at: 2026-12-28T17:05:21Z
---

Ship the web editor recovery and Brave fix on the protected stable channel.

- [x] Check the main commit, prior release, release notes and publication settings.
- [x] Start the release workflow and verify the exact commit, build, tests and signing input.
- [x] Complete protected signing review and verify both Apple submissions and stapled tickets.
- [x] Check GitHub assets, signed Sparkle update, Homebrew cask and clean install.
- [x] Update the installation guides and verify the new download in the browser tests.

## Release candidate

Both post-merge checks passed on `1ffd8c2`. The release workflow and packaging scripts match v0.4.0. The public tag is free, the two fragments assemble for 0.4.1, the configured Sparkle public key decodes to 32 bytes and both protected environments target main. All 16 local site tests and the repository secret scan passed. [Run 94](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627) started on that exact commit.

The release workflow produces the app, DMG, checksum and signed appcast. Its tap job updates the cask. README and the product site publish the version, URLs, digest and size. Verify each against the exact GitHub release and public DMG, then run the site suite locally and on the live deployment. ADRs 0076 and 0077 cover the changes. The distribution contract is unchanged.

## Upgrade baseline and guide checks

The 0.4.0 DMG, checksum and appcast matched GitHub's asset digests. Gatekeeper, both tickets, the signed feed and the generated cask all passed. With isolated preferences, Sparkle builds 54 through 82 found 89. Build 89 reported itself current and rejected a different key. The previous installation guide passed all 16 live site tests.

The build job writes the tested ZIP. The signing job consumes that exact SHA-256, signs it and submits the app and DMG. The publish job writes the GitHub files and updates the cask after verifying both downloads. Sparkle clients consume appcast.xml. Verify with scripts/dmg.sh verify, the feed tool, scripts/cask.sh and the clean install job. The README and site must agree on the release tag, URLs, checksum, recording cue and Brave paste setting. Run npm test in Tests/Site against the local files and again with SITE_URL=https://gamov.io/talk-dirty-to-me/ after deployment.

## Tested signing input

[Build job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627/job/161851844421) passed 213 core, 112 preview, 114 stable and 187 distribution checks. The downloaded signing artifact matched the SHA-256 in the log and Actions API. Its only file was the tested ZIP with digest `584de0fb1cfb2ac935897ecfde0a0f23b1a8093394906f451365cdb0627fd322`. The app passed check-package and the stable identity and version checks. The projected Sparkle settings matched build 89. The arm64 executable UUID was `11B388F0-FA4D-3B36-8652-3DF0AECE2F87`.

## Independent package rehearsal

The hosted ZIP produced a local, ad hoc DMG in a clean source archive. The first local run of `scripts/run-tests.sh` exited 1 with “Resolve the Sparkle package or prepare the signing tools.” The exported tree lacked Xcode's package cache. After verifying the pinned sign_update checksum and linking that tool into the disposable tree, all 187 distribution checks passed. The existing local app, ZIP, image and checksum stayed byte-identical.

The draft guide passed all 16 browser checks. Isolated regressions removed the Brave instruction, recording cue, tab change advice and shortcut keycaps one at a time. The relevant tests rejected all four. The remaining release metadata depends on the signed download.

## Protected signing

The signing review covered only run 94 and the verified commit. [The signing job](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627/job/161874267807) downloaded the same artifact digest and recorded two distinct Apple acceptances. The DMG artifact matched GitHub's logged SHA-256. Local verification of the image and mounted app passed both stapled tickets, Developer ID and Gatekeeper checks, the Finder layout, `syspolicy_check distribution` and the pinned Sparkle signatures. The signed app retained the tested arm64 UUID, and its Info.plist matched the projected settings.

## Distribution

[Run 94](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627) completed on the first attempt. [Version 0.4.1](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.4.1) resolves to `1ffd8c2`. The public DMG (26,840,157 bytes, SHA-256 `6b56eb034b048990abd5469d3d8d7b4186a99d0a021fab6ccbdfd9ed5877a1e2`), checksum and feed matched the signed artifact. The release notes matched the two assembled fragments. The public image passed the same ticket, Finder, identity and executable checks.

Sparkle with isolated preferences discovered build 94 from 54, 59, 64, 69, 77, 82 and 89. Build 94 reported itself current. A different public key and non-increasing build numbers were rejected. [Tap PR #20](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/20) changed only the cask. Its contents matched the generated file and parsed in Homebrew. The [clean Mac install](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/52331590627/job/161891113280) verified the installed app, hash, entitlements, Sparkle settings and ticket. No changes to the installed app on the development Mac.

## Summary of Changes

Released Talk Dirty to Me 0.4.1 (94) on GitHub, Sparkle and Homebrew. The recording shortcut can recover a late web editor and Brave web forms can use temporary paste. Updated both download guides with the signed image and checksum. Documented the recording cue, Copy after a tab change and temporary paste in Brave. Recorded release evidence in [Validation](../docs/VALIDATION.md#stable-041).

All 16 local browser tests passed for the revised guide, including the shortcut layout from 320 to 1280 pixels. The guide's checksum command accepted the independently downloaded public DMG and rejected altered and missing files. The tests covered update discovery, a clean Homebrew installation and the public download. They did not replace the user's installed app or record live microphone input.
