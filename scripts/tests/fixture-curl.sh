#!/bin/bash
# Serve only the test release's anonymous download URLs. Reject unexpected curl arguments.
set -euo pipefail

main() {
    local base=https://github.com/Example/talk-dirty-to-me/releases dir=${FIXTURE_DIR:?}
    local file=download
    while [[ $# -gt 3 ]]; do shift; done
    [[ $# == 3 && $2 == -o ]] || exit 2
    case "$1" in
        "$base/download/v0.1.0/TalkDirtyToMe-0.1.0-arm64.dmg") file=download ;;
        "$base/download/v0.1.0/TalkDirtyToMe-0.1.0-arm64.dmg.sha256") file=download.sha256 ;;
        "$base/download/v0.1.0/appcast.xml") file=appcast.xml ;;
        "$base/latest/download/appcast.xml")
            file=appcast.xml
            if [[ ${STALE_FEED-} == true ]]; then file=download; fi
            ;;
        *)
            echo 'Unexpected URL.' >&2; exit 2
            ;;
    esac
    cp "$dir/$file" "$3"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
