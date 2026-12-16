#!/bin/bash
# OWNER/REPO VERSION BUILD TEAM DIR DIGEST publishes the verified image at GITHUB_SHA.
# Requires GH_TOKEN with contents write. Return JSON for the public download. Never replace an asset.
set -euo pipefail
source scripts/dmg.sh

require_main() {
    local repo=$1 info remote current
    require_release_context
    require_repo "$repo"
    [[ $repo == "${GITHUB_REPOSITORY-}" ]] || fail 'Release repository differs from the workflow repository.'
    info=$(gh api "repos/$repo")
    jq -e '.visibility == "public" and .default_branch == "main" and .archived == false' <<<"$info" >/dev/null \
        || fail 'The release must have a public download destination on main.'
    current=$(git rev-parse HEAD)
    remote=$(gh api "repos/$repo/commits/main" --jq .sha)
    [[ $current == "$remote" && $current == "${GITHUB_SHA-}" ]] \
        || fail 'The default branch moved. Run a new release on the current commit.'
}

release_info() {
    gh api --paginate --slurp "repos/$1/releases?per_page=100" \
        | jq -ce --arg tag "$2" '[.[][] | select(.tag_name == $tag)] |
            if length > 1 then error("ambiguous release tag") else .[0] // {} end'
}

check_release() {
    local info=$1 commit=$2 name=$3
    jq -e --arg commit "$commit" --arg name "$name" --arg key "${SPARKLE_PUBLIC_ED_KEY-}" '
        .target_commitish == $commit and .prerelease == false and
        (.draft | type == "boolean") and
        ([.assets[].name] | sort) ==
            ([$name, ($name + ".sha256")] + (if $key == "" then [] else ["appcast.xml"] end) | sort) and
        all(.assets[]; .state == "uploaded" and .size > 0 and (.id | type == "number"))' \
        <<<"$info" >/dev/null || fail 'The release is incomplete or targets different code. Inspect the draft without overwriting existing assets.'
}

check_remote_assets() {
    local repo=$1 info=$2 dir=$3 name=$4 target=$5 asset asset_id
    local files=("$name" "$name.sha256")
    if [[ -n ${SPARKLE_PUBLIC_ED_KEY-} ]]; then files+=(appcast.xml); fi
    for asset in "${files[@]}"; do
        asset_id=$(jq -er --arg filename "$asset" '.assets[] | select(.name == $filename) | .id' <<<"$info")
        gh api -H 'Accept: application/octet-stream' "repos/$repo/releases/assets/$asset_id" >"$target/$asset"
        cmp -s "$dir/$asset" "$target/$asset" || fail "Uploaded $asset differs from the verified artifact."
    done
}

check_update_channel() {
    local repo=$1 version=$2 build=$3 dir=$4 work=$5 previous image
    previous=$(gh api --paginate --slurp "repos/$repo/releases?per_page=100" \
        | jq -er --arg tag "v$version" '
            [.[][] | select(.tag_name != $tag and .draft == false and .prerelease == false)
             | .assets[] | select(.name == "appcast.xml")] | sort_by(.created_at) | last |
             if . == null then "none" else .id | numbers end')
    if [[ -z ${SPARKLE_PUBLIC_ED_KEY-} ]]; then
        [[ $previous == none && ! -e $dir/appcast.xml ]] || fail 'Keep the signed update channel enabled.'
        return
    fi
    [[ $repo == gAmUssA/talk-dirty-to-me ]] || fail 'The update URL belongs to a different repository.'
    image=$(asset_name "$version")
    build_feed_tool "$work/feed"
    "$work/feed" verify "$dir/$image" "$version" "$build" "$dir/appcast.xml" >/dev/null
    if [[ $previous != none ]]; then
        gh api -H 'Accept: application/octet-stream' "repos/$repo/releases/assets/$previous" >"$work/previous.xml"
        "$work/feed" previous "$work/previous.xml" "$build" >/dev/null
    fi
}

public_file() {
    curl --disable --silent --show-error --fail --location --retry 5 --retry-all-errors \
        --proto '=https' --proto-redir '=https' "https://github.com/$1/releases/$2" -o "$3"
}

check_public_download() {
    local repo=$1 tag=$2 name=$3 work=$4 expected=$5 dir=$6 file actual
    for file in "$name" "$name.sha256"; do
        public_file "$repo" "download/$tag/$file" "$work/$file"
    done
    verify_download "$work" "$name"
    actual=$(file_digest "$work/$name")
    [[ $actual == "$expected" ]] || fail 'The public download differs from the signed artifact.'
    if [[ -n ${SPARKLE_PUBLIC_ED_KEY-} ]]; then
        for file in "download/$tag" latest/download; do
            public_file "$repo" "$file/appcast.xml" "$work/appcast.xml"
            cmp -s "$dir/appcast.xml" "$work/appcast.xml" || fail 'The public feed differs from the signed artifact.'
        done
    fi
}

publish() (
    [[ $# == 6 ]] || fail 'Expected OWNER/REPO VERSION BUILD TEAM DIR DIGEST.'
    local repo=$1 version=$2 build=$3 team=$4 dir=$5 digest=$6 name tag work info commit actual
    require_main "$repo"
    require_build "$build"
    require_team "$team"
    require_sha256 "$digest"
    name=$(asset_name "$version")
    tag="v$version"
    verify_download "$dir" "$name"
    actual=$(file_digest "$dir/$name")
    [[ $actual == "$digest" ]] || fail 'Release artifact changed after notarization.'
    verify_image "$dir/$name" "$version" "$build" "$team"

    work=$(mktemp -d "${RUNNER_TEMP:?}/dictation-release.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    check_update_channel "$repo" "$version" "$build" "$dir" "$work"
    info=$(release_info "$repo" "$tag")
    if [[ $info == '{}' ]]; then
        local files=("$dir/$name" "$dir/$name.sha256")
        if [[ -n ${SPARKLE_PUBLIC_ED_KEY-} ]]; then files+=("$dir/appcast.xml"); fi
        scripts/release-notes.sh "$version" "$work/notes.md" >&2
        gh release create "$tag" --repo "$repo" --draft --target "$GITHUB_SHA" \
            --title "Talk Dirty to Me $version" --notes-file "$work/notes.md" \
            "${files[@]}" >&2
        info=$(release_info "$repo" "$tag")
    fi
    check_release "$info" "$GITHUB_SHA" "$name"
    check_remote_assets "$repo" "$info" "$dir" "$name" "$work"
    if [[ $(jq -r .draft <<<"$info") == true ]]; then
        require_main "$repo"
        gh release edit "$tag" --repo "$repo" --draft=false --latest >&2
    fi
    commit=$(gh api "repos/$repo/commits/$tag" --jq .sha)
    [[ $commit == "$GITHUB_SHA" ]] || fail 'Published release tag differs from the tested commit.'
    check_public_download "$repo" "$tag" "$name" "$work" "$digest" "$dir"
    jq -n --arg url "https://github.com/$repo/releases/tag/$tag" --arg sha "$digest" '{release:$url,sha256:$sha}'
)

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then publish "$@"; fi
