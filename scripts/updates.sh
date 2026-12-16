#!/bin/bash
# Source from release scripts. Prepare pinned Sparkle tools, configure the stable plist and sign
# or verify a feed. Private key input comes from the isolated signing job or the local Keychain.
set -euo pipefail
set +x
source scripts/release-lib.sh

check_update_keys() {
    local profile=$1
    if [[ -n $profile ]]; then
        [[ -z ${SPARKLE_PRIVATE_KEY-} ]] || fail 'Local update signing uses only the Keychain.'
    elif [[ -n ${SPARKLE_PUBLIC_ED_KEY-} || -n ${SPARKLE_PRIVATE_KEY-} ]]; then
        [[ -n ${SPARKLE_PUBLIC_ED_KEY-} && -n ${SPARKLE_PRIVATE_KEY-} ]] \
            || fail 'Configure both Sparkle keys or leave both unset.'
    fi
}

build_feed_tool() {
    xcrun swiftc -parse-as-library -D STABLE_DISTRIBUTION -swift-version 6 -warnings-as-errors \
        Sources/App/UpdateConfiguration.swift scripts/updates/ReleaseFeed.swift -o "$1"
}

sparkle_sign() {
    local profile=$1 signer checksum
    shift
    signer=${SPARKLE_SIGN_TOOL:-.build/Xcode/SourcePackages/artifacts/sparkle/Sparkle/bin/sign_update}
    [[ -x $signer ]] || fail 'Resolve the Sparkle package or prepare the signing tools.'
    checksum=$(file_digest "$signer")
    [[ $checksum == 43c249771bafc3aa581228abae00731a012d324691b8292860896635050be76b ]] \
        || fail 'Unexpected Sparkle signing tool. Check the pinned release.'
    if [[ -n $profile ]]; then
        "$signer" --account io.gamov.TalkDirtyToMe "$@"
    else
        printf '%s' "${SPARKLE_PRIVATE_KEY:?}" | "$signer" --ed-key-file - "$@"
    fi
}

configure_updates() {
    local work=$1 profile=$2 plist=$3 proof
    check_update_keys "$profile"
    build_feed_tool "$work/feed"
    "$work/feed" configure "$plist" >/dev/null
    if [[ -n ${SPARKLE_PUBLIC_ED_KEY-} ]]; then
        # Prove the key pairing before consuming either Apple submission.
        printf 'Talk Dirty to Me release key check\n' >"$work/check.txt"
        proof=$(sparkle_sign "$profile" -p "$work/check.txt")
        "$work/feed" prove "$work/check.txt" "$proof" >/dev/null
    fi
}

sign_feed() {
    local work=$1 profile=$2 image=$3 version=$4 build=$5 out=$6 signature
    [[ -n ${SPARKLE_PUBLIC_ED_KEY-} ]] || return 0
    require_version "$version"
    require_build "$build"
    [[ ! -e $out/appcast.xml ]] || fail 'The destination already contains a signed feed.'
    signature=$(sparkle_sign "$profile" -p "$image")
    "$work/feed" write "$image" "$version" "$build" "$signature" "$work/appcast.xml" >/dev/null
    sparkle_sign "$profile" --disable-signing-warning "$work/appcast.xml" >&2
    "$work/feed" verify "$image" "$version" "$build" "$work/appcast.xml" >/dev/null
    mkdir -p "$out"
    mv "$work/appcast.xml" "$out/appcast.xml"
}

verify_update_plist() (
    local app=$1 temp
    temp=$(mktemp -d "${TMPDIR:-/tmp}/dictation-plist.XXXXXXXX")
    trap 'rm -rf "$temp"' EXIT
    build_feed_tool "$temp/feed"
    "$temp/feed" verify-plist "$app/Contents/Info.plist" >/dev/null
)

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then fail 'Source this library from a release script.'; fi
