#!/bin/bash
# On a protected hosted runner, sign ZIP DIGEST VERSION BUILD OUT. See docs/RELEASING.md for inputs.
# Leave only the stapled image and checksum in OUT. Print JSON or exit nonzero with a diagnostic.
set -euo pipefail
set +x
source scripts/dmg.sh

check_credentials() {
    require_team "${APPLE_TEAM_ID-}"
    [[ -n ${DEVELOPER_ID_P12_BASE64-} && -n ${P12_PASSWORD-} ]] || fail 'Configure the Developer ID Application certificate and password.'
    [[ -n ${NOTARY_KEY_BASE64-} && ${NOTARY_KEY_ID-} =~ ^[A-Z0-9]{10}$ ]] || fail 'Configure the App Store Connect team key and key ID.'
    [[ ${NOTARY_ISSUER_ID-} =~ ^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$ ]] || fail 'Configure the App Store Connect issuer UUID.'
}

find_identity() {
    local team=$1 fingerprint
    require_team "$team"
    fingerprint=$(awk -v team="$team" '/"Developer ID Application: / && index($0, "(" team ")\"") {print $2}')
    [[ $fingerprint =~ ^[A-F0-9]{40}$ ]] || fail 'Expected exactly one valid Developer ID Application identity for this team.'
    printf '%s\n' "$fingerprint"
}

check_notary_result() {
    local report=$1 submission
    submission=$(jq -er '.id | strings | select(test("^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$"))' "$report") \
        || fail 'No valid submission ID from the Apple notary service.'
    jq -e '.status == "Accepted"' "$report" >/dev/null \
        || fail "Apple did not accept submission $submission. Inspect it with xcrun notarytool log."
    printf 'Apple accepted submission %s.\n' "$submission" >&2
}

notarize() {
    local upload=$1 target=$2 dir=$3
    xcrun notarytool submit "$upload" --key "$dir/notary.p8" --key-id "$NOTARY_KEY_ID" \
        --issuer "$NOTARY_ISSUER_ID" --wait --timeout 45m --output-format json >"$dir/submission.json" \
        || fail 'Notary submission failed or timed out. Inspect Apple submission history before retrying.'
    check_notary_result "$dir/submission.json"
    xcrun stapler staple "$target" >&2
    xcrun stapler validate "$target" >&2
}

sign_release() (
    [[ $# == 5 ]] || fail 'Expected ZIP SHA256 VERSION BUILD OUT.'
    local archive=$1 digest=$2 version=$3 build=$4 out=$5 actual work chain pass identity app image
    require_release_context
    require_sha256 "$digest"
    require_version "$version"
    require_build "$build"
    check_credentials
    export -n DEVELOPER_ID_P12_BASE64 P12_PASSWORD NOTARY_KEY_BASE64
    actual=$(file_digest "$archive")
    [[ $digest == "$actual" ]] || fail 'Build artifact checksum mismatch.'
    umask 077
    work=$(mktemp -d "${RUNNER_TEMP:?}/dictation-sign.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    app="$work/$app_bundle"
    image="$work/$(asset_name "$version")"
    ditto -x -k "$archive" "$work"
    check_app "$app" "$version" "$build" ''
    chain="$work/temporary.keychain-db"
    pass=$(openssl rand -hex 32)
    security create-keychain -p "$pass" "$chain" >&2
    trap 'security delete-keychain "$chain" >&2; rm -rf "$work"' EXIT
    security set-keychain-settings -lut 7200 "$chain"
    security unlock-keychain -p "$pass" "$chain"
    printf '%s' "$DEVELOPER_ID_P12_BASE64" | /usr/bin/base64 -D >"$work/identity.p12"
    security import "$work/identity.p12" -k "$chain" -f pkcs12 -P "$P12_PASSWORD" \
        -T /usr/bin/codesign -T /usr/bin/security >&2
    rm "$work/identity.p12"
    unset DEVELOPER_ID_P12_BASE64 P12_PASSWORD
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$pass" "$chain" >/dev/null
    unset pass
    identity=$(security find-identity -v -p codesigning "$chain" | find_identity "$APPLE_TEAM_ID")
    printf '%s' "$NOTARY_KEY_BASE64" | /usr/bin/base64 -D >"$work/notary.p8"
    unset NOTARY_KEY_BASE64

    local signer=(codesign --force --timestamp --keychain "$chain" --sign "$identity")
    "${signer[@]}" --options runtime "$app/Contents/Frameworks/libswiftCompatibilitySpan.dylib"
    "${signer[@]}" --options runtime --entitlements Resources/Dictation.entitlements "$app"
    codesign --verify --deep --strict "$app"
    verify_identity "$app" "$APPLE_TEAM_ID"
    ditto -c -k --sequesterRsrc --keepParent "$app" "$work/submission.zip"
    notarize "$work/submission.zip" "$app" "$work"
    check_app "$app" "$version" "$build" "$APPLE_TEAM_ID"
    create_image "$app" "$image" "$work/contents"
    "${signer[@]}" "$image"
    notarize "$image" "$image" "$work"
    verify_image "$image" "$version" "$build" "$APPLE_TEAM_ID"
    save_image "$image" "$out"
)

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then sign_release "$@"; fi
