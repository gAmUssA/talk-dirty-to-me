#!/bin/bash
# Check a real mounted installer and corrupt a disposable shadow. Exit nonzero on any mismatch.
set -euo pipefail
source scripts/tests/helpers.sh

main() {
    begin_suite
    local image=dist/TalkDirtyToMe-local-arm64.dmg volume="$scratch/Talk Dirty to Me"
    local driver=(/bin/bash -c 'source scripts/dmg.sh; "$@"' test)
    local layout=("${driver[@]}" finder_layout)
    local artwork=("${driver[@]}" installer_artwork)
    local background="$volume/.background/Install.tiff"
    hdiutil attach -quiet -nobrowse -noautoopen -shadow "$scratch/mutations" -mountpoint "$volume" "$image"
    trap 'hdiutil detach -quiet "$volume" && rm -rf "$scratch"' EXIT
    accept test -f "$background"
    accept cmp "$volume/.VolumeIcon.icns" "$volume/Talk Dirty to Me.app/Contents/Resources/AppIcon.icns"
    accept grep -F C <<<"$(GetFileInfo -a "$volume")"
    accept "${artwork[@]}" verify "$background"
    accept "${layout[@]}" verify "$volume"
    reject 'Expected' "${artwork[@]}" invalid "$background"
    reject 'Expected' "${artwork[@]}" verify
    reject 'invalid choice' "${layout[@]}" invalid "$volume"
    reject 'mounted disk image' "${layout[@]}" write "$scratch"
    reject 'resolution' "${artwork[@]}" verify Resources/Installer/Wave.png
    accept "${driver[@]}" finder_python -c '
from ds_store import DSStore
import sys
with DSStore.open(sys.argv[1], "r+") as store:
    view = store["."]["icvp"]
    assert view["iconSize"] == 112 and view["backgroundType"] == 2
    assert all(view["backgroundColor" + c] == 1.0 for c in ("Red", "Green", "Blue"))
    assert store["."]["bwsp"]["WindowBounds"] == "{{160, 130}, {768, 544}}"
    assert store["Talk Dirty to Me.app"]["Iloc"] == (214, 245)
    assert store["Applications"]["Iloc"] == (554, 245)
    del view["backgroundColorRed"]
    store["."]["icvp"] = view
' "$volume/.DS_Store"
    reject 'icon options' "${layout[@]}" verify "$volume"
    accept "${layout[@]}" write "$volume"
    accept "${driver[@]}" finder_python -c '
from ds_store import DSStore
import sys
with DSStore.open(sys.argv[1], "r+") as store:
    store["Applications"]["Iloc"] = (0, 0)
' "$volume/.DS_Store"
    reject 'Applications' "${layout[@]}" verify "$volume"
    accept "${layout[@]}" write "$volume"
    accept "${layout[@]}" verify "$volume"
    SetFile -a c "$volume"
    reject 'volume icon' "${driver[@]}" verify_installer "$volume"
    SetFile -a C "$volume"
    mv "$background" "$scratch/old.tiff"
    cp "$scratch/old.tiff" "$background"
    reject 'alias' "${layout[@]}" verify "$volume"
    rm "$background"
    reject 'Install.tiff' "${layout[@]}" verify "$volume"
    hdiutil detach -quiet "$volume"
    trap 'rm -rf "$scratch"' EXIT
    report
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
