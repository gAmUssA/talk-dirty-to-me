#!/bin/bash
# Check GitHub API responses and tap transitions against a local fixture without network or secrets.
set -euo pipefail
source scripts/tests/helpers.sh

main() {
    begin_suite
    local name=TalkDirtyToMe-0.1.0-arm64.dmg info head digest
    local driver=(/bin/bash -c 'source scripts/publish.sh; "$@"' test)
    local repo=Example/talk-dirty-to-me
    mkdir "$scratch/bin" "$scratch/local" "$scratch/remote"
    cp scripts/tests/fixture-gh.sh "$scratch/bin/gh"
    cp scripts/tests/fixture-curl.sh "$scratch/bin/curl"
    cp -R scripts "$scratch/"
    cd "$scratch"
    git init -q -b main
    git -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgsign=false \
        commit --allow-empty -qm Fixture
    head=$(git rev-parse HEAD)
    export GITHUB_ACTIONS=true RUNNER_ENVIRONMENT=github-hosted GITHUB_EVENT_NAME=workflow_dispatch GITHUB_REF=refs/heads/main
    export GITHUB_REPOSITORY="$repo" GITHUB_SHA=$head RUNNER_TEMP=$scratch TEST_HEAD=$head FIXTURE_DIR=$scratch
    export PATH="$scratch/bin:$PATH"
    unset GH_TOKEN GITHUB_TOKEN
    accept "${driver[@]}" require_main "$repo"
    reject 'differs from the workflow' "${driver[@]}" require_main Example/other
    reject 'public download' env VISIBILITY=private "${driver[@]}" require_main "$repo"
    reject 'branch moved' env TEST_HEAD=other "${driver[@]}" require_main "$repo"
    jq -n --arg sha "$head" --arg file "$name" '{
        target_commitish:$sha,tag_name:"v0.1.0",draft:true,prerelease:false,
        assets:[{id:1,name:$file,state:"uploaded",size:4},{id:2,name:($file+".sha256"),state:"uploaded",size:96}]
    }' >release.json
    accept "${driver[@]}" release_info "$repo" v0.1.0
    info=$(cat out)
    accept "${driver[@]}" check_release "$info" "$head" "$name"
    reject 'incomplete' "${driver[@]}" check_release "$info" changed "$name"
    reject 'incomplete' "${driver[@]}" check_release "$(jq 'del(.assets[1])' release.json)" "$head" "$name"
    reject 'incomplete' "${driver[@]}" check_release "$(jq '.prerelease=true' release.json)" "$head" "$name"
    printf test >download
    digest=$(shasum -a 256 <download)
    digest=${digest%% *}
    printf '%s  %s\n' "$digest" "$name" >download.sha256
    cp download "local/$name"
    cp download.sha256 "local/$name.sha256"
    accept "${driver[@]}" check_remote_assets "$repo" "$info" local "$name" remote
    accept "${driver[@]}" check_update_channel "$repo" 0.1.0 9 local remote
    accept "${driver[@]}" check_public_download "$repo" v0.1.0 "$name" remote "$digest" local
    local with_feed
    with_feed=$(jq '.assets += [{id:3,name:"appcast.xml",state:"uploaded",size:8}]' release.json)
    reject 'incomplete' "${driver[@]}" check_release "$with_feed" "$head" "$name"
    export SPARKLE_PUBLIC_ED_KEY=fixture
    accept "${driver[@]}" check_release "$with_feed" "$head" "$name"
    reject 'incomplete' "${driver[@]}" check_release "$info" "$head" "$name"
    reject 'different repository' "${driver[@]}" check_update_channel "$repo" 0.1.0 9 local remote
    printf 'verified' >appcast.xml
    cp appcast.xml local/
    accept "${driver[@]}" check_remote_assets "$repo" "$with_feed" local "$name" remote
    accept "${driver[@]}" check_public_download "$repo" v0.1.0 "$name" remote "$digest" local
    reject 'public feed differs' env STALE_FEED=true "${driver[@]}" check_public_download "$repo" v0.1.0 "$name" remote "$digest" local
    printf 'modified' >appcast.xml
    reject 'Uploaded appcast.xml differs' "${driver[@]}" check_remote_assets "$repo" "$with_feed" local "$name" remote
    unset SPARKLE_PUBLIC_ED_KEY
    reject 'channel enabled' "${driver[@]}" check_update_channel "$repo" 0.1.0 9 local remote
    rm local/appcast.xml
    jq '.draft = false' <<<"$with_feed" >release.json
    reject 'channel enabled' "${driver[@]}" check_update_channel "$repo" 0.1.1 10 local remote
    printf '%s\n' "$info" >release.json
    printf tampered >download
    reject 'differs from' "${driver[@]}" check_remote_assets "$repo" "$info" local "$name" remote
    reject 'Checksum mismatch' "${driver[@]}" verify_download remote "$name"
    local update=(scripts/update-tap.sh "$repo" 0.1.0 "$digest")
    reject 'writable' env WRITABLE=false "${update[@]}"
    reject 'downgrade' env LATEST=v0.2.0 "${update[@]}"
    reject 'only the expected cask' env CHANGE=README.md "${update[@]}"
    reject 'checks or reviews' env MERGE_STATE=blocked "${update[@]}"
    [[ ! -e merged ]]
    accept "${update[@]}"
    [[ -f merged ]]
    mv out installed.json
    accept jq -e '.cask == "example/talk-dirty-to-me/talk-dirty-to-me"' installed.json
    accept grep -F "$digest" cask.rb
    accept "${update[@]}"
    report
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
