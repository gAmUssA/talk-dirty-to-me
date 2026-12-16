#!/bin/bash
# preview APP DIR builds a local image. verify DMG VERSION BUILD TEAM checks a public one.
# Print JSON on success. Only the disposable layout mount is writable. Errors exit nonzero.
set -euo pipefail
source scripts/updates.sh

app_name='Talk Dirty to Me'
app_bundle="$app_name.app"
stable_id='io.gamov.TalkDirtyToMe'
sparkle_helpers=(XPCServices/Installer.xpc XPCServices/Downloader.xpc Updater.app Autoupdate)

check_updater_layout() {
    local app=$1 framework="$1/Contents/Frameworks/Sparkle.framework" item version id
    id=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
    if [[ $id == com.gamov.TalkDirtyToMe ]]; then
        [[ ! -e $framework && ! -L $framework ]] || fail 'Remove Sparkle from preview builds.'
        return
    fi
    [[ $id == "$stable_id" ]] || fail 'Unexpected app identity. Rebuild with the stable project.'
    [[ -d $framework && ! -L $framework && ! -L $framework/Versions && ! -L $framework/Versions/B ]] \
        || fail 'Rebuild the stable app with its embedded Sparkle framework.'
    version=$(plutil -extract CFBundleShortVersionString raw "$framework/Versions/B/Resources/Info.plist")
    [[ $version == 2.11.0 ]] || fail 'Review the Sparkle helper layout before upgrading.'
    for item in "${sparkle_helpers[@]}"; do
        [[ -e $framework/Versions/B/$item && ! -L $framework/Versions/B/$item ]] \
            || fail "Missing Sparkle helper $item. Rebuild the stable app."
    done
    cmp Resources/Sparkle-LICENSE.txt "$app/Contents/Resources/Sparkle-LICENSE.txt"
}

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

verify_signed_app() {
    local app=$1 team=$2 bundle framework="$1/Contents/Frameworks/Sparkle.framework" item
    verify_identity "$app" "$team"
    verify_identity "$app/Contents/Frameworks/libswiftCompatibilitySpan.dylib" "$team"
    verify_identity "$framework" "$team"
    for item in "${sparkle_helpers[@]}"; do
        verify_identity "$framework/Versions/B/$item" "$team"
    done
    for bundle in "$app"/Contents/Resources/*.bundle; do
        [[ -d $bundle && ! -L $bundle ]] || fail 'Check the signed resource bundles.'
        verify_identity "$bundle" "$team"
    done
}

check_app() {
    local app=$1 version=$2 build=$3 team=$4 info actual details expected
    info="$app/Contents/Info.plist"
    require_version "$version"
    require_build "$build"
    case "${DISTRIBUTION:-preview}" in
        preview) expected=com.gamov.TalkDirtyToMe ;;
        stable) expected=$stable_id ;;
        *) fail 'Choose preview or stable for DISTRIBUTION.' ;;
    esac
    if [[ -n $team ]]; then expected=$stable_id; fi
    actual=$(plutil -extract CFBundleIdentifier raw "$info")
    [[ $actual == "$expected" ]] || fail 'Unexpected app identity. Rebuild for the requested distribution.'
    make --no-print-directory check-package APP="$app" >&2
    actual=$(plutil -extract CFBundleShortVersionString raw "$info")
    [[ $actual == "$version" ]] || fail 'App version differs from the release version.'
    actual=$(plutil -extract CFBundleVersion raw "$info")
    [[ $actual == "$build" ]] || fail 'Unexpected app build number.'
    actual=$(plutil -extract LSMinimumSystemVersion raw "$info")
    [[ $actual == 15.0 ]] || fail 'The cask requires macOS 15.0. Check the deployment target.'
    details=$(codesign --display --verbose=4 "$app" 2>&1)
    [[ $details == *'(runtime)'* || $details == *',runtime)'* ]] || fail 'The app requires the hardened runtime.'
    if [[ -n $team ]]; then
        verify_signed_app "$app" "$team"
        verify_update_plist "$app"
        xcrun stapler validate "$app" >&2
        syspolicy_check distribution "$app" >&2
    fi
}

finder_python() {
    UV_CACHE_DIR="$PWD/.build/tool-cache" UV_PROJECT_ENVIRONMENT="$PWD/.build/FinderTools" \
        uv run --no-python-downloads --locked --no-dev --project scripts/finder python "$@"
}

finder_layout() {
    finder_python scripts/finder/layout.py "$@"
}

installer_artwork() {
    xcrun swift -warnings-as-errors scripts/finder/Artwork.swift "$@"
}

verify_installer() {
    local volume=$1 flags
    flags=$(GetFileInfo -a "$volume")
    [[ $flags == *C* && ! -L $volume/.VolumeIcon.icns ]] || fail 'Restore the custom installer volume icon.'
    cmp "$volume/.VolumeIcon.icns" "$volume/$app_bundle/Contents/Resources/AppIcon.icns"
    finder_layout verify "$volume" >/dev/null
    installer_artwork verify "$volume/.background/Install.tiff" >/dev/null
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
    verify_installer "$mount_dir"
    check_app "$mount_dir/$app_bundle" "$version" "$build" "$team"
)

write_layout() (
    local image=$1 root volume
    root=$(mktemp -d "${TMPDIR:-/tmp}/dictation-layout.XXXXXXXX")
    volume="$root/$app_name"
    trap 'rmdir "$root"' EXIT
    hdiutil attach -quiet -nobrowse -noautoopen -mountpoint "$volume" "$image"
    trap 'hdiutil detach -quiet "$volume" && rmdir "$root"' EXIT
    SetFile -a C "$volume"
    finder_layout write "$volume" >/dev/null
    hdiutil detach -quiet "$volume"
    trap 'rmdir "$root"' EXIT
)

create_image() {
    local app=$1 image=$2 folder=$3 writable="$3-layout.dmg"
    mkdir "$folder"
    ditto "$app" "$folder/$app_bundle"
    ln -s /Applications "$folder/Applications"
    cp "$app/Contents/Resources/AppIcon.icns" "$folder/.VolumeIcon.icns"
    mkdir "$folder/.background"
    installer_artwork render "$folder/.background/Install.tiff" >/dev/null
    hdiutil create -quiet -volname "$app_name" -fs HFS+ -format UDRW -srcfolder "$folder" "$writable"
    write_layout "$writable"
    hdiutil convert -quiet "$writable" -format UDZO -o "$image"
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
