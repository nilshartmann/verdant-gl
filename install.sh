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
  $DEST/.claude/skills/<skill>/  (nur verdant-gl-Skills; projekt-eigene Skills bleiben)
  $DEST/.verdant-gl/scripts/
  $DEST/.verdant-gl/templates/  (ohne --delete; *.local.md bleibt)
  $DEST/.verdant-gl/workflow.md (überschrieben)
  $DEST/.verdant-gl/models.md   (überschrieben)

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

# Skills einzeln pro verdant-gl-Skill syncen — NICHT das ganze .claude/skills/
# mit --delete, sonst würden projekt-eigene Skills im Ziel gelöscht.
# --delete pro Skill-Verzeichnis entfernt nur veraltete Dateien innerhalb
# eines verdant-gl-Skills.
for skill_dir in "$SRC/.claude/skills/"*/; do
  skill="$(basename "$skill_dir")"
  mkdir -p "$DEST/.claude/skills/$skill"
  rsync -av --delete \
    --exclude '*.local.md' \
    --exclude 'settings.local.json' \
    "$skill_dir" "$DEST/.claude/skills/$skill/"
done

rsync -av --delete \
  "$SRC/.claude/scripts/" "$DEST/.verdant-gl/scripts/"

rsync -av \
  --exclude '*.local.md' \
  "$SRC/templates/" "$DEST/.verdant-gl/templates/"

rsync -av "$SRC/workflow.md" "$DEST/.verdant-gl/workflow.md"

rsync -av "$SRC/models.md" "$DEST/.verdant-gl/models.md"

# Migration: planning-hints.md → planning-hints.local.md (Namenskonvention)
OLD_HINTS="$DEST/.verdant-gl/templates/planning-hints.md"
NEW_HINTS="$DEST/.verdant-gl/templates/planning-hints.local.md"
if [[ -f "$OLD_HINTS" ]]; then
  if [[ -f "$NEW_HINTS" ]]; then
    echo "WARNUNG: planning-hints.md UND planning-hints.local.md vorhanden." >&2
    echo "  /task-plan liest nur planning-hints.local.md — planning-hints.md bitte manuell prüfen und entfernen." >&2
  else
    if [[ $AUTO_YES -eq 0 ]]; then
      read -r -p "Veraltete planning-hints.md gefunden — zu planning-hints.local.md umbenennen? [y/N] " answer_hints
    else
      answer_hints="y"
    fi
    if [[ "$answer_hints" =~ ^[Yy]$ ]]; then
      mv "$OLD_HINTS" "$NEW_HINTS"
      echo "planning-hints.md → planning-hints.local.md umbenannt."
    else
      echo "Hinweis: planning-hints.md wird von /task-plan nicht mehr gelesen (nur planning-hints.local.md)." >&2
    fi
  fi
fi

chmod +x "$DEST/.verdant-gl/scripts/"vc-*

# settings.json mergen (optional, mit jq)
WORKFLOW_SETTINGS="$SRC/.claude/settings.json"
PROJECT_SETTINGS="$DEST/.claude/settings.json"

# Allow-Einträge, die frühere verdant-gl-Versionen gesynkt haben und die heute
# falsch oder überflüssig sind. Der Merge ist sonst rein additiv, d.h. solche
# Reste blieben in bereits installierten Projekten für immer stehen.
# Beim Entfernen/Umbenennen einer Regel den alten Eintrag hier eintragen.
OBSOLETE_ALLOW='[
  "Write(.verdant-gl/tmp/**)"
]'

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
      merged=$(jq -s --argjson obsolete "$OBSOLETE_ALLOW" '
        .[0] as $proj |
        .[1] as $wf |
        $proj | .permissions.allow = ((($proj.permissions.allow // []) - $obsolete) + ($wf.permissions.allow // []) | unique)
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
