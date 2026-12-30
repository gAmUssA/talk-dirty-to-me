---
# talk-dirty-to-me-4gx6
title: Show release notes for the installed Mac version and prepare 0.5.0
status: completed
type: feature
priority: normal
created_at: 2026-12-30T08:07:24Z
updated_at: 2026-12-30T08:26:31Z
---

Expose the current stable release notes on demand, with a clear first release for TinyASR, keyboard hints, profiles and the dictation report. Keep the signed update contract intact. The distribution and site update follow on a separate release bean because the public file size, checksum and URL depend on successful signing.

- [x] Map stable version metadata, menus, signed feed, GitHub notes and version checks.
- [x] Edit the pending release fragments into an actionable What's New and verify the generated notes.
- [x] Add a user-initiated version-specific link, test its destinations, availability, failure and behavior during recording. Document the decision in an ADR.
- [x] Check the preview and stable builds, release and site tests, and verify distribution settings before opening the PR.

## Release and interface map

- The workflow checks version and build via scripts/release-lib.sh. Its Makefile invocation and signing job set the stable Info.plist. Updates reads the version for both menus. An explicit click opens the corresponding HTTPS GitHub tag in the browser. No change to Sparkle, recording or saved preferences. Verify with make integration-test DISTRIBUTION=stable and package checks.
- Changelog authors write pending fragments. scripts/release-notes.sh combines changes since v0.4.1. scripts/publish.sh uses the file as the GitHub release body and publishes a separately signed feed and DMG for Sparkle, Homebrew and direct installs. Check scripts/release-notes.sh 0.5.0 with a scratch file, make check-release DISTRIBUTION=stable and compare the published body.
- README and site authors use the public DMG, checksum and tag after the clean cask install. Verify with npm test in Tests/Site locally and with the live SITE_URL. No workflow or signing changes.

## What's New

The release-notes script found exactly five pending fragments in an isolated copy of the tag history. Verified unique headings, the 39.2 MB download, language and profile commands, protected-field handling, browser help and downgrade steps. No published fragments changed.

## Mac command

[ADR 0084](../docs/adr/0084-installed-release-notes.md) records how both stable menus open the installed release. The original binary lacked this item in an isolated AppKit probe. Five focused tests passed with no skips, including a pending transcript, invalid version strings, a stale command, no visits during setup and a failed browser handoff. A sandboxed AppKit launch with the real TinyASR keyboard session state exercised preparing, recording, processing and return to idle with browser launches captured locally. No microphone or user clipboard was needed.

## Summary of Changes

Added an on-demand link for the installed stable version to the app and waveform menus. Edited only the pending fragments for 0.5.0, including how to switch languages, use profiles and troubleshoot delivery. Added ADR 0084. The updater retains its existing signing and privacy settings.

Local verification passed with make integration-test dmg DISTRIBUTION=preview and make verify check-package check-release DISTRIBUTION=stable. Passed 253 core tests, 143 preview tests, 148 stable tests and 187 release checks. Both disk images passed hdiutil verify. Strict Swift, Python and shell checks were clean. All 16 existing site tests passed with npm test. The protected distribution workflow and public site refresh are separate steps after merge.
