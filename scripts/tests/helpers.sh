#!/bin/bash
# Small assertions shared by release tests. Each invocation runs in its own Bash process.
set -euo pipefail

begin_suite() {
    passed=0
    scratch=$(mktemp -d "${TMPDIR:-/tmp}/dictation-check.XXXXXXXX")
    trap 'rm -rf "$scratch"' EXIT
    export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_INSTALL_CLEANUP=1
}

accept() {
    "$@" >"$scratch/out" 2>"$scratch/err" || {
        cat "$scratch/err" >&2
        printf 'Unexpected rejection by %s\n' "$1" >&2
        exit 1
    }
    passed=$((passed + 1))
}

reject() {
    local reason=$1
    shift
    if "$@" >"$scratch/out" 2>"$scratch/err"; then
        printf 'Expected failure from %s\n' "$1" >&2
        exit 1
    fi
    grep -Fi -- "$reason" "$scratch/err" >/dev/null || {
        cat "$scratch/err" >&2
        printf 'Expected a diagnostic containing %s\n' "$reason" >&2
        exit 1
    }
    passed=$((passed + 1))
}

report() {
    jq -n --argjson count "$passed" '{passed:$count}'
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    echo 'Source the helpers from a release test.' >&2
    exit 1
fi
