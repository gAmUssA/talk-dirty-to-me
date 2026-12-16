#!/bin/bash
# OWNER/REPO VERSION DIGEST DIR writes one Homebrew cask. Print its path as JSON or exit nonzero.
set -euo pipefail
source scripts/release-lib.sh

render_cask() {
    [[ $# == 4 ]] || fail 'Expected OWNER/REPO VERSION SHA256 DIR.'
    local repo=$1 version=$2 digest=$3 directory=$4 filename cask ruby_version='#{version}' updates=''
    require_repo "$repo"
    require_sha256 "$digest"
    filename=$(asset_name "$version")
    if [[ -n ${SPARKLE_PUBLIC_ED_KEY-} ]]; then updates=$'  auto_updates true\n'; fi
    cask="$directory/Casks/talk-dirty-to-me.rb"
    mkdir -p "$directory/Casks"
    cat >"$cask" <<EOF
cask "talk-dirty-to-me" do
  version "$version"
  sha256 "$digest"

  url "https://github.com/$repo/releases/download/v#{version}/${filename/"$version"/$ruby_version}"
  name "Talk Dirty to Me"
  desc "Local English and Russian dictation"
  homepage "https://github.com/$repo"

${updates}  conflicts_with cask: "talk-dirty-to-me-preview"
  depends_on arch: :arm64
  depends_on macos: :sequoia

  app "Talk Dirty to Me.app"
end
EOF
    jq -n --arg path "$cask" '{cask:$path}'
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then render_cask "$@"; fi
