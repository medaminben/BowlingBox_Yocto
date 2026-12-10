#!/bin/bash
# Fails if a file holds a board or owner ID, a private path or a date.
# Usage: scripts/check-no-ids.sh [--all | --rev <rev> | paths...]
#   (no arguments)  the staged files
#   --all           every tracked file
#   --rev <rev>     the tree of one commit
#   paths           the given files (also under scripts/tests/fixtures/ids/)
# Prints "file:line: <rule>: <match>" per hit; exit 1 if any, else 0.
# Rules: mac uuid hw-id home-path email date png-text.
set -euo pipefail
cd "$(dirname "$0")/.."

FIXTURES=scripts/tests/fixtures/ids/
GADGET_MACS='^(02:b0:b0:00:00:01|02:b0:b0:00:00:02)$'
HEX='[0-9A-Fa-f]'

declare -A RULES=(
  [mac]="\\b($HEX{2}:){5}$HEX{2}\\b"
  [uuid]="\\b$HEX{8}-$HEX{4}-$HEX{4}-$HEX{4}-$HEX{12}\\b"
  [hw-id]="(?i)\\b(ecid\\W{0,3}(0x)?(?=[0-9a-f]*\\d)[0-9a-f]{6,}|serial[ _-]?(number|no)?\\W{0,3}(?=[0-9a-z]*\\d)[0-9a-z]{8,})\\b"
  [home-path]="(?<![\\w.])/home/[A-Za-z_][A-Za-z0-9._-]*"
  [email]="[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.(?!(service|socket|target|timer|mount|path|slice|scope)\\b)[A-Za-z]{2,}"
  [date]="\\b(19|20)\\d{2}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])\\b"
)

found=0
report() { echo "$1:$2: $3: $4"; found=1; }

# PNG chunk types that carry text or metadata.
check_png() {
  local f=$1 name=$2 size off=8 len type
  size=$(stat -c %s "$f")
  while [ $((off + 8)) -le "$size" ]; do
    len=$((16#$(od -An -tx1 -j "$off" -N4 "$f" | tr -d ' \n')))
    type=$(dd if="$f" bs=1 skip=$((off + 4)) count=4 status=none)
    case $type in
      tEXt|iTXt|zTXt|eXIf) report "$name" "$off" png-text "$type" ;;
      IEND) break ;;
    esac
    off=$((off + 12 + len))
  done
}

# check_file <real path> <display name>
check_file() {
  local f=$1 name=$2 rule line m
  if [ "$(head -c 8 "$f" | od -An -tx1 | tr -d ' \n')" = 89504e470d0a1a0a ]; then
    check_png "$f" "$name"
    return
  fi
  local src=$f
  if [[ $name == *-crates.inc ]]; then
    src=$(mktemp)
    # Blank the checksum lines so line numbers stay right.
    sed 's/.*sha256sum.*//' "$f" >"$src"
  fi
  for rule in "${!RULES[@]}"; do
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      m=${line#*:}
      case $rule in
        mac) [[ ${m,,} =~ $GADGET_MACS ]] && continue ;;
        email) [[ $m == *@users.noreply.github.com || $m == noreply@github.com ]] && continue ;;
      esac
      report "$name" "${line%%:*}" "$rule" "$m"
    done < <(grep -InoP "${RULES[$rule]}" "$src" || true)
  done
  [ "$src" = "$f" ] || rm -f "$src"
}

tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

exempt() { [[ $1 == "$FIXTURES"* ]]; }

case ${1:-} in
  "")
    while IFS= read -r p; do
      exempt "$p" && continue
      git show ":$p" >"$tmp"; check_file "$tmp" "$p"
    done < <(git diff --cached --name-only --diff-filter=ACMR)
    ;;
  --all)
    while IFS= read -r p; do
      exempt "$p" && continue
      [ -f "$p" ] && check_file "$p" "$p"
    done < <(git ls-files)
    ;;
  --rev)
    rev=${2:?--rev needs a revision}
    while IFS= read -r p; do
      exempt "$p" && continue
      git show "$rev:$p" >"$tmp"; check_file "$tmp" "$p"
    done < <(git ls-tree -r --name-only "$rev")
    ;;
  *)
    for p in "$@"; do check_file "$p" "$p"; done
    ;;
esac

exit "$found"
