# 0042. Tie GitHub Releases and Homebrew to the same bytes

## Status

accepted

## Date

2026-12-14

## Context

Rebuilding in separate distribution jobs could produce different executables. Pull requests need full test coverage without signing or publication credentials. A test download must never become a stable install by accident.

## Decision

Run CI on pull requests, main and manual release requests. A stable release requires a manual version on the current main commit. Use that version in Xcode, the tag, the disk image and the cask. Use the run number as the build number. Collect changed fragments since the previous stable tag. Keep fragments in Git.

Separate build, approved signing, publishing and installation jobs. Restrict the signing and tap environments to main. Keep the Apple secrets in signing. Give the publisher repository contents write and give only the tap steps a token restricted to the companion repository.

Compare draft assets byte for byte before publication. Check the public download and tag before merging a single-file cask pull request. Install the fully qualified cask on a fresh Mac and verify its metadata and app. A test version uses a distinct prerelease tag and cask name.

## Consequences

A failed upload cannot replace an existing asset. A failed tap update leaves an independently verifiable release available. The workflow can resume with unchanged assets. An operator maintains the protected environments and the separate tap token. See [Releasing](../RELEASING.md).
