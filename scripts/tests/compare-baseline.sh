#!/bin/bash
# Compares two variable dumps taken with `bitbake -e`, one "<recipe> VAR=value"
# per line, and prints each variable whose value differs or is missing on one side.
# Usage: scripts/tests/compare-baseline.sh [--allow VAR]... <baseline-env> <new-env>
#   --allow VAR          VAR may differ in every recipe
#   --allow recipe:VAR   VAR may differ in that recipe only
# Exit 1 if a variable outside the allow list differs, else 0.
set -euo pipefail

allow=()
while [ $# -gt 0 ]; do
    case $1 in
        --allow) allow+=("$2"); shift 2 ;;
        *) break ;;
    esac
done
[ $# -eq 2 ] || { echo "usage: $0 [--allow VAR]... <baseline-env> <new-env>" >&2; exit 2; }

declare -A old new
load() {
    local -n map=$1
    local line key
    while IFS= read -r line; do
        [ -n "$line" ] || continue
        key=${line%%=*}
        map[$key]=${line#*=}
    done < "$2"
}
load old "$1"
load new "$2"

allowed() {
    local recipe=${1%% *} var=${1#* } a
    for a in "${allow[@]}"; do
        [ "$a" = "$var" ] || [ "$a" = "$recipe:$var" ] && return 0
    done
    return 1
}

rc=0
while IFS= read -r key; do
    o=${old[$key]-<unset>} n=${new[$key]-<unset>}
    [ "$o" = "$n" ] && continue
    if allowed "$key"; then tag=allowed; else tag=DIFF; rc=1; fi
    echo "$tag $key"
    echo "  - $o"
    echo "  + $n"
done < <(printf '%s\n' "${!old[@]}" "${!new[@]}" | sort -u)
exit $rc
