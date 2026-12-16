#!/bin/bash
# Test signing gates locally without an Apple account. Exercise the real image made by make dmg.
set -euo pipefail
source scripts/tests/helpers.sh

main() {
    begin_suite
    local image=dist/TalkDirtyToMe-local-arm64.dmg app='dist/Talk Dirty to Me.app' version build digest
    local uuid=01234567-89ab-cdef-0123-456789abcdef reported="$scratch/submission.json"
    local team=A1B2C3D4E5 identity=ABCDABCDABCDABCDABCDABCDABCDABCDABCDABCD
    local driver=(/bin/bash -c 'source scripts/sign.sh; "$@"' test)
    local candidate="  1) $identity \"Developer ID Application: Fixture ($team)\""
    local request=(scripts/sign.sh sample.zip ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff 0.1.0 1 "$scratch")
    version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
    build=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
    accept "${driver[@]}" verify_download dist TalkDirtyToMe-local-arm64.dmg
    accept "${driver[@]}" check_app "$app" "$version" "$build" ''
    if [[ ${DISTRIBUTION:-preview} == stable ]]; then
        reject 'Unexpected app identity' env DISTRIBUTION=preview "${driver[@]}" check_app "$app" "$version" "$build" ''
    else
        reject 'Unexpected app identity' env DISTRIBUTION=stable "${driver[@]}" check_app "$app" "$version" "$build" ''
        reject 'Unexpected app identity' "${driver[@]}" check_app "$app" "$version" "$build" "$team"
    fi
    reject 'Choose preview or stable' env DISTRIBUTION=bogus "${driver[@]}" check_app "$app" "$version" "$build" ''
    reject 'version differs' "${driver[@]}" check_app "$app" 9999.9999.9999 "$build" ''
    reject 'Unexpected app build' "${driver[@]}" check_app "$app" "$version" 99887766 ''
    reject 'positive numeric' "${driver[@]}" require_build 0
    reject 'ten-character' scripts/dmg.sh verify "$image" "$version" "$build" ''
    reject 'code failed to satisfy' "${driver[@]}" verify_identity "$app" "$team"
    accept make check-development-team APPLE_TEAM_ID="$team"
    reject 'ten-character' make development APPLE_TEAM_ID=
    reject 'ten-character' make development APPLE_TEAM_ID=invalid
    reject 'ten-character' "${driver[@]}" verify_development "$app" invalid
    reject 'Expected Apple Development' "${driver[@]}" verify_development "$app" "$team"
    ditto "$app" "$scratch/Hidden.app"
    plutil -insert LSUIElement -bool YES "$scratch/Hidden.app/Contents/Info.plist"
    codesign --force --sign - --options runtime --entitlements Resources/Dictation.entitlements "$scratch/Hidden.app" >&2
    reject 'Dock and Command-Tab' make check-package APP="$scratch/Hidden.app"
    printf '%s\n' "$candidate" >"$scratch/id"
    accept "${driver[@]}" find_identity "$team" <"$scratch/id"
    [[ $(cat "$scratch/out") == "$identity" ]]
    reject 'exactly one' "${driver[@]}" find_identity Q1B2C3D4E5 <"$scratch/id"
    reject 'exactly one' "${driver[@]}" find_identity "$team" <<<"  1) $identity \"Apple Distribution: Fixture ($team)\""
    echo "$candidate" >>"$scratch/id"
    reject 'exactly one' "${driver[@]}" find_identity "$team" <"$scratch/id"
    jq -n --arg id "$uuid" '{id:$id,status:"Accepted"}' >"$reported"
    accept "${driver[@]}" check_notary_result "$reported"
    jq -n --arg id "$uuid" '{id:$id,status:"Invalid"}' >"$reported"
    reject 'did not accept' "${driver[@]}" check_notary_result "$reported"
    printf '%s\n' '{"status":"Accepted"}' >"$reported"
    reject 'No valid submission' "${driver[@]}" check_notary_result "$reported"
    export GITHUB_ACTIONS=true RUNNER_ENVIRONMENT=github-hosted GITHUB_REF=refs/heads/main
    export GITHUB_EVENT_NAME=pull_request
    reject 'manually from main' "${request[@]}"
    export GITHUB_EVENT_NAME=workflow_dispatch GITHUB_REF=refs/heads/example
    reject 'manually from main' "${request[@]}"
    export GITHUB_REF=refs/heads/main RUNNER_ENVIRONMENT=self-hosted
    reject 'manually from main' "${request[@]}"
    export RUNNER_ENVIRONMENT=github-hosted APPLE_TEAM_ID=$team
    unset DEVELOPER_ID_P12_BASE64 P12_PASSWORD NOTARY_KEY_BASE64 NOTARY_KEY_ID NOTARY_ISSUER_ID
    reject 'certificate and password' "${request[@]}"
    export DEVELOPER_ID_P12_BASE64=fixture P12_PASSWORD=fixture
    reject 'team key' "${request[@]}"
    export NOTARY_KEY_ID=Q1B2C3D4E5 NOTARY_KEY_BASE64=fixture
    reject 'issuer UUID' "${request[@]}"
    export NOTARY_ISSUER_ID=$uuid
    accept "${driver[@]}" check_credentials
    digest=$(shasum -a 256 <"$image")
    reject 'checksum mismatch' scripts/sign.sh "$image.sha256" "${digest%% *}" "$version" "$build" "$scratch"
    if grep -F fixture "$scratch/err"; then exit 1; else [[ $? == 1 ]]; fi
    report
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
