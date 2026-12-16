---
# talk-dirty-to-me-1nlp
title: Distribute Preview 8 and verify the download, tap and site
status: completed
type: task
priority: normal
created_at: 2026-12-16T00:41:32Z
updated_at: 2026-12-16T01:46:09Z
---

Keep the stable release gated. Use the development preview process after gdjt and qxcj.

- [x] Verify the source pull request and the exact merge on main.
- [x] Build and check the Apple Development signed image and its public checksum.
- [x] Verify the cask installs those bytes on a clean Mac runner.
- [x] Point the README and landing page to the tested download and exercise the release instructions.

The local app build passed strict lint, 126 core tests, 73 native tests, 67 packaging checks and both builds. Eleven browser tests passed. The Apple Development requirement for build 8 matched the installed preview. A separate local probe ran the production archive and SecItem code with a temporary private Keychain. Another process reopened a bilingual phrase, found it without its accent, expired it and removed the key. The default Keychain and search list digests stayed unchanged. The probe did not access a login item or a real transcript.

A release-mode capacity probe saved 101 distinct 16 KiB UTF-8 phrases, restored the newest 100 from a 3,286,703-byte encrypted archive, matched their suffix and expired the last at the exact deadline. Twenty-seven searches with accents, emoji, Cyrillic and mixed scripts preserved the original expanded text. The Preview 7 baseline also passed 13 WebKit widths, 17 link interactions, 78 example choices and three simulated Copy actions before changing the site.

The first local disk image had correct outer signatures but lacked the separate signatures on the four resource bundles in Preview 7. The replacement signs and verifies all four before signing the app and image. All 33 mounted paths matched the prior layout. The main executable, Swift compatibility library, disk image, resource bundles, entitlements, launch mode and checksum passed their checks. Gatekeeper rejected the unnotarized app and disk image with status 3. No quarantine flags were changed.

A new no-script browser check caught the missing Check Editor guidance. Chrome and WebKit both reproduced the Spotlight shortcut wrapping at 320 px. The updated instructions and grouped shortcuts pass all 12 local Chrome tests, plus WebKit 27.2 at 13 widths, 17 link interactions, 78 language and style choices and all three isolated Copy actions. The tap passed ruby -c, a Ruby syntax tree comparison and digest validation. Local Homebrew expects a tapped cask name, so the install check belongs to the clean Mac runner.

The [Mac pull request](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49686441201) and [merged app](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49690574121) each passed 126 core, 73 native and 67 release checks. Merge d89fb7e has the same tree as the reviewed source. The [site push](https://github.com/gAmUssA/talk-dirty-to-me/actions/runs/49690574404) also passed.

The [Preview 8 prerelease](https://github.com/gAmUssA/talk-dirty-to-me/releases/tag/v0.1.0-preview.8) targets d89fb7e. Both draft and public downloads matched the local image and checksum byte for byte. The public image has SHA-256 7b5f897af252217943f42d2cc135983ef4fe9f4f62fdd4f61aec80ef5f69168c. All four resource bundles passed signature checks. The mounted app matched all 33 files.

The [Homebrew pull request](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49695183508) and [merged install](https://github.com/gAmUssA/homebrew-talk-dirty-to-me/actions/runs/49695332614) both installed the cask on clean Mac runners. The merged workflow uploaded a verified DMG and checksum. Both files matched the anonymous download byte for byte. A second read-only mount confirmed signatures, version, bundle path and all 33 app files. The public tap README and cask match merge dcefb27.

## Summary of Changes

Published the Preview 8 development DMG and checksum. Merged the preview cask after a clean install and checked the exact contents of the second install on main. Updated both download links, the checked SHA-256 and the recovery instructions. Twelve local Chrome tests, the WebKit checks and all 22 release fragments passed. A clean checkout also passed make verify check-package check-release for build 8. Live editor, microphone and login Keychain prompts remain manual checks. The stable release stays gated.
