#!/bin/bash
# Use a deterministic, disposable test key and Sparkle's pinned signer. No Keychain or network.
set -euo pipefail
set +x
source scripts/tests/helpers.sh

check_release_history() {
    local image=$1 out=$2 feed=$3 alternate=$4
    local prior="$scratch/TalkDirtyToMe-0.0.9-arm64.dmg"
    local driver=(/bin/bash -c 'source scripts/publish.sh; export -n SPARKLE_PRIVATE_KEY; "$@"' test)
    local channel=(check_update_channel gAmUssA/talk-dirty-to-me 0.1.0 9 "$out" "$scratch/validation")
    mkdir "$scratch/bin" "$scratch/validation"
    cp scripts/tests/fixture-gh.sh "$scratch/bin/gh"
    local PATH="$scratch/bin:$PATH" FIXTURE_DIR=$scratch
    export PATH FIXTURE_DIR
    cp "$image" "$prior"
    cp "$image" "$out/"
    printf '%s\n' '{"tag_name":"v0.0.9","prerelease":false,"draft":false,"assets":[{"name":"TalkDirtyToMe-0.0.9-arm64.dmg","id":1}]}' >"$scratch/release.json"
    accept "${driver[@]}" "${channel[@]}"
    reject 'Invalid Sparkle signature' env SPARKLE_PUBLIC_ED_KEY="$alternate" "${driver[@]}" "${channel[@]}"
    printf '%s\n' '{"tag_name":"v0.0.9","prerelease":false,"draft":false,"assets":[{"name":"appcast.xml","id":3}]}' >"$scratch/release.json"
    accept "${driver[@]}" sign_feed "$scratch" '' "$prior" 0.0.9 8 "$scratch/old"
    cp "$scratch/old/appcast.xml" "$scratch/appcast.xml"
    accept "${driver[@]}" "${channel[@]}"
    cp "$feed" "$scratch/appcast.xml"
    reject 'newer' "${driver[@]}" "${channel[@]}"
    printf 'tampered' >"$scratch/appcast.xml"
    reject 'one signed Sparkle feed' "${driver[@]}" "${channel[@]}"
}

main() {
    begin_suite
    unset SPARKLE_PUBLIC_ED_KEY SPARKLE_PRIVATE_KEY SPARKLE_SIGN_TOOL
    local driver=(/bin/bash -c 'source scripts/updates.sh; export -n SPARKLE_PRIVATE_KEY; "$@"' test)
    local image="$scratch/TalkDirtyToMe-0.1.0-arm64.dmg" plist="$scratch/Info.plist"
    local tool="$scratch/feed" out="$scratch/outbox" alternate signature
    local feed="$out/appcast.xml" verify=("$tool" verify "$image" 0.1.0 9)
    cp dist/TalkDirtyToMe-local-arm64.dmg "$image"
    cp 'dist/Talk Dirty to Me.app/Contents/Info.plist' "$plist"
    plutil -replace CFBundleIdentifier -string io.gamov.TalkDirtyToMe "$plist"
    accept "${driver[@]}" configure_updates "$scratch" '' "$plist"
    accept "${driver[@]}" sign_feed "$scratch" '' "$image" 0.1.0 9 "$out"
    accept test ! -e "$feed"
    reject 'Expected an update command' "$tool"
    reject 'command and arguments' "$tool" invalid "$image"
    reject 'both Sparkle keys' env SPARKLE_PUBLIC_ED_KEY=fixture "${driver[@]}" check_update_keys ''
    reject 'both Sparkle keys' env SPARKLE_PRIVATE_KEY=fixture "${driver[@]}" check_update_keys ''
    reject 'only the Keychain' env SPARKLE_PRIVATE_KEY=fixture "${driver[@]}" check_update_keys local
    accept env SPARKLE_PUBLIC_ED_KEY=fixture "${driver[@]}" check_update_keys local
    reject 'Resolve the Sparkle package' env SPARKLE_SIGN_TOOL="$scratch/missing" "${driver[@]}" sparkle_sign '' -p "$image"
    reject 'Unexpected Sparkle signing tool' env SPARKLE_SIGN_TOOL=/bin/echo "${driver[@]}" sparkle_sign '' -p "$image"
    reject '32-byte' env SPARKLE_PUBLIC_ED_KEY=broken "$tool" configure "$plist"
    SPARKLE_PRIVATE_KEY=$(xcrun swift -e 'import Foundation; print(Data(0..<32).base64EncodedString())')
    SPARKLE_PUBLIC_ED_KEY=$(xcrun swift -e 'import CryptoKit; import Foundation; print(try Curve25519.Signing.PrivateKey(rawRepresentation:Data(0..<32)).publicKey.rawRepresentation.base64EncodedString())')
    alternate=$(xcrun swift -e 'import CryptoKit; import Foundation; print(try Curve25519.Signing.PrivateKey(rawRepresentation:Data(1...32)).publicKey.rawRepresentation.base64EncodedString())')
    export SPARKLE_PUBLIC_ED_KEY SPARKLE_PRIVATE_KEY
    reject 'differs from' "$tool" verify-plist "$plist"
    accept "${driver[@]}" configure_updates "$scratch" '' "$plist"
    accept "$tool" verify-plist "$plist"
    accept "$tool" configure "$plist"
    accept test "$(plutil -extract SUFeedURL raw "$plist")" = 'https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml'
    reject 'differs from' env SPARKLE_PUBLIC_ED_KEY="$alternate" "$tool" verify-plist "$plist"
    plutil -replace SURequireSignedFeed -bool NO "$plist"
    reject 'Restore the signed update settings' "$tool" verify-plist "$plist"
    plutil -replace CFBundleIdentifier -string com.gamov.TalkDirtyToMe "$plist"
    reject 'stable app Info.plist' "$tool" configure "$plist"
    accept "${driver[@]}" sign_feed "$scratch" '' "$image" 0.1.0 9 "$out"
    reject 'already contains' "${driver[@]}" sign_feed "$scratch" '' "$image" 0.1.0 9 "$out"
    accept "${verify[@]}" "$feed"
    accept "${driver[@]}" sparkle_sign '' --verify "$feed"
    signature=$(xmllint --xpath 'string(//enclosure/@*[local-name()="edSignature"])' "$feed")
    accept "${driver[@]}" sparkle_sign '' --verify "$image" "$signature"
    accept test "$(xmllint --xpath 'string(//enclosure/@url)' "$feed")" = 'https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.1.0/TalkDirtyToMe-0.1.0-arm64.dmg'
    accept "$tool" previous "$feed" 10
    check_release_history "$image" "$out" "$feed" "$alternate"
    reject 'newer' "$tool" previous "$feed" 9
    reject 'newer' "$tool" previous "$feed" 8
    reject 'Invalid Sparkle signature' env SPARKLE_PUBLIC_ED_KEY="$alternate" "${verify[@]}" "$feed"
    reject 'exact release' "$tool" verify "$image" 0.1.0 10 "$feed"
    reject 'filename' "$tool" verify "$image" 0.2.0 9 "$feed"
    reject 'filename' "$tool" verify "$image" 0.1.0 0 "$feed"
    reject 'one signed Sparkle feed' "${verify[@]}" "$plist"
    sed 's/length: [0-9]*/length: 1/' "$feed" >"$scratch/count.xml"
    reject 'signature or length' "${verify[@]}" "$scratch/count.xml"
    sed 's/gAmUssA/example/g' "$feed" >"$scratch/download.xml"
    reject 'Invalid Sparkle signature' "${verify[@]}" "$scratch/download.xml"
    sed '/<!-- sparkle-signatures:/,$d;s/io.gamov.TalkDirtyToMe/com.gamov.TalkDirtyToMe/' "$feed" >"$scratch/other.xml"
    accept "${driver[@]}" sparkle_sign '' --disable-signing-warning "$scratch/other.xml"
    reject 'different app' "${verify[@]}" "$scratch/other.xml"
    printf 'changed' >>"$image"
    reject 'Invalid Sparkle signature' "${verify[@]}" "$feed"
    : >"$image"
    reject 'empty disk image' "${verify[@]}" "$feed"
    unset SPARKLE_PRIVATE_KEY
    report
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
