#!/bin/bash
# Run every release suite after make dmg. Return JSON with the number of successful checks.
# Fail on errors, empty suites or missing tools. Fixtures live only in temporary directories.
set -euo pipefail

run_suites() {
    local suite result count total=0
    unset SPARKLE_PUBLIC_ED_KEY SPARKLE_PRIVATE_KEY
    [[ $# == 0 ]] || {
        echo 'Expected no arguments.' >&2; exit 1
    }
    for suite in scripts/tests/test_*.sh; do
        result=$("$suite")
        count=$(jq -er '.passed | numbers | select(. > 0)' <<<"$result")
        printf '%s passed %s checks.\n' "$suite" "$count" >&2
        total=$((total + count))
    done
    ((total > 0)) || {
        echo 'No release tests ran.' >&2; exit 1
    }
    jq -n --argjson total "$total" '{passed:$total}'
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then run_suites "$@"; fi
