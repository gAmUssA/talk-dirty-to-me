---
# talk-dirty-to-me-76mv
title: Publish a product README and a gamov.io landing page with a Hex comparison
status: completed
type: feature
priority: normal
created_at: 2026-12-14T15:48:41Z
updated_at: 2026-12-14T17:28:59Z
---

Provide quick installation instructions, a concrete dictation example and an accurate comparison with Hex.

- [x] Identify domain routing, source and deployment permissions
- [x] Check current Hex behavior and release availability
- [x] Design and implement the product page and README
- [x] Test content, navigation, keyboard, mobile and desktop layouts
- [x] Deploy and verify the public site

The existing user Pages site serves gamov.io over HTTPS. A project Pages deployment can publish under /talk-dirty-to-me/ without replacing the root. Compare the Hex project documentation for platforms, model selection, custom vocabulary and shortcuts. No speed or accuracy comparison between the complete apps. The static source owns the product explanation. GitHub Releases and the cask own install availability. Verify with a browser at mobile and desktop widths and an HTTPS check of the deployed site.

The page uses prepared examples and a copy-only-on-click Homebrew command. Chrome passed four browser tests at ten widths. WebKit also fit all controls at 320, 390, 768, 1024 and 1440 pixels. [ADR 0043](../docs/adr/0043-product-site.md) defines the Pages deployment.

## Summary of Changes

Deployed the README and interactive product page at https://gamov.io/talk-dirty-to-me/. All five live assets matched the source. Four browser tests at ten widths passed, nine distinct public URLs returned HTTP 200 and the DMG digest matched. Both main runs 49344852114 and 49344852078 passed.
