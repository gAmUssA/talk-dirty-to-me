#!/bin/bash
# Shared input and integrity checks. Source from the project root.
set -euo pipefail

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

require_release_context() {
    [[ ${GITHUB_ACTIONS-} == true && ${RUNNER_ENVIRONMENT-} == github-hosted
        && ${GITHUB_EVENT_NAME-} == workflow_dispatch && ${GITHUB_REF-} == refs/heads/main ]] \
        || fail 'Run a release manually from main on a GitHub-hosted runner.'
}

require_version() {
    local number='(0|[1-9][0-9]{0,3})'
    [[ $1 =~ ^$number\.$number\.$number$ && $1 != 0.0.0 ]] || fail 'Use a stable version such as 0.1.0.'
}

require_repo() {
    [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || fail 'Expected GitHub owner/repository.'
}

require_build() {
    [[ $1 =~ ^[1-9][0-9]{0,8}$ ]] || fail 'Expected a positive numeric build number.'
}

require_team() {
    [[ $1 =~ ^[A-Z0-9]{10}$ ]] || fail 'Expected a ten-character Apple team ID.'
}

require_sha256() {
    [[ $1 =~ ^[a-f0-9]{64}$ ]] || fail 'Expected a lowercase SHA-256 digest.'
}

file_digest() {
    local digest
    digest=$(shasum -a 256 <"$1")
    digest=${digest%% *}
    require_sha256 "$digest"
    printf '%s\n' "$digest"
}

asset_name() {
    require_version "$1"
    printf 'TalkDirtyToMe-%s-arm64.dmg\n' "$1"
}

verify_download() {
    local dir=$1 filename=$2 digest
    digest=$(file_digest "$dir/$filename")
    printf '%s  %s\n' "$digest" "$filename" | cmp -s - "$dir/$filename.sha256" \
        || fail "Checksum mismatch for $filename."
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    fail 'Source this library from a release script.'
fi
