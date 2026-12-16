#!/bin/bash
# Prepare verified arm64 tools. Pass distribution for only the signing and installer tools.
# The caller owns the directory. A download, digest or extraction error aborts setup.
set -euo pipefail
source scripts/release-lib.sh

fetch_tool() {
    local repo=$1 release=$2 digest=$3 file actual
    file=${release##*/}
    require_sha256 "$digest"
    curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' \
        "https://github.com/$repo/releases/download/$release" -o "$file"
    actual=$(file_digest "$file")
    [[ $actual == "$digest" ]] || fail "Unexpected checksum for $file."
}

build_tools() {
    # Review release assets and their SHA-256 digests monthly with the Xcode image.
    fetch_tool yonaskolb/XcodeGen 2.46.0/xcodegen.zip \
        4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806
    fetch_tool realm/SwiftLint 0.65.1/portable_swiftlint.zip \
        c1e429b0599cf1b516f369a2d9ec04eaf0e436f3c12b637df8851fa52ff694d0
    fetch_tool koalaman/shellcheck v0.11.0/shellcheck-v0.11.0.darwin.aarch64.tar.gz \
        339b930feb1ea764467013cc1f72d09cd6b869ebf1013296ba9055ab2ffbd26f
    fetch_tool rhysd/actionlint v1.7.12/actionlint_1.7.12_darwin_arm64.tar.gz \
        aba9ced2dee8d27fecca3dc7feb1a7f9a52caefa1eb46f3271ea66b6e0e6953f
    fetch_tool mvdan/sh v3.15.0/shfmt_v3.15.0_darwin_arm64 \
        f47c095e05b61181986ae2043ff5025b6b7232ac194a75f519ab3f8e364653a9
    fetch_tool gitleaks/gitleaks v8.30.1/gitleaks_8.30.1_darwin_arm64.tar.gz \
        b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5
    unzip -q xcodegen.zip
    mv xcodegen/bin xcodegen/share .
    unzip -q portable_swiftlint.zip swiftlint -d bin
    tar -xf shellcheck-v0.11.0.darwin.aarch64.tar.gz -C bin --strip-components 1 shellcheck-v0.11.0/shellcheck
    tar -xf actionlint_1.7.12_darwin_arm64.tar.gz -C bin actionlint
    tar -xf gitleaks_8.30.1_darwin_arm64.tar.gz -C bin gitleaks
    install -m 755 shfmt_v3.15.0_darwin_arm64 bin/shfmt
    rm shfmt_v3.15.0_darwin_arm64
}

install_tools() (
    local dir
    [[ $# == 0 || ($# == 1 && $1 == distribution) ]] || fail 'Expected no arguments or distribution.'
    [[ $(uname -sm) == 'Darwin arm64' ]] || fail 'The CI tools require Apple silicon.'
    dir=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/dictation-tools.XXXXXXXX")
    trap 'rm -rf "$dir"' EXIT
    cd "$dir"
    fetch_tool astral-sh/uv 0.13.5/uv-aarch64-apple-darwin.tar.gz \
        743f85035a1996ecb350659e01cd9faea9709829be09b1b4b03c73eaf3c9cd73
    if [[ ${1-} == distribution ]]; then
        fetch_tool sparkle-project/Sparkle 2.11.0/Sparkle-for-Swift-Package-Manager.zip \
            f5328479d1cc4474e22ee872b4bba05f1db736490aedf9edfa50cf07f98a6c15
        unzip -q Sparkle-for-Swift-Package-Manager.zip bin/sign_update
    else
        build_tools
    fi
    tar -xf uv-aarch64-apple-darwin.tar.gz -C bin --strip-components 1
    rm ./*.zip ./*.tar.gz
    jq -n --arg bin "$dir/bin" '{bin:$bin}'
    trap - EXIT
)

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then install_tools "$@"; fi
