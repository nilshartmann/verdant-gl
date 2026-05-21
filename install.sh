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

if ! git -C "$DEST" rev-parse --git-dir &>/dev/null; then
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
  $DEST/.claude/skills/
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

mkdir -p "$DEST/.claude/skills" "$DEST/.verdant-gl/scripts" "$DEST/.verdant-gl/templates"

rsync -av --delete \
  --exclude '*.local.md' \
  --exclude 'settings.local.json' \
  "$SRC/.claude/skills/" "$DEST/.claude/skills/"

rsync -av --delete \
  "$SRC/.claude/scripts/" "$DEST/.verdant-gl/scripts/"

rsync -av \
  --exclude '*.local.md' \
  "$SRC/templates/" "$DEST/.verdant-gl/templates/"

rsync -av "$SRC/workflow.md" "$DEST/.verdant-gl/workflow.md"

chmod +x "$DEST/.verdant-gl/scripts/"vc-*

# settings.json mergen (optional, mit jq)
WORKFLOW_SETTINGS="$SRC/.claude/settings.json"
PROJECT_SETTINGS="$DEST/.claude/settings.json"

if [[ -f "$WORKFLOW_SETTINGS" ]]; then
  if [[ $AUTO_YES -eq 0 ]]; then
    read -r -p "Workflow-Permissions aus settings.json ins Projekt mergen? [y/N] " answer2
  else
    answer2="y"
  fi
  if [[ "$answer2" =~ ^[Yy]$ ]]; then
    if ! command -v jq &>/dev/null; then
      echo "WARNUNG: jq nicht installiert — settings.json nicht gemergt." >&2
    elif [[ ! -f "$PROJECT_SETTINGS" ]]; then
      mkdir -p "$DEST/.claude"
      cp "$WORKFLOW_SETTINGS" "$PROJECT_SETTINGS"
      echo "settings.json angelegt."
    else
      merged=$(jq -s '
        .[0] as $proj |
        .[1] as $wf |
        $proj | .permissions.allow = (($proj.permissions.allow // []) + ($wf.permissions.allow // []) | unique)
      ' "$PROJECT_SETTINGS" "$WORKFLOW_SETTINGS")
      printf '%s\n' "$merged" > "$PROJECT_SETTINGS"
      echo "settings.json gemergt."
    fi
  fi
fi

# CLAUDE.md: Workflow-Hinweis für Claude-Sessions
DEST_CLAUDE_MD="$DEST/CLAUDE.md"
CLAUDE_MD_BLOCK='## verdant-gl

Dieses Projekt verwendet verdant-gl für Task-Management.
Lies `.verdant-gl/workflow.md` für den vollständigen Workflow (Skills, Scripts, Konventionen).'

if [[ ! -f "$DEST_CLAUDE_MD" ]]; then
  if [[ $AUTO_YES -eq 0 ]]; then
    read -r -p "CLAUDE.md mit verdant-gl-Workflow-Hinweis anlegen? [y/N] " answer3
  else
    answer3="y"
  fi
  if [[ "$answer3" =~ ^[Yy]$ ]]; then
    printf '%s\n' "$CLAUDE_MD_BLOCK" > "$DEST_CLAUDE_MD"
    echo "CLAUDE.md angelegt."
  fi
else
  echo ""
  echo "CLAUDE.md bereits vorhanden — ergänze bei Bedarf folgenden Block:"
  echo ""
  printf '%s\n' "$CLAUDE_MD_BLOCK"
  echo ""
fi

echo ""
echo "verdant-gl erfolgreich installiert."
echo ""
echo "Nächste Schritte:"
echo "  1. PATH setzen (oder in .envrc / Shell-Profil eintragen):"
echo "       export PATH=\"\$PATH:$DEST/.verdant-gl/scripts\""
echo ""
echo "  2. CLAUDE.md befüllen — Projektstruktur, Build-Befehle, Konventionen."
