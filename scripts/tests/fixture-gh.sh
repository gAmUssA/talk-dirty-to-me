#!/bin/bash
# Offline GitHub CLI responses for a single release and an empty tap. Unknown calls fail.
set -euo pipefail

main() {
    local tap=repos/Example/homebrew-talk-dirty-to-me app=repos/Example/talk-dirty-to-me
    local head=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa work=${FIXTURE_DIR:?}
    [[ $1 == api ]] || exit 2
    shift
    case "$*" in
        "$app") jq -n --arg visibility "${VISIBILITY:-public}" '{visibility:$visibility,default_branch:"main",archived:false}' ;;
        "$app/commits/main --jq .sha") printf '%s\n' "${TEST_HEAD:?}" ;;
        "$app/releases/latest --jq .tag_name") printf '%s\n' "${LATEST:-v0.1.0}" ;;
        "--paginate --slurp $app/releases?per_page=100" | "--paginate --slurp repos/gAmUssA/talk-dirty-to-me/releases?per_page=100")
            jq -s '[.]' "$work/release.json"
            ;;
        "-H Accept: application/octet-stream $app/releases/assets/1") cat "$work/download" ;;
        "-H Accept: application/octet-stream $app/releases/assets/2") cat "$work/download.sha256" ;;
        "-H Accept: application/octet-stream $app/releases/assets/3" | "-H Accept: application/octet-stream repos/gAmUssA/talk-dirty-to-me/releases/assets/3")
            cat "$work/appcast.xml"
            ;;
        "$tap") jq -n --argjson push "${WRITABLE:-true}" '{visibility:"public",default_branch:"main",archived:false,permissions:{push:$push},allow_squash_merge:true}' ;;
        "$tap/commits/main --jq .sha") printf '%s\n' "${TEST_HEAD:?}" ;;
        "$tap/git/trees/"*)
            if [[ $1 == "$tap/git/trees/$head?recursive=1" || -e $work/merged ]]; then
                jq -n --arg sha "$(git hash-object "$work/cask.rb")" \
                    '{truncated:false,tree:[{path:"Casks/talk-dirty-to-me.rb",mode:"100644",sha:$sha}]}'
            else
                echo '{"truncated":false,"tree":[]}'
            fi
            ;;
        "--paginate --slurp $tap/branches?per_page=100") echo '[[]]' ;;
        "--method POST $tap/git/refs "*) touch "$work/branch" ;;
        "--method PUT $tap/contents/Casks/talk-dirty-to-me.rb "*)
            [[ -e $work/branch ]]
            jq -er 'select(.branch == "release/talk-dirty-to-me-0-1-0") | .content' \
                | /usr/bin/base64 -D >"$work/cask.rb"
            printf '%s\n' "$head"
            ;;
        "$tap/compare/"*)
            jq -n --arg name "${CHANGE:-Casks/talk-dirty-to-me.rb}" \
                '{status:"ahead",ahead_by:1,files:[{filename:$name}]}'
            ;;
        "$tap/pulls?state=open"*) printf '\n' ;;
        "--method POST $tap/pulls "*) echo 17 ;;
        "$tap/pulls/17")
            jq -n --arg sha "$head" --arg state "${MERGE_STATE:-clean}" \
                '{head:{sha:$sha},base:{ref:"main"},merged:false,state:"open",mergeable_state:$state}'
            ;;
        "--method PUT $tap/pulls/17/merge -f sha=$head -f merge_method=squash")
            touch "$work/merged"
            echo '{"merged":true}'
            ;;
        *)
            echo 'Unexpected GitHub CLI request.' >&2; exit 2
            ;;
    esac
}
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
