#!/usr/bin/env bash
set -euo pipefail

# Wird im Zielprojekt-Root aufgerufen: ~/develop/verdant-gl/install.sh

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="$(pwd)"

if [[ ! -d "$DEST/.git" ]]; then
  echo "Fehler: kein Git-Repo im aktuellen Verzeichnis ($DEST)." >&2
  echo "Wechsle zuerst in den Projekt-Root." >&2
  exit 1
fi

if [[ "$SRC" == "$DEST" ]]; then
  echo "Fehler: install.sh darf nicht im Master-Repo selbst aufgerufen werden." >&2
  exit 1
fi

echo "Sync verdant-gl: $SRC → $DEST"

mkdir -p "$DEST/.claude/commands" "$DEST/.claude/scripts" "$DEST/.claude/templates"

rsync -av --delete \
  --exclude '*.local.md' \
  --exclude 'settings.local.json' \
  "$SRC/.claude/commands/" "$DEST/.claude/commands/"

rsync -av --delete \
  "$SRC/.claude/scripts/" "$DEST/.claude/scripts/"

rsync -av \
  --exclude '*.local.md' \
  "$SRC/templates/" "$DEST/.claude/templates/"

chmod +x "$DEST/.claude/scripts/"vc-*

echo ""
echo "verdant-gl erfolgreich installiert."
echo ""
echo "Empfehlung: PATH zum Projekt-Root setzen:"
echo "  export PATH=\"\$PATH:$DEST/.claude/scripts\""
echo ""
echo "Oder einmalig per Shell-Alias bzw. in .envrc (direnv)."
