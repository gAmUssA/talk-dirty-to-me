# Release Talk Dirty to Me

The [Mac app workflow](https://github.com/gAmUssA/talk-dirty-to-me/actions/workflows/ci.yml) tests pull requests and pushes to main. A maintainer starts a stable release with **Run workflow** on **main**. Signing requires a separate environment approval. Local builds and pull requests need no Apple account or tap token.

## Rehearse locally

Use the [source prerequisites](../README.md#build-from-source) on an Apple silicon Mac. The release checks also use [Homebrew 7](https://brew.sh), [jq 1.8](https://jqlang.org/download/), Git and the macOS command line tools. Start at the project root.

```sh
tools=$(scripts/ci-tools.sh | jq -er .bin)
PATH="$tools:$PATH" make verify check-package check-release
```

The first command unpacks the same checksum-pinned tools as CI into a new temporary directory. It leaves system tools unchanged. The second runs the Swift tests, builds the benchmark and app, verifies the ZIP, creates `dist/TalkDirtyToMe-local-arm64.dmg` and its checksum, verifies the mounted app and checks the release scripts. `make dmg` repeats packaging alone. The local image uses ad hoc signing. Use `make stop` to quit a local build and `make reset` to clean Xcode products without touching the model directory.

The tests use isolated Git repositories, the installed Homebrew parser, a real read-only disk image and recorded GitHub response shapes. A simulated accepted submission exercises parsing only. Only the protected workflow can prove Apple's acceptance and the stable cask installation.

## Keep a stable identity for local tests

With an Apple Development certificate and its private key in your login keychain, use the same signing team each time. Save pending text with **Copy**, quit the old copy and replace the example value with the ten-character team ID from your [Apple Developer membership](https://developer.apple.com/account/).

```sh
make development APPLE_TEAM_ID=A1B2C3D4E5
open "dist/Talk Dirty to Me.app"
```

The target checks the development signature and team on the app and its embedded library before packaging. It writes the app and ZIP to `dist/`. It neither notarizes nor publishes them. Quit with **Command-Q** or `make stop`. Rebuild with the same command after code changes.

`make run` opens the ad hoc build in Xcode’s products directory. `make package`, `make verify` and `make dmg` write ad hoc builds to `dist/`. After using those commands, run `make development` with your team ID again before reopening the test copy. See the [permission checks](VALIDATION.md#field-and-clipboard-checks) if the switch is on and the running app still lacks access.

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
2. Choose a higher stable numeric version such as `0.1.0`. Run the workflow on main. The version becomes the marketing version. The GitHub run number becomes the build number. No advance tag is necessary.
3. Confirm tests, archive SHA-256 and the target commit before approving signing. The job signs nested code first, submits the zipped app to Apple and staples the app. It then signs, submits and staples the DMG. Both Apple submissions must return `Accepted`. The signing job deletes its temporary keychain and key files on exit.
4. The publisher compares both uploaded draft assets with the signed files before publishing. It checks the tag and downloads both files anonymously. The cask pull request only updates `Casks/talk-dirty-to-me.rb`. A separate runner installs the public cask into a temporary Applications folder and checks the bundle, entitlements, team and notarization ticket.
5. Confirm the release and install job on that run. For a hands-on test, use a clean Mac, download both files in [Releases](https://github.com/gAmUssA/talk-dirty-to-me/releases), run `shasum -a 256 -c TalkDirtyToMe-0.1.0-arm64.dmg.sha256` with the actual version, install and open the app, and follow the [live checks](VALIDATION.md). Test Homebrew separately.

## Recovery

- No identity, permission or key. Correct the matching environment. The local build cannot be promoted to stable.
- Apple rejected a submission or the wait timed out. Check `xcrun notarytool history` and `xcrun notarytool log` with a local credential profile. [Apple's troubleshooting guide](https://developer.apple.com/documentation/security/resolving-common-notarization-issues) explains signing and ticket checks.
- The branch advanced during review. Run from the new main commit. The old job stops before publication.
- A verified upload stalled. **Re-run failed jobs** on the same run to reuse the signed image for up to seven days. A complete matching draft can resume. Inspect incomplete drafts before removing one. A conflicting published asset requires a new version.
- A tap review, check or token blocked the cask. Resolve it on the existing pull request, then rerun failed jobs. The updater checks the newest GitHub release, the candidate file, changed paths and merge SHA. It leaves newer versions alone.
- An installed app fails acceptance. Stop distribution of that version, investigate the failing artifact and publish a corrected higher version. Keep the original hash as evidence. Do not disable Gatekeeper or remove quarantine attributes.

## Test builds

A preview with a suffix such as `-preview.1` is a separate GitHub prerelease. Its Apple Development signature verifies the test artifact's origin. It has no Apple notarization ticket. Gatekeeper can block launch even after Homebrew copies it. Test only on a development Mac. The preview and stable casks both target `Talk Dirty to Me.app`. Remove the preview before installing stable.

The stable pipeline ignores prerelease tags and checks the Apple Developer ID certificate chain. It never promotes a preview. See [ADR 0041](adr/0041-macos-distribution.md) and [ADR 0042](adr/0042-release-and-cask.md).

For the [local preview instructions](../README.md#install-the-preview), keep the disk image name and SHA-256 in the release notes, product page and README identical. Check both against the published preview and the separate Homebrew cask. [ADR 0048](adr/0048-preview-quarantine.md) limits the optional quarantine command to that one disk image. Never apply it during acceptance testing. Remove the command when switching to a stable download.

Run the [browser tests](../README.md#development) from `Tests/Site` before release. After deployment, `SITE_URL=https://gamov.io/talk-dirty-to-me/ npm test` also downloads the public DMG and checksum, verifies the advertised digest and checks that the image for shared links decodes at the dimensions in the page metadata. The tests never execute commands from the page.
