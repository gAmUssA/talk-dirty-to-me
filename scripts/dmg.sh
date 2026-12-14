#!/bin/bash
# preview APP DIR builds a local image. verify DMG VERSION BUILD TEAM checks a public one.
# Print JSON on success. Errors go to stderr and exit nonzero. Mounts are temporary and read-only.
set -euo pipefail
source scripts/release-lib.sh

app_name='Talk Dirty to Me'
app_bundle="$app_name.app"
bundle_id='com.gamov.TalkDirtyToMe'

verify_development() {
    local app=$1 team=$2 item
    require_team "$team"
    for item in "$app" "$app/Contents/Frameworks/libswiftCompatibilitySpan.dylib"; do
        codesign --verify --strict \
            -R="anchor apple generic and certificate leaf[subject.CN] = \"Apple Development:\"* and certificate leaf[subject.OU] = \"$team\"" "$item" || fail 'Expected Apple Development signing for this team.'
    done
}

verify_identity() {
    local target=$1 team=$2 details
    require_team "$team"
    codesign --verify --strict \
        -R="anchor apple generic and certificate 1[field.1.2.840.113635.100.6.2.6] exists and certificate leaf[field.1.2.840.113635.100.6.1.13] exists and certificate leaf[subject.OU] = \"$team\"" "$target"
    details=$(codesign --display --verbose=4 "$target" 2>&1)
    [[ $details == *'Timestamp='* ]] || fail "No secure timestamp on $target."
}

check_app() {
    local app=$1 version=$2 build=$3 team=$4 info actual details
    info="$app/Contents/Info.plist"
    require_version "$version"
    require_build "$build"
    make --no-print-directory check-package APP="$app" >&2
    actual=$(plutil -extract CFBundleIdentifier raw "$info")
    [[ $actual == "$bundle_id" ]] || fail 'Unexpected app identity.'
    actual=$(plutil -extract CFBundleShortVersionString raw "$info")
    [[ $actual == "$version" ]] || fail 'App version differs from the release version.'
    actual=$(plutil -extract CFBundleVersion raw "$info")
    [[ $actual == "$build" ]] || fail 'Unexpected app build number.'
    actual=$(plutil -extract LSMinimumSystemVersion raw "$info")
    [[ $actual == 15.0 ]] || fail 'The cask requires macOS 15.0. Check the deployment target.'
    details=$(codesign --display --verbose=4 "$app" 2>&1)
    [[ $details == *'(runtime)'* || $details == *',runtime)'* ]] || fail 'The app requires the hardened runtime.'
    if [[ -n $team ]]; then
        verify_identity "$app" "$team"
        verify_identity "$app/Contents/Frameworks/libswiftCompatibilitySpan.dylib" "$team"
        xcrun stapler validate "$app" >&2
        syspolicy_check distribution "$app" >&2
    fi
}

verify_image() (
    local image=$1 version=$2 build=$3 team=$4 mount_root mount_dir linked
    hdiutil verify -quiet "$image"
    if [[ -n $team ]]; then
        verify_identity "$image" "$team"
        xcrun stapler validate "$image" >&2
        spctl --assess --type open --context context:primary-signature --verbose=2 "$image" >&2
    fi
    mount_root=$(mktemp -d "${TMPDIR:-/tmp}/dictation-mount.XXXXXXXX")
    mount_dir="$mount_root/volume"
    trap 'rmdir "$mount_root"' EXIT
    hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount_dir" "$image"
    trap 'hdiutil detach -quiet "$mount_dir"; rmdir "$mount_root"' EXIT
    [[ -d "$mount_dir/$app_bundle" && ! -L "$mount_dir/$app_bundle" ]] || fail 'Missing app in disk image.'
    linked=$(readlink "$mount_dir/Applications")
    [[ $linked == /Applications ]] || fail 'Invalid Applications shortcut.'
    check_app "$mount_dir/$app_bundle" "$version" "$build" "$team"
)

create_image() {
    local app=$1 image=$2 folder=$3
    mkdir "$folder"
    ditto "$app" "$folder/$app_bundle"
    ln -s /Applications "$folder/Applications"
    hdiutil create -quiet -volname "$app_name" -fs HFS+ -format UDZO -srcfolder "$folder" "$image"
}

save_image() {
    local image=$1 dest=$2 name digest
    name=${image##*/}
    digest=$(file_digest "$image")
    mkdir -p "$dest"
    printf '%s  %s\n' "$digest" "$name" >"$image.sha256"
    mv -f "$image" "$image.sha256" "$dest/"
    verify_download "$dest" "$name"
    jq -n --arg file "$dest/$name" --arg sha "$digest" '{image:$file,sha256:$sha}'
}

preview_image() (
    local app=$1 dest=$2 stage version build image
    version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
    build=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
    check_app "$app" "$version" "$build" ''
    stage=$(mktemp -d "${TMPDIR:-/tmp}/dictation-preview.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    image="$stage/TalkDirtyToMe-local-arm64.dmg"
    create_image "$app" "$image" "$stage/contents"
    verify_image "$image" "$version" "$build" ''
    save_image "$image" "$dest"
)

main() {
    case "${1-}:$#" in
        preview:3) preview_image "$2" "$3" ;;
        verify:5)
            require_team "$5"
            verify_image "$2" "$3" "$4" "$5"
            jq -n --arg image "$2" '{verified:$image}'
            ;;
        *) fail 'Expected preview APP DIR or verify DMG VERSION BUILD TEAM.' ;;
    esac
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
