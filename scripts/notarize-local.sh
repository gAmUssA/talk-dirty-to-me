#!/bin/bash
# Check a local Developer ID and Keychain profile, or sign a tested ZIP into a new local DMG.
# Uses APPLE_TEAM_ID, NOTARY_PROFILE, RELEASE_VERSION and RELEASE_BUILD. Never publishes.
set -euo pipefail
set +x
source scripts/sign.sh

validate_local_request() {
    [[ -z ${CI-} && -z ${GITHUB_ACTIONS-} ]] || fail 'Use a local Mac or the protected signing job.'
    check_update_keys local
    require_team "${APPLE_TEAM_ID-}"
    require_version "${RELEASE_VERSION-}"
    require_build "${RELEASE_BUILD-}"
    [[ -n ${NOTARY_PROFILE-} && $NOTARY_PROFILE != -* && $NOTARY_PROFILE != *[[:cntrl:]]* ]] \
        || fail 'Set NOTARY_PROFILE to a notarytool Keychain profile name.'
}

local_identity() {
    local identity
    identity=$(security find-identity -v -p codesigning | find_identity "$APPLE_TEAM_ID")
    xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" --output-format json >/dev/null \
        || fail 'Verify the notarytool Keychain profile and Apple team before submitting.'
    printf '%s\n' "$identity"
}

local_distribution() (
    local archive=$1 out=$2 name work identity
    validate_local_request
    name=$(asset_name "$RELEASE_VERSION")
    [[ ! -e $out/$name && ! -e $out/$name.sha256 && ! -e $out/appcast.xml ]] \
        || fail 'A signed image already exists. Use a new build number.'
    [[ -f $archive ]] || fail 'Build the tested archive with make notarize.'
    identity=$(local_identity)
    umask 077
    work=$(mktemp -d "${TMPDIR:-/tmp}/dictation-local.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    ditto -x -k "$archive" "$work"
    DISTRIBUTION=stable check_app "$work/$app_bundle" "$RELEASE_VERSION" "$RELEASE_BUILD" ''
    notarize_distribution "$work" "$RELEASE_VERSION" "$RELEASE_BUILD" "$out" "$NOTARY_PROFILE" \
        --force --timestamp --sign "$identity"
)

local_main() {
    case "${1-}:$#" in
        check:1)
            validate_local_request
            local_identity >/dev/null
            jq -n '{ready:true}'
            ;;
        sign:3) local_distribution "$2" "$3" ;;
        *) fail 'Expected check or sign ZIP OUTPUT.' ;;
    esac
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then local_main "$@"; fi
