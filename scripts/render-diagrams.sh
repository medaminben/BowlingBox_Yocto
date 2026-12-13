#!/bin/bash
# Render docs/diagrams/*.mmd to docs/images/diagrams/*.svg with mermaid-cli.
# Usage: scripts/render-diagrams.sh [--check]
#   --check  render nothing; exit 1 if an .mmd has no .svg or a markdown
#            file still holds a mermaid fence.
# mermaid-cli lives in build/mermaid (npm install @mermaid-js/mermaid-cli there).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/docs/diagrams"
OUT="$ROOT/docs/images/diagrams"
MMDC="$ROOT/build/mermaid/node_modules/.bin/mmdc"
PUPPETEER="$ROOT/build/mermaid/puppeteer.json"
CONFIG="$SRC/mermaid-config.json"

check() {
    local bad=0 f name
    for f in "$SRC"/*.mmd; do
        [ -e "$f" ] || continue
        name="$(basename "$f" .mmd)"
        if [ ! -f "$OUT/$name.svg" ]; then
            echo "missing SVG: docs/images/diagrams/$name.svg"
            bad=1
        fi
    done
    while IFS= read -r f; do
        echo "mermaid blocks in ${f#"$ROOT"/}: $(grep -c '^```mermaid' "$f")"
        bad=1
    done < <(grep -rl --include='*.md' --exclude-dir=build --exclude-dir=layers \
                 '^```mermaid' "$ROOT" || true)
    return "$bad"
}

if [ "${1:-}" = "--check" ]; then
    check
    exit $?
fi

if [ ! -x "$MMDC" ]; then
    echo "mmdc not found: install mermaid-cli in build/mermaid" >&2
    exit 2
fi
mkdir -p "$OUT"
for f in "$SRC"/*.mmd; do
    [ -e "$f" ] || continue
    name="$(basename "$f" .mmd)"
    "$MMDC" -p "$PUPPETEER" -c "$CONFIG" -i "$f" -o "$OUT/$name.svg" -b white -q
    # mermaid writes width="100%": in an <img> that stretches the diagram to
    # the page width. Give it the size of its viewBox instead.
    read -r w h < <(grep -oE 'viewBox="[^"]*"' "$OUT/$name.svg" | head -1 |
                    awk -F'[" ]' '{printf "%d %d\n", $4 + 0.5, $5 + 0.5}')
    sed -i "0,/ width=\"100%\"/s// width=\"$w\" height=\"$h\"/" "$OUT/$name.svg"
done
