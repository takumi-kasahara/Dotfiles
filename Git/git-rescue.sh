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

commits=$(git fsck --no-reflog | awk '/dangling commit/ { print $NF }')
if [ $# -gt 0 ]; then
  git log "$commits" -- "$@"
else
  git log --name-status "$commits"
fi
