#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# What the official Vorssaint added since you last looked.
#
#   Tools/upstream-news.sh            show what is new on the official GitHub
#   Tools/upstream-news.sh --report   also save it as personal/novedades-<date>.md
#   Tools/upstream-news.sh --mark     mark everything shown as reviewed
#
# Reads only: it fetches the official repository (remote "upstream", which
# cannot be pushed to) and never changes your branch. The last reviewed
# commit lives in this checkout's git config (vorssaint.reviewed).

set -euo pipefail
cd "$(dirname "$0")/.."

REPORT=0
MARK=0
for arg in "$@"; do
    case "$arg" in
        --report) REPORT=1 ;;
        --mark)   MARK=1 ;;
        *) echo "Uso: $0 [--report] [--mark]" >&2; exit 2 ;;
    esac
done

if ! git remote get-url upstream >/dev/null 2>&1; then
    git remote add upstream https://github.com/vorssaint/vorssaint-utils.git
    git remote set-url --push upstream DISABLED
fi

echo "▸ Consultando el GitHub oficial de Vorssaint…"
git fetch upstream main --tags --quiet

LATEST="$(git rev-parse upstream/main)"
REVIEWED="$(git config --get vorssaint.reviewed || git merge-base HEAD upstream/main)"
COUNT="$(git rev-list --count "$REVIEWED..$LATEST")"

if (( COUNT == 0 )); then
    echo "✓ Sin novedades: ya revisaste hasta $(git log -1 --format='%h · %ad' --date=short "$LATEST")."
    exit 0
fi

LAST_TAG="$(git describe --tags --abbrev=0 "$LATEST" 2>/dev/null || echo '—')"
NEW_TAGS="$(git tag --merged "$LATEST" --no-merged "$REVIEWED" 2>/dev/null | sort -V | tr '\n' ' ')"

report() {
    echo "# Novedades de Vorssaint oficial"
    echo
    echo "- Revisado hasta: \`$(git log -1 --format='%h · %ad' --date=short "$REVIEWED")\`"
    echo "- Último en GitHub: \`$(git log -1 --format='%h · %ad' --date=short "$LATEST")\` (versión $LAST_TAG)"
    echo "- Cambios nuevos: **$COUNT**"
    [[ -n "${NEW_TAGS// /}" ]] && echo "- Versiones nuevas: $NEW_TAGS"
    echo
    echo "## Qué dice el CHANGELOG"
    echo
    # Only the lines the official changelog gained since the last review.
    local added
    added="$(git diff "$REVIEWED" "$LATEST" -- CHANGELOG.md | grep '^+' | grep -v '^+++' | sed 's/^+//' || true)"
    if [[ -n "$added" ]]; then echo "$added"; else echo "_Sin cambios en el CHANGELOG._"; fi
    echo
    echo "## Commits"
    echo
    git log --no-merges --format='- %ad · `%h` %s' --date=short "$REVIEWED..$LATEST"
    echo
    echo "## Áreas tocadas"
    echo
    echo '```'
    git diff --dirstat=files,3 "$REVIEWED" "$LATEST" -- Sources | sed 's#Sources/Vorssaint/##'
    echo '```'
}

report

if (( REPORT )); then
    mkdir -p personal
    FILE="personal/novedades-$(date +%Y-%m-%d).md"
    report > "$FILE"
    echo
    echo "✓ Guardado en $FILE"
fi

if (( MARK )); then
    git config vorssaint.reviewed "$LATEST"
    echo "✓ Marcado como revisado hasta $(git log -1 --format='%h' "$LATEST")."
else
    echo
    echo "Cuando termines de revisarlo: $0 --mark"
fi
