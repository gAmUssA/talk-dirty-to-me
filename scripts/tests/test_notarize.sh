#!/bin/bash
# Check the local profile gate and sign a disposable app with no account or network access.
set -euo pipefail
source scripts/tests/helpers.sh

main() {
    begin_suite
    local app="$scratch/Talk Dirty to Me.app" bundle framework
    local driver=(/bin/bash -c 'source scripts/notarize-local.sh; "$@"' test)
    local settings=(env -u CI -u GITHUB_ACTIONS APPLE_TEAM_ID=A1B2C3D4E5 RELEASE_VERSION=0.1.0 RELEASE_BUILD=9)
    accept make check-archive-request RELEASE_VERSION=0.1.0 RELEASE_BUILD=9
    reject 'stable version' make archive RELEASE_VERSION=preview RELEASE_BUILD=9
    reject 'positive numeric' make archive RELEASE_VERSION=0.1.0 RELEASE_BUILD=0
    reject 'local Mac' env CI=true scripts/notarize-local.sh check
    reject 'local Mac' env GITHUB_ACTIONS=true scripts/notarize-local.sh check
    reject 'ten-character' "${settings[@]}" APPLE_TEAM_ID=bad scripts/notarize-local.sh check
    reject 'stable version' "${settings[@]}" RELEASE_VERSION=preview scripts/notarize-local.sh check
    reject 'positive numeric' "${settings[@]}" RELEASE_BUILD=00 scripts/notarize-local.sh check
    reject 'NOTARY_PROFILE' "${settings[@]}" NOTARY_PROFILE='' scripts/notarize-local.sh check
    reject 'NOTARY_PROFILE' "${settings[@]}" NOTARY_PROFILE='--invalid' scripts/notarize-local.sh check
    reject 'NOTARY_PROFILE' "${settings[@]}" NOTARY_PROFILE=$'display\nname' scripts/notarize-local.sh check
    accept "${settings[@]}" NOTARY_PROFILE='Test Profile' "${driver[@]}" validate_local_request
    reject 'Expected check' scripts/notarize-local.sh wrong
    reject 'tested archive' "${settings[@]}" NOTARY_PROFILE=Fixture scripts/notarize-local.sh sign missing.zip "$scratch/output"
    ditto 'dist/Talk Dirty to Me.app' "$app"
    framework="$app/Contents/Frameworks/Sparkle.framework"
    local plist="$app/Contents/Info.plist" original
    original=$(plutil -extract CFBundleIdentifier raw "$plist")
    plutil -replace CFBundleIdentifier -string org.example.invalid "$plist"
    reject 'Unexpected app identity' "${driver[@]}" check_updater_layout "$app"
    plutil -replace CFBundleIdentifier -string "$original" "$plist"
    if [[ ${DISTRIBUTION:-preview} == stable ]]; then
        local info="$framework/Versions/B/Resources/Info.plist"
        accept "${driver[@]}" verify_update_plist "$app"
        plutil -replace CFBundleIdentifier -string com.gamov.TalkDirtyToMe "$plist"
        reject 'Remove Sparkle' "${driver[@]}" check_updater_layout "$app"
        plutil -replace CFBundleIdentifier -string "$original" "$plist"
        mv "$framework" "$scratch/framework"
        reject 'embedded Sparkle' "${driver[@]}" check_updater_layout "$app"
        mv "$scratch/framework" "$framework"
        plutil -replace CFBundleShortVersionString -string 0.0.1 "$info"
        reject 'Review the Sparkle helper' "${driver[@]}" check_updater_layout "$app"
        plutil -replace CFBundleShortVersionString -string 2.11.0 "$info"
        mv "$framework/Versions/B/Autoupdate" "$scratch/helper"
        reject 'Missing Sparkle helper' "${driver[@]}" check_updater_layout "$app"
        ln -s "$scratch/helper" "$framework/Versions/B/Autoupdate"
        reject 'Missing Sparkle helper' "${driver[@]}" check_updater_layout "$app"
        rm "$framework/Versions/B/Autoupdate"
        mv "$scratch/helper" "$framework/Versions/B/Autoupdate"
        mv "$app/Contents/Resources/Sparkle-LICENSE.txt" "$scratch/notice"
        reject 'Sparkle-LICENSE.txt' "${driver[@]}" check_updater_layout "$app"
        mv "$scratch/notice" "$app/Contents/Resources/Sparkle-LICENSE.txt"
        plutil -insert Fixture -bool YES "$framework/Versions/B/Updater.app/Contents/Info.plist"
        reject 'invalid Info.plist' codesign --verify --strict "$framework/Versions/B/Updater.app"
    fi
    accept "${driver[@]}" sign_application "$app" --force --sign -
    accept codesign --verify --deep --strict "$app"
    if [[ ${DISTRIBUTION:-preview} == stable ]]; then
        for bundle in Autoupdate Updater.app XPCServices/{Downloader,Installer}.xpc; do
            accept codesign --verify --strict "$framework/Versions/B/$bundle"
        done
        accept codesign --verify --strict "$framework"
    else
        accept test ! -e "$framework"
    fi
    for bundle in "$app"/Contents/Resources/*.bundle; do
        accept codesign --verify --strict "$bundle"
    done
    accept codesign --verify --strict "$app/Contents/Frameworks/libswiftCompatibilitySpan.dylib"
    accept make check-package APP="$app"
    mkdir -p "$scratch/output"
    touch "$scratch/output/TalkDirtyToMe-0.1.0-arm64.dmg"
    reject 'already exists' "${settings[@]}" NOTARY_PROFILE=Fixture scripts/notarize-local.sh sign sample.zip "$scratch/output"
    report
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
