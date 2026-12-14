#!/bin/bash
# VERSION FILE assembles release notes from fragments changed since the last stable tag.
# Requires a complete checkout. Write JSON with the version and fragment count or exit nonzero.
set -euo pipefail
source scripts/release-lib.sh

previous_version() {
    local version=$1 tags tag latest=''
    require_version "$version"
    tags=$(git tag --list 'v[0-9]*' --sort=-version:refname)
    while IFS= read -r tag; do
        if [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
            latest=${tag#v}
            break
        fi
    done <<<"$tags"
    if [[ -n $latest ]]; then
        jq -ne --arg next "$version" --arg last "$latest" \
            'def parts: split(".") | map(tonumber); ($last | parts) < ($next | parts)' >/dev/null \
            || fail "Version $version must be newer than v$latest."
        git merge-base --is-ancestor "v$latest" HEAD || fail "Release v$latest is outside the current history."
    fi
    printf '%s\n' "$latest"
}

release_notes() {
    [[ $# == 2 ]] || fail 'Expected VERSION FILE.'
    local version=$1 output=$2 previous fragment rc count=0
    previous=$(previous_version "$version")
    printf '%s\n\n' 'Download the DMG, open it and drag Talk Dirty to Me into Applications. Requires Apple silicon and macOS 15 or later.' >"$output"
    for fragment in changelog.d/*.md; do
        [[ $fragment != changelog.d/README.md ]] || continue
        [[ -f $fragment && ! -L $fragment ]] || fail 'Missing release fragments.'
        if [[ -n $previous ]]; then
            if git diff --quiet "v$previous" HEAD -- "$fragment"; then
                continue
            else
                rc=$?
                [[ $rc == 1 ]] || exit "$rc"
            fi
        fi
        awk '
          NR == 1 || NR == 3 { if ($0 != "---") exit 1; next }
          NR == 2 { if ($0 !~ /^bump: (patch|minor|major)$/) exit 1; next }
          /^### .+/ { heading=1 }
          /^- .+/ && heading { bullet=1 }
          { print }
          END { if (!bullet) exit 1 }
        ' "$fragment" >>"$output" || fail "Malformed release fragment $fragment."
        count=$((count + 1))
    done
    ((count > 0)) || fail 'Add a release fragment for this version.'
    jq -n --arg version "$version" --argjson fragments "$count" '{version:$version,fragments:$fragments}'
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then release_notes "$@"; fi
