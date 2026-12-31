#!/usr/bin/env bash
[[ -n "${TRACE:-}" ]] && set -o xtrace
set -o errexit
set -o errtrace
set -o functrace
set -o noclobber
set -o nounset
set -o pipefail
shopt -s failglob
shopt -s huponexit
shopt -s inherit_errexit
shopt -s lastpipe
shopt -s nullglob
shopt -s shift_verbose

[[ -n "$(git diff --name-status --cached)" ]] && exit 0

date="$(date --iso-8601=seconds --date="${1:-now}")"
GIT_COMMITTER_DATE="$date" git commit --amend --no-edit --no-verify --date="$date"
