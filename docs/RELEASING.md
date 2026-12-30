# Release Talk Dirty to Me

The [Mac app workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/workflows/ci.yml) tests pull requests and pushes to main. A maintainer starts a stable release with **Run workflow** on **main**. Signing requires a separate environment approval. Local builds and pull requests need no Apple account or tap token.

## Rehearse locally

Use the [source prerequisites](../README.md#build-from-source) on an Apple silicon Mac. The release checks also use [Homebrew 7](https://brew.sh), [jq 1.8](https://jqlang.org/download/), Git, Python 3.11 or newer, Node 22 or newer and the macOS command line tools. Start at the project root.

```sh
tools=$(scripts/ci-tools.sh | jq -er .bin)
export PATH="$tools:$PATH"
make integration-test dmg DISTRIBUTION=preview
make verify check-package check-release DISTRIBUTION=stable
```

The first command unpacks the same checksum-pinned tools as CI into a new temporary directory. The two builds share a local output path. The last one writes `dist/TalkDirtyToMe-local-arm64.dmg`, its checksum and the tested ZIP. Both use ad hoc signing. Use `make stop` to quit a local build and `make reset` to clean Xcode products without touching the model directory.

The tests use isolated Git repositories, Homebrew's parser, a real read-only image, recorded API shapes and disposable test signatures. A simulated accepted submission exercises parsing only. The local notarization target and the protected signing job can both prove Apple's acceptance. Use the protected workflow to publish stable releases and verify the public cask. [Build 44](adr/0064-local-signing-for-build-44.md) had a one-time exception.

## Check the installer in Finder

Run `make dmg && open dist/TalkDirtyToMe-local-arm64.dmg`. Expect the red app icon on the left and Applications on the right. The waveform arrow points between them. Both labels must be readable below the English and Russian instructions. Drag the app icon a short distance and press Escape before releasing to cancel. Eject the volume and reopen to confirm the layout persists.

The background comes from `Resources/Installer/Wave.png`. AppKit writes two sizes to one TIFF. The build uses `scripts/finder/uv.lock` for the Finder metadata writer. On a writable mount it assigns the volume icon, window and file positions. The verifier reopens the compressed image read-only. CI tests a disposable shadow with missing colors, a stale alias, altered icon coordinates and a missing image. A real Finder check covers rendering, which the headless runner cannot see. See [ADR 0061](adr/0061-finder-installation.md).

## Keep a stable identity for local tests

With an Apple Development certificate and its private key in your login keychain, use the same signing team each time. Save pending text with **Copy**, quit the old copy and replace the example value with the ten-character team ID from your [Apple Developer membership](https://developer.apple.com/account/).

```sh
make development APPLE_TEAM_ID=A1B2C3D4E5
open "dist/Talk Dirty to Me.app"
```

The target checks the development signature and team on the app and its embedded library before packaging. It writes the app and ZIP to `dist/`. It neither notarizes nor publishes them. Quit with **Command-Q** or `make stop`. Rebuild with the same command after code changes.

`make run` opens the ad hoc build in Xcode’s products directory. `make package`, `make verify` and `make dmg` write ad hoc builds to `dist/`. After using those commands, run `make development` with your team ID again before reopening the test copy. See the [permission checks](VALIDATION.md#field-and-clipboard-checks) if the switch is on and the running app still lacks access.

## Notarize on this Mac

Stable builds use `io.gamov.TalkDirtyToMe`. The preview keeps `com.gamov.TalkDirtyToMe`. Quit the other copy first. A fresh stable domain imports valid dictation preferences only. Recheck Microphone, Accessibility, Open at Login, the model directory and any Keychain prompt. Settings changes stay with the active channel. See [ADR 0059](adr/0059-stable-distribution.md).

1. Use **Xcode → Settings → Apple Accounts** to check the selected paid team. Run `security find-identity -v -p codesigning` in a private terminal. Look for one valid **Developer ID Application** identity for that team. An Apple Distribution or Apple Development identity serves a different purpose.
2. If Xcode requires the Account Holder, use Keychain Access to [create a certificate signing request](https://developer.apple.com/help/account/certificates/create-a-certificate-signing-request/). Keep the private key on this Mac. Give the Account Holder the `.certSigningRequest` file. They can [issue the Developer ID Application certificate](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/) for the correct team. Open the returned `.cer` on the originating Mac and verify the identity again. The app's bundle ID cannot replace a team ID.
3. Create a local profile with the command below. Supply the [app-specific password](https://support.apple.com/en-us/102654) only at the hidden prompt. An existing notarytool profile for the same team works too. Keep passwords out of shell arguments, files and logs.

```sh
export APPLE_TEAM_ID=YOUR_TEAM_ID
export NOTARY_PROFILE=TalkDirtyToMe
export RELEASE_VERSION=0.1.0 RELEASE_BUILD=9
xcrun notarytool store-credentials "$NOTARY_PROFILE" --apple-id "YOUR_APPLE_ID_EMAIL" --team-id "$APPLE_TEAM_ID"
make check-local-signing
```

`make check-local-signing` checks the identity and reads submission history without uploading anything. For a separate Organizer rehearsal, `make archive RELEASE_VERSION=0.1.0 RELEASE_BUILD=9` creates an ad hoc `dist/TalkDirtyToMe-0.1.0-9.xcarchive`. It needs no Apple credentials. A cloud signing role in Organizer does not supply a local DMG signing identity.

After the preflight passes, run `make notarize` with the same exported variables. This runs the stable tests, signs nested code and the app, submits the ZIP to Apple, staples the accepted app, creates the custom DMG, then signs, submits and staples the image. It checks Gatekeeper, both tickets and the mounted contents. The result stays under `dist/notarized/<version>-<build>/`. Use a new build number for each signed attempt. Nothing is published by this command.

## Enable signed updates

[Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0) is linked only by the stable build and its tests. Omit both keys to keep the updater inactive before the first signed feed. Once a feed has shipped, every stable release needs the matching key and a higher build number. Previews never start the updater.

1. On the key owner's Mac, build once with `make build DISTRIBUTION=stable`. Use [Sparkle's key tool](https://sparkle-project.org/documentation/) to create or reuse the dedicated account. Keep an encrypted backup of the private key under the owner's control.

```sh
bin=.build/Xcode/SourcePackages/artifacts/sparkle/Sparkle/bin
"$bin/generate_keys" --account io.gamov.TalkDirtyToMe
export SPARKLE_PUBLIC_ED_KEY=$("$bin/generate_keys" --account io.gamov.TalkDirtyToMe -p)
```

2. For local notarization, export the public key before running `make notarize`. Signing uses the matching Keychain account. Leave `SPARKLE_PRIVATE_KEY` unset on the Mac.
3. For GitHub, save the public key as the [repository variable](https://github.com/gAmUssA/talk-dirty-to-me/settings/variables/actions) `SPARKLE_PUBLIC_ED_KEY`. Store the matching private export from `generate_keys --account io.gamov.TalkDirtyToMe -x` only in the protected [signing environment](https://github.com/gAmUssA/talk-dirty-to-me/settings/environments) as `SPARKLE_PRIVATE_KEY`. Use a secure location for the export, remove temporary copies and keep the key out of the project. The runner passes the private key to `sign_update` over standard input.
4. Install the signed build in Applications. Check **Check for Updates…** in the app and waveform menus. Confirm **Automatically Check for Updates** starts off. Turn it on, reopen, then turn it off again. From the previous signed build, check for a newer version and manually accept installation. Confirm the version, settings, permissions and local history after relaunch. Pending dictation must prevent a restart. Use `brew upgrade --cask --greedy talk-dirty-to-me` to explicitly include a self-updating cask in Homebrew upgrades.

The signed feed lives at `https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml`. It points to the exact versioned, stapled DMG. A lost key requires a reviewed channel migration and a manually installed recovery release. Never replace an existing release or relax signature checks. See [ADR 0060](adr/0060-signed-updates.md) and [Sparkle's signing guidance](https://sparkle-project.org/documentation/#3-segue-for-security-concerns).

## Prepare the protected environments

1. Confirm the public [companion tap](https://github.com/gAmUssA/homebrew-talk-dirty-to-me) uses `main` and permits squash merges. Enable the app repository's GitHub Actions workflows.
2. In [Environments](https://github.com/gAmUssA/talk-dirty-to-me/settings/environments) restrict `signing` and `homebrew` to the **branch** `main`. Require a trusted reviewer for `signing`. Review the exact source, build inputs and job log before approving each release.
3. Set the [repository variable](https://github.com/gAmUssA/talk-dirty-to-me/settings/variables/actions) `APPLE_TEAM_ID` to the ten-character team ID from Apple Developer membership.
4. Follow Apple's [Developer ID certificate instructions](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/). Use a **Developer ID Application** identity with its private key. The [Mac App Store uses different signing identities](https://developer.apple.com/help/account/certificates/certificates-overview/). Xcode may also use [cloud-managed certificates](https://developer.apple.com/help/account/certificates/cloud-managed-certificates/). This workflow imports an exportable identity. In Keychain Access, export just that identity as a password-protected PKCS#12 file. Keep the original safe.
5. Create a dedicated App Store Connect **team** API key authorized for notarization in [Users and Access](https://appstoreconnect.apple.com/access/integrations/api). Secure the one-time download. Record the issuer UUID and key ID alongside it.
6. Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new) limited to `gAmUssA/homebrew-talk-dirty-to-me` with **Contents** and **Pull requests** read and write. Set an expiration and rotate it before it expires.

| Environment | Secret | Source |
| --- | --- | --- |
| `signing` | `DEVELOPER_ID_P12_BASE64` | Base64 of the encrypted Developer ID identity |
| `signing` | `P12_PASSWORD` | Export password |
| `signing` | `NOTARY_KEY_BASE64` | Base64 of the team key file |
| `signing` | `NOTARY_KEY_ID` | Key ID |
| `signing` | `NOTARY_ISSUER_ID` | Issuer UUID |
| `signing` | `SPARKLE_PRIVATE_KEY` | Optional Sparkle export paired with `SPARKLE_PUBLIC_ED_KEY` |
| `homebrew` | `HOMEBREW_TAP_TOKEN` | Token restricted to the companion tap |

Use the GitHub UI or [GitHub CLI](https://cli.github.com/). Run the commands below on the credential owner's Mac, outside shell tracing. Replace the two file paths. Pipe file contents directly and enter the other values at the hidden prompts. Never put keys, passwords, tokens, or Base64 copies in this repository or a chat.

```sh
set -euo pipefail
repo=gAmUssA/talk-dirty-to-me
base64 -i /secure/path/identity.p12 | tr -d '\n' | gh secret set DEVELOPER_ID_P12_BASE64 --env signing -R "$repo"
base64 -i /secure/path/team-key.p8 | tr -d '\n' | gh secret set NOTARY_KEY_BASE64 --env signing -R "$repo"
gh secret set P12_PASSWORD --env signing -R "$repo"
gh secret set NOTARY_KEY_ID --env signing -R "$repo"
gh secret set NOTARY_ISSUER_ID --env signing -R "$repo"
gh secret set HOMEBREW_TAP_TOKEN --env homebrew -R "$repo"
```

## Publish a stable version

1. Add a Markdown fragment in `changelog.d/` with a `bump` field and a section with bullets. Merge through a green pull request. Keep the last release's fragments in Git.
2. Choose a higher stable numeric version, for example `0.1.1` after `0.1.0`. Run the workflow on main. The version becomes the marketing version. The GitHub run number becomes the build number. No advance tag is necessary.
3. Confirm tests, archive SHA-256 and the target commit before approving signing. The job signs nested code first, submits the zipped app to Apple and staples the app. It then signs, submits and staples the DMG. Both Apple submissions must return `Accepted`. The signing job deletes its temporary keychain and key files on exit.
4. The publisher compares every uploaded draft asset with the verified files before publishing. It checks the tag and downloads the DMG, checksum and optional signed feed anonymously. It checks the latest feed against the same bytes. The cask pull request only updates `Casks/talk-dirty-to-me.rb`. A separate runner installs the public cask into a temporary Applications folder and checks the bundle, entitlements, update configuration, team and notarization ticket.
5. Confirm the release and install job on that run. For a hands-on test, use a clean Mac, download both files in [Releases](https://github.com/gAmUssA/talk-dirty-to-me/releases), run `shasum -a 256 -c TalkDirtyToMe-0.1.1-arm64.dmg.sha256` with the actual version, install and open the app, and follow the [live checks](VALIDATION.md). Test Homebrew separately.

## Recovery

- No identity, permission or key. Correct the matching environment. Keep local rehearsals separate from publication. [ADR 0064](adr/0064-local-signing-for-build-44.md) records the one-time use of the tested release archive for 0.1.0 (44). Do not rerun that failed job after publication.
- Apple rejected a submission or the wait timed out. Check `xcrun notarytool history` and `xcrun notarytool log` with a local credential profile. [Apple's troubleshooting guide](https://developer.apple.com/documentation/security/resolving-common-notarization-issues) explains signing and ticket checks.
- The branch advanced during review. Run from the new main commit. The old job stops before publication.
- A verified upload stalled. **Re-run failed jobs** on the same run to reuse the signed image for up to seven days. A complete matching draft can resume. Inspect incomplete drafts before removing one. A conflicting published asset requires a new version.
- A tap review, check or token blocked the cask. Resolve it on the existing pull request, then rerun failed jobs. The updater checks the newest GitHub release, the candidate file, changed paths and merge SHA. It leaves newer versions alone.
- An installed app fails acceptance. Stop distribution of that version, investigate the failing artifact and publish a corrected higher version. Keep the original hash as evidence. Do not disable Gatekeeper or remove quarantine attributes.

## Test builds

A preview with a suffix such as `-preview.1` is a separate GitHub prerelease. Its Apple Development signature verifies the test artifact's origin. It has no Apple notarization ticket. Gatekeeper can block launch even after Homebrew copies it. Test only on a development Mac. The preview and stable casks both target `Talk Dirty to Me.app`. Remove the preview before installing stable.

The stable pipeline ignores prerelease tags and checks the Apple Developer ID certificate chain. It never promotes a preview. See [ADR 0041](adr/0041-macos-distribution.md) and [ADR 0042](adr/0042-release-and-cask.md).

## Update the public download

After the clean cask install passes, match the version, image name and SHA-256 in the [installation guide](../README.md#install-on-your-mac) and product page to the public release. Check the size on the page against the public DMG. Verify the checksum against an independent download and the stable cask. A separate signing rehearsal produces a different signature and digest.

Compare the published notes with the fragments assembled before tagging. In the installed app, **What’s New…** opens the [tag for that version](adr/0084-installed-release-notes.md) from either menu. Update the README and the [website summary](https://gamov.io/talk-dirty-to-me/#whats-new) together. Check the [example controls](adr/0085-product-examples.md) when changing the demo.

Keep the [preview-only workaround](adr/0048-preview-quarantine.md) out of stable instructions. Verify both notarization tickets and leave Gatekeeper enabled.

Run the [browser tests](../README.md#development) from `Tests/Site` before release. After deployment, `SITE_URL=https://gamov.io/talk-dirty-to-me/ npm test` also downloads the public DMG and checksum, verifies the advertised digest and checks that the image for shared links decodes at the dimensions in the page metadata. The tests never execute commands from the page.
