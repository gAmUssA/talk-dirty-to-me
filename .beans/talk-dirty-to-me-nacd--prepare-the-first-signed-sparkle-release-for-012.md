---
# talk-dirty-to-me-nacd
title: Prepare the first signed Sparkle release for 0.1.2
status: completed
type: task
priority: normal
created_at: 2026-12-17T04:02:18Z
updated_at: 2026-12-17T17:15:57Z
---

Enable updates using the stable signing path from ADR 0060. The owner configured a dedicated key pair through the approved GitHub settings. Record public evidence only.

- [x] Verify GitHub configuration and the public key without accessing the private key.
- [x] Check user-facing release notes and the one-time manual upgrade from 0.1.1.
- [x] Exercise app, release and browser checks for the first Sparkle-enabled version.
- [x] Verify the tested release archive before requesting approval for this run.
- [x] Verify hosted signing, both Apple tickets and the signed feed against the pinned key.
- [x] Verify public release assets, a clean Homebrew install and live update discovery.
- [x] Align website and README downloads with the verified release.

The repository public key and protected signing secret were configured on 2026-12-17 at 04:01 UTC. Neither signing nor homebrew overrides the public key. The public key decoded to 32 bytes. The release tool accepted it and verified a disposable stable plist with the expected bundle ID, signed feed, manual installs and opt-in checks. At that point the latest public release was 0.1.1 (49) with no feed.

The notes explain the first manual upgrade, opt-in checks and manual installation. The website and README name the single cask in the Homebrew upgrade command and add --greedy for the auto_updates flag. Both targeted tests failed on the previous guidance. All 13 browser tests passed after the correction.

The first-feed rehearsal passed with a disposable test key and a previous stable release containing only a DMG. The wrong public key was rejected. Each assertion about previous releases now contributes to the test count. The focused suite passed 46 checks. No signing permissions or workflows changed.

[PR 25](https://github.com/gAmUssA/talk-dirty-to-me/pull/25) passed on 1ab3639 and merged at 18bc313. [Mac CI](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977889622) passed 147 core, 79 preview and 81 stable tests plus 187 distribution checks, including 46 for updates. The [site deployment](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977889629) matched the prepared files and passed all 13 tests against gamov.io. The upgrade section matched local screenshots at five widths.

[Build 54](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858/job/154051825787) passed the same 494 checks on 18bc313. The GitHub artifact matched its SHA-256 digest. The tested ZIP (SHA-256 `b15eddc3b4d538c0ec79fdb16daf65acffd96211dda21914bfca765852db4682`) passed the stable bundle ID, version 0.1.2 (54), arm64, macOS 15, resource and signing checks. I verified the planned signed feed configuration against a copy of its plist before requesting approval for the protected signing job.

The Sparkle 2.11.0 framework extracted from the tested archive loaded a signed loopback feed in a temporary app. With a disposable key and isolated preferences, checkForUpdateInformation found an update for a simulated older build, reported the matching build as up to date and rejected a mismatched public key. No app was installed. This rehearsal preceded approval and the live checks below.

[Signing job 154064238041](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858/job/154064238041) passed after approval. Apple accepted the app and image separately. The downloaded artifact matched GitHub's SHA-256. Both stapled tickets, Gatekeeper, syspolicy_check and the mounted bundle checks passed. CryptoKit verified the appcast and the DMG under the pinned public key. The version guard accepted a future build and rejected reuse of 54.

The [0.1.2 release](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.2) points to 18bc313. The public DMG, checksum and signed appcast matched the hosted artifact, including the latest feed URL. The app and framework UUIDs match the tested ZIP. The [Homebrew cask](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/pull/13) matched and the [clean install](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49977935858/job/154507251275) passed. In an isolated app, the shipped Sparkle framework and production settings verified the live feed, found 54 from an older fixture, reported 54 as current and rejected a different public key.

The website and README point to the public 26,548,714-byte disk image and its SHA-256. A new browser assertion failed before both guides described update controls. All 13 tests passed with the revised guides. The copy button and command stayed separate at five widths. The published checksum command accepted the downloaded DMG and rejected a deliberately modified copy.

## Summary of Changes

Shipped 0.1.2 (54) through the protected workflow with the first signed Sparkle feed and a matching Homebrew cask. Linked the verified download and checksum from both installation guides. Recorded the public verification results in [VALIDATION.md](../docs/VALIDATION.md#stable-012). Upgrading from 0.1.1 takes one manual install. Testing an actual in-place Sparkle upgrade from 0.1.2 requires a later signed version.
