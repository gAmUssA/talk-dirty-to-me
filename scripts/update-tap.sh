#!/bin/bash
# OWNER/REPO VERSION DIGEST updates the matching public homebrew-talk-dirty-to-me tap through a PR.
# GH_TOKEN is scoped to that tap. Return its cask name as JSON, or fail on any unverified state.
set -euo pipefail
source scripts/release-lib.sh

cask_path=Casks/talk-dirty-to-me.rb

tap_blob() {
    gh api "repos/$1/git/trees/$2?recursive=1" | jq -er --arg path "$cask_path" '
        if .truncated != false then error("incomplete tap tree") else
        [.tree[] | select(.path == $path)] |
        if length == 0 then "new" elif length == 1 and .[0].mode == "100644" then .[0].sha
        else error("unexpected cask entry") end end'
}

check_tap() {
    local tap=$1
    gh api "repos/$tap" | jq -e '
        .visibility == "public" and .archived == false and .default_branch == "main" and
        .permissions.push == true and .allow_squash_merge == true' >/dev/null \
        || fail 'The public tap needs a writable default branch named main and squash merging enabled.'
}

write_branch() {
    local tap=$1 base=$2 branch=$3 old=$4 file=$5 version=$6 head data
    head=$(gh api --paginate --slurp "repos/$tap/branches?per_page=100" | jq -er \
        --arg branch "$branch" '[.[][] | select(.name == $branch) | .commit.sha] | .[0] // "new"')
    if [[ $head == new ]]; then
        gh api --method POST "repos/$tap/git/refs" -f ref="refs/heads/$branch" -f sha="$base" >/dev/null
        head=$base
    fi
    if [[ $head == "$base" ]]; then
        data=$(base64 <"$file" | tr -d '\n')
        head=$(jq -n --arg old "$old" --arg content "$data" --arg branch "$branch" \
            --arg label "Publish Talk Dirty to Me $version" \
            '{message:$label,branch:$branch,content:$content} + (if $old == "new" then {} else {sha:$old} end)' \
            | gh api --method PUT "repos/$tap/contents/$cask_path" --input - --jq .commit.sha)
    fi
    [[ $head =~ ^[0-9a-f]{40}$ ]] || fail 'No commit returned from the tap update.'
    printf '%s\n' "$head"
}

merge_cask() {
    local tap=$1 branch=$2 head=$3 version=$4 number state
    number=$(gh api "repos/$tap/pulls?state=open&head=${tap%%/*}:$branch&base=main" --jq '.[0].number // empty')
    if [[ -z $number ]]; then
        number=$(gh api --method POST "repos/$tap/pulls" -f base=main -f head="$branch" \
            -f title="chore(cask): Publish Talk Dirty to Me $version" \
            -f body="Use the verified Developer ID disk image and its published SHA-256 for $version." --jq .number)
    fi
    [[ $number =~ ^[1-9][0-9]*$ ]] || fail 'No pull request number from the tap.'
    printf 'Review the cask at https://github.com/%s/pull/%s\n' "$tap" "$number" >&2
    while :; do
        state=$(gh api "repos/$tap/pulls/$number" | jq -er --arg sha "$head" '
            if .head.sha != $sha or .base.ref != "main" then error("tap PR changed")
            elif .merged then "merged" elif .state != "open" then error("tap PR closed")
            else .mergeable_state end')
        case "$state" in
            clean)
                gh api --method PUT "repos/$tap/pulls/$number/merge" -f sha="$head" -f merge_method=squash \
                    | jq -e '.merged == true' >/dev/null || fail 'GitHub did not merge the cask PR.'
                return 0
                ;;
            merged) return 0 ;;
            unknown) sleep 3 ;;
            *) fail 'Tap checks or reviews need attention. Resolve them on the PR and rerun this job.' ;;
        esac
    done
}

update_tap() (
    [[ $# == 3 ]] || fail 'Expected OWNER/REPO VERSION DIGEST.'
    local repo=$1 version=$2 digest=$3 owner tap branch work base old head expected found latest
    require_release_context
    require_repo "$repo"
    require_version "$version"
    require_sha256 "$digest"
    owner=${repo%%/*}
    tap="$owner/homebrew-talk-dirty-to-me"
    branch="release/talk-dirty-to-me-${version//./-}"
    check_tap "$tap"
    latest=$(gh api "repos/$repo/releases/latest" --jq .tag_name)
    [[ $latest == "v$version" ]] || fail 'The current release has changed. Refusing to downgrade the tap.'
    work=$(mktemp -d "${RUNNER_TEMP:?}/dictation-tap.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    scripts/cask.sh "$repo" "$version" "$digest" "$work" >&2
    expected=$(git hash-object --no-filters "$work/$cask_path")
    base=$(gh api "repos/$tap/commits/main" --jq .sha)
    old=$(tap_blob "$tap" "$base")
    if [[ $old != "$expected" ]]; then
        head=$(write_branch "$tap" "$base" "$branch" "$old" "$work/$cask_path" "$version")
        found=$(tap_blob "$tap" "$head")
        [[ $found == "$expected" ]] || fail 'The tap branch contains a different cask.'
        gh api "repos/$tap/compare/$base...$head" | jq -e --arg path "$cask_path" '
            .status == "ahead" and .ahead_by == 1 and [.files[].filename] == [$path]' >/dev/null \
            || fail 'The tap change must contain only the expected cask.'
        merge_cask "$tap" "$branch" "$head" "$version"
    fi
    found=$(tap_blob "$tap" main)
    [[ $found == "$expected" ]] || fail 'The default tap branch does not contain the published cask.'
    jq -n --arg owner "$owner" '{cask:(($owner | ascii_downcase) + "/talk-dirty-to-me/talk-dirty-to-me")}'
)

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then update_tap "$@"; fi
