#!/usr/bin/env bash
# Fails if the docs link to internal notes (HISTORY.md, decisions/), contain
# dates, or have broken relative links. Usage: scripts/check-docs.sh
cd "$(dirname "$0")/.." || exit 2
files="README.md CHANGELOG.md CONTRIBUTING.md SECURITY.md docs/README.md docs/ARCHITECTURE.md docs/manual"
rc=0
grep -rnE 'HISTORY\.md|decisions/' $files && rc=1
grep -rnE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' $files && rc=1
while IFS= read -r f; do
  dir=$(dirname "$f")
  while IFS= read -r t; do
    case "$t" in http*|mailto:*|'#'*|'') continue;; esac
    p="${t%%#*}"
    [ -e "$dir/$p" ] || { echo "$f: broken link $t"; rc=1; }
  done < <({ grep -oE '\]\([^)]*\)' "$f" | sed -E 's/^\]\(([^) ]*).*/\1/'
             grep -oE 'href="[^"]*"' "$f" | sed -E 's/^href="(.*)"/\1/'; })
done < <(find $files -name '*.md' -type f)
exit $rc
