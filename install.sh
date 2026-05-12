#!/usr/bin/env bash
set -euo pipefail

# Wird im Zielprojekt-Root aufgerufen: ~/develop/verdant-gl/install.sh [--yes]

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="$(pwd)"

AUTO_YES=0
for arg in "$@"; do
  case "$arg" in
    --yes|-y) AUTO_YES=1 ;;
    *) echo "Fehler: unbekanntes Argument: $arg" >&2; exit 1 ;;
  esac
done

if [[ ! -d "$DEST/.git" ]]; then
  echo "Fehler: kein Git-Repo im aktuellen Verzeichnis ($DEST)." >&2
  echo "Wechsle zuerst in den Projekt-Root." >&2
  exit 1
fi

if [[ "$SRC" == "$DEST" ]]; then
  echo "Fehler: install.sh darf nicht im Master-Repo selbst aufgerufen werden." >&2
  exit 1
fi

cat <<EOF
verdant-gl installieren:
  Quelle: $SRC
  Ziel:   $DEST

Die folgenden Verzeichnisse werden mit --delete synchronisiert
(Inhalte im Ziel werden überschrieben oder gelöscht):
  $DEST/.claude/commands/
  $DEST/.verdant-gl/scripts/
  $DEST/.verdant-gl/templates/  (ohne --delete; *.local.md bleibt)
  $DEST/.verdant-gl/workflow.md (überschrieben)

EOF

if [[ $AUTO_YES -eq 0 ]]; then
  read -r -p "Fortfahren? (j/n) " answer
  case "$answer" in
    j|J|y|Y) ;;
    *) echo "Abgebrochen."; exit 1 ;;
  esac
fi

echo "Sync verdant-gl: $SRC → $DEST"

mkdir -p "$DEST/.claude/commands" "$DEST/.verdant-gl/scripts" "$DEST/.verdant-gl/templates"

rsync -av --delete \
  --exclude '*.local.md' \
  --exclude 'settings.local.json' \
  "$SRC/.claude/commands/" "$DEST/.claude/commands/"

rsync -av --delete \
  "$SRC/.claude/scripts/" "$DEST/.verdant-gl/scripts/"

rsync -av \
  --exclude '*.local.md' \
  "$SRC/templates/" "$DEST/.verdant-gl/templates/"

rsync -av "$SRC/workflow.md" "$DEST/.verdant-gl/workflow.md"

chmod +x "$DEST/.verdant-gl/scripts/"vc-*

echo ""
echo "verdant-gl erfolgreich installiert."
echo ""
echo "Empfehlung: PATH zum Projekt-Root setzen:"
echo "  export PATH=\"\$PATH:$DEST/.verdant-gl/scripts\""
echo ""
echo "Oder einmalig per Shell-Alias bzw. in .envrc (direnv)."
