---
# talk-dirty-to-me-nacd
title: Prepare the first signed Sparkle release for 0.1.2
status: in-progress
type: task
priority: normal
created_at: 2026-12-17T04:02:18Z
updated_at: 2026-12-17T04:05:55Z
---

Enable updates using the stable signing path from ADR 0060. The owner generated and backed up a dedicated key and uploaded the pair through the approved GitHub settings. Record public evidence only.

- [x] Verify GitHub configuration and the public key without accessing the private key.
- [x] Check user-facing release notes and the one-time manual upgrade from 0.1.1.
- [ ] Exercise app, release and browser checks for the first Sparkle-enabled version.
- [ ] Verify the tested release archive before requesting approval for this run.
- [ ] Verify hosted signing, both Apple tickets and the signed feed against the pinned key.
- [ ] Verify public release assets, a clean Homebrew install and live update discovery.
- [ ] Align website and README downloads with the verified release.

The repository public key and protected signing secret were configured on 2026-12-17 at 04:01 UTC. Neither signing nor homebrew overrides the public key. The public key decoded to 32 bytes. The release tool accepted it and verified a disposable stable plist with the expected bundle ID, signed feed, manual installs and opt-in checks. The protected job must still prove the pair. The latest public release was 0.1.1 (49) with no feed.

The notes explain the first manual upgrade, opt-in checks and manual installation. The website and README name the single cask in the Homebrew upgrade command and add --greedy for the auto_updates flag. Both targeted tests failed on the previous guidance. All 13 browser tests passed after the correction.

The first-feed rehearsal passed with a disposable test key and a previous stable release containing only a DMG. The wrong public key was rejected. Each assertion about previous releases now contributes to the test count. The focused suite passed 46 checks. No signing permissions or workflows changed.
