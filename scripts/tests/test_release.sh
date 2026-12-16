#!/bin/bash
# Exercise the version, fragment and cask contracts with a local Git history and Homebrew's parser.
set -euo pipefail
source scripts/tests/helpers.sh

main() {
    begin_suite
    local digest='7b81d456354fd88c67ab577022f85b6be585b44f92bfa6a388034d9a4f9c052d'
    local repo='gAmUssA/talk-dirty-to-me' version='0.7.2' dest="$scratch/mock tap" cask
    reject 'no arguments or distribution' scripts/ci-tools.sh invalid
    for invalid in v1.0.0 1.2 1.2.3-beta 0.0.0 01.2.3 1.2.03 '1.0.0/../'; do
        reject 'stable version' scripts/cask.sh "$repo" "$invalid" "$digest" "$dest"
    done
    reject 'SHA-256' scripts/cask.sh "$repo" "$version" 'broken' "$dest"
    reject 'owner/repository' scripts/cask.sh 'bad/repo#{code}' "$version" "$digest" "$dest"
    accept scripts/cask.sh "$repo" "$version" "$digest" "$dest"
    cask=$(jq -er .cask "$scratch/out")
    HOMEBREW_DEVELOPER=1 brew ruby -e '
      require "cask/cask_loader"
      cask = Cask::CaskLoader.from_path(Pathname(ARGV.fetch(0)))
      puts JSON.generate(cask.to_h)
    ' "$cask" >"$scratch/parsed.json"
    jq -e --arg digest "$digest" '
        .version == "0.7.2" and .sha256 == $digest and .token == "talk-dirty-to-me" and
        .url == "https://github.com/gAmUssA/talk-dirty-to-me/releases/download/v0.7.2/TalkDirtyToMe-0.7.2-arm64.dmg" and
        .depends_on.arch == [{"type":"arm","bits":64}] and .depends_on.macos == {">=":["15"]} and
        .auto_updates != true and .conflicts_with.cask == ["talk-dirty-to-me-preview"] and
        [.artifacts[].app] == [["Talk Dirty to Me.app"]]' "$scratch/parsed.json" >/dev/null
    passed=$((passed + 1))
    accept env SPARKLE_PUBLIC_ED_KEY=fixture scripts/cask.sh "$repo" "$version" "$digest" "$dest"
    accept env HOMEBREW_DEVELOPER=1 brew ruby -e '
      require "cask/cask_loader"
      cask = Cask::CaskLoader.from_path(Pathname(ARGV.fetch(0)))
      abort "No updater" unless cask.auto_updates
    ' "$cask"
    cp -R scripts "$scratch/"
    cd "$scratch"
    git init -q -b main
    git config user.name "Release Fixture"
    git config user.email "release@example.invalid"
    git config commit.gpgsign false
    mkdir changelog.d
    printf '%s\n' '---' 'bump: minor' '---' '### Added' '- First feature.' >changelog.d/one.md
    git add changelog.d
    git commit -q -m 'First version'
    accept scripts/release-notes.sh 0.1.0 notes
    accept grep -F 'First feature.' notes
    git tag v0.1.0
    reject 'must be newer' scripts/release-notes.sh 0.1.0 notes
    reject 'must be newer' scripts/release-notes.sh 0.0.9 notes
    reject 'release fragment' scripts/release-notes.sh 0.2.0 notes
    printf '%s\n' '---' 'bump: patch' '---' '### Fixed' '- Second change.' >changelog.d/two.md
    git add changelog.d
    git commit -q -m 'Second version'
    accept scripts/release-notes.sh 0.1.1 notes
    accept grep -F 'Second change.' notes
    if grep -F 'First feature.' notes; then exit 1; else [[ $? == 1 ]]; fi
    printf '%s\n' 'invalid' >changelog.d/two.md
    reject 'Malformed release fragment' scripts/release-notes.sh 0.1.1 notes
    report
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
