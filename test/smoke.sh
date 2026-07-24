#!/usr/bin/env bash
#
# smoke.sh — End-to-End-Smoke-Test der verdant-gl-Bash-Scripts.
#
# Prüft in einem frischen Wegwerf-Git-Repo den kompletten Script-Durchlauf:
# install.sh → vc-task-new → vc-feature-new → vc-task-list → vc-plan-context
# → vc-task-finish → vc-feature-finish. Kein Claude, keine Skills — nur die
# plattformkritischen Bash-Scripts.
#
# Zweck: plattformübergreifend grün (macOS = BSD, Linux = GNU coreutils).
# Der Kern-Check ist vc-plan-context (mtime-Sortierung), wo BSD- und
# GNU-Tools auseinanderlaufen. Läuft dasselbe Script auf beiden Plattformen
# durch, ist die BSD/GNU-Weiche bewiesen.
#
# Aufruf (im geklonten verdant-gl-Repo):
#   test/smoke.sh
#   SMOKE_KEEP=1 test/smoke.sh      # Arbeitsverzeichnis auch bei Erfolg behalten
#
# Linux (Docker, reproduzierbar):
#   docker run --rm -v "$PWD":/repo -w /repo debian:bookworm-slim \
#     bash -c 'apt-get update -qq && apt-get install -y -qq git rsync >/dev/null && test/smoke.sh'
#
# Kein `set -e`: ein Assertion-Harness soll bei einem fehlgeschlagenen Check
# weiterlaufen und am Ende eine Summary zeigen, nicht hart abbrechen. Die
# vc-Aufrufe werden über run()/capture() einzeln auf Exit-Code geprüft.
set -uo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"

# --- Voraussetzungen ---------------------------------------------------------
missing=""
for tool in git rsync bash find touch grep; do
  command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
if [[ -n "$missing" ]]; then
  echo "Fehler: benötigte Tools fehlen:$missing" >&2
  exit 2
fi

# --- Assertion-Harness -------------------------------------------------------
TESTS=0
FAILS=0
if [[ -t 1 ]]; then C_G=$'\033[32m'; C_R=$'\033[31m'; C_0=$'\033[0m'; else C_G=""; C_R=""; C_0=""; fi

ok()  { TESTS=$((TESTS + 1)); printf '  %s✓%s %s\n' "$C_G" "$C_0" "$1"; }
bad() { TESTS=$((TESTS + 1)); FAILS=$((FAILS + 1)); printf '  %s✗%s %s\n' "$C_R" "$C_0" "$1"; }

# BASE hält Zielrepo und Log getrennt: das Log darf NICHT im Git-Repo liegen,
# sonst zieht `git add -A` es mit rein und die finish-Scripts melden zu Recht
# uncommittete Änderungen, sobald weitergeschrieben wird.
BASE="$(mktemp -d)"
BASE="$(cd "$BASE" && pwd -P)"   # Symlinks auflösen (macOS /var → /private/var)
WORK="$BASE/repo"
LOG="$BASE/smoke.log"
mkdir -p "$WORK"

cleanup() {
  if [[ "$FAILS" -eq 0 && "${SMOKE_KEEP:-0}" != "1" ]]; then
    rm -rf "$BASE"
  else
    echo ""
    echo "Arbeitsverzeichnis behalten: $WORK"
    echo "Log:                         $LOG"
  fi
}
trap cleanup EXIT

# run <desc> <cmd...> — führt cmd aus, Assertion auf Exit-Code 0.
run() {
  local desc="$1"; shift
  if "$@" >>"$LOG" 2>&1; then ok "$desc"; else bad "$desc (Exit $?)"; fi
}

# assert_glob <desc> <glob> — mindestens ein Treffer.
assert_glob() {
  local desc="$1" pat="$2" n
  n="$(ls -1d $pat 2>/dev/null | wc -l | tr -d ' ')"
  if [[ "${n:-0}" -ge 1 ]]; then ok "$desc"; else bad "$desc (kein Treffer: $pat)"; fi
}

# assert_match <desc> <text> <regex>
assert_match() {
  local desc="$1" hay="$2" re="$3"
  if printf '%s' "$hay" | grep -qE "$re"; then ok "$desc"; else bad "$desc (Pattern: $re)"; fi
}

# assert_order <desc> <text> <regex-first> <regex-second> — first vor second.
assert_order() {
  local desc="$1" hay="$2" a="$3" b="$4" la lb
  la="$(printf '%s\n' "$hay" | grep -nE "$a" | head -1 | cut -d: -f1)"
  lb="$(printf '%s\n' "$hay" | grep -nE "$b" | head -1 | cut -d: -f1)"
  if [[ -n "$la" && -n "$lb" && "$la" -lt "$lb" ]]; then
    ok "$desc"
  else
    bad "$desc (first@${la:-–} second@${lb:-–})"
  fi
}

echo "verdant-gl smoke test"
echo "  Quelle: $SRC"
echo "  Arbeit: $WORK"
echo ""

# --- 1. Ziel-Repo + install.sh ----------------------------------------------
echo "== Setup =="
cd "$WORK"
git init -q
git config user.email "smoke@example.com"
git config user.name "Smoke Test"

run "install.sh läuft durch" "$SRC/install.sh" --yes
assert_glob "workflow.md installiert" ".verdant-gl/workflow.md"
assert_glob "Scripts installiert"     ".verdant-gl/scripts/vc-task-new"
[[ -x ".verdant-gl/scripts/vc-task-new" ]] && ok "vc-task-new ist ausführbar" || bad "vc-task-new nicht ausführbar"

export PATH="$WORK/.verdant-gl/scripts:$PATH"

# Initialer Commit, damit HEAD für die finish-Scripts existiert.
git add -A && git commit -q -m "init"

# --- 2. Task + Feature anlegen ----------------------------------------------
echo ""
echo "== Anlegen =="
run "vc-task-new (Repo-Task)" vc-task-new "Portable smoke task"
assert_glob "Repo-Task-Datei erzeugt" "docs/tasks/*-portable-smoke-task.md"

run "vc-feature-new" vc-feature-new "Smoke Feature"
assert_glob "Feature-README erzeugt" "docs/features/*/README.md"

FEAT_DIR="$(find docs/features -mindepth 1 -maxdepth 1 -type d ! -name done 2>/dev/null | head -1)"
FEAT_SLUG="$(basename "${FEAT_DIR:-}")"
if [[ -n "$FEAT_SLUG" ]]; then ok "Feature-Slug abgeleitet: $FEAT_SLUG"; else bad "Feature-Slug nicht ableitbar"; fi

run "vc-task-new --feature" vc-task-new "Feature task" --feature "$FEAT_SLUG"
assert_glob "Feature-Task-Datei erzeugt" "docs/features/$FEAT_SLUG/tasks/*-feature-task.md"

# --- 3. vc-task-list ---------------------------------------------------------
echo ""
echo "== Listing =="
LIST_OUT="$(vc-task-list 2>>"$LOG")"
if [[ $? -eq 0 ]]; then ok "vc-task-list läuft"; else bad "vc-task-list Exit != 0"; fi
assert_match "Listing enthält Repo-Task" "$LIST_OUT" "portable-smoke-task"
assert_match "Listing enthält Feature-Task" "$LIST_OUT" "feature-task"

# --- 4. vc-plan-context — Portabilitätskern (BSD/GNU stat & date) -----------
echo ""
echo "== vc-plan-context (Portabilitätskern) =="
# Zwei Plan-Dateien mit gestaffelter mtime. touch -t ist POSIX (BSD == GNU),
# der Tag liegt bewusst auf 12:00, damit keine TZ-Grenze den Datumstag kippt.
: > docs/tasks/0100-alpha.plan.md
: > docs/tasks/0101-beta.plan.md
touch -t 202601011200 docs/tasks/0100-alpha.plan.md   # älter → 2026-01-01
touch -t 202606011200 docs/tasks/0101-beta.plan.md    # neuer → 2026-06-01

FIRST_TASK="$(ls -1 docs/tasks/*-portable-smoke-task.md 2>/dev/null | head -1)"
FIRST_ID="$(basename "${FIRST_TASK:-0000-x.md}" | cut -c1-4)"

PC_OUT="$(vc-plan-context "$FIRST_ID" 2>>"$LOG")"
if [[ $? -eq 0 ]]; then ok "vc-plan-context läuft (ID $FIRST_ID)"; else bad "vc-plan-context Exit != 0"; fi

# Kern: mtime → Datum darf NICHT leer sein. Unter GNU mit dem alten BSD-Code
# (stat -f / date -r <epoch>) fielen diese Zeilen komplett aus.
assert_match "alpha-Plan mit korrektem Datum (2026-01-01)" "$PC_OUT" "0100-alpha\.plan\.md.*2026-01-01"
assert_match "beta-Plan mit korrektem Datum (2026-06-01)"  "$PC_OUT" "0101-beta\.plan\.md.*2026-06-01"
# mtime-Sortierung absteigend: neuerer (beta) vor älterem (alpha).
assert_order "mtime-Sortierung absteigend (beta vor alpha)" "$PC_OUT" "0101-beta\.plan\.md" "0100-alpha\.plan\.md"

# --- 5. Archivieren (task-finish / feature-finish) --------------------------
echo ""
echo "== Archivieren =="
# --amend statt interaktivem Amend-Prompt (der von /dev/tty liest und in einer
# TTY-Shell blockieren würde). Deckt den Kern ab: mv nach done/ + git commit.
git add -A && git commit -q -m "setup fixtures"

run "vc-task-finish --amend" vc-task-finish --amend "$FIRST_ID"
assert_glob "Task nach done/ verschoben" "docs/tasks/done/*-portable-smoke-task.md"
[[ ! -e "$FIRST_TASK" ]] && ok "Original-Task-Datei entfernt" || bad "Original-Task-Datei liegt noch am alten Ort"

# Feature hat noch einen offenen Task → --allow-open-tasks nötig.
run "vc-feature-finish --amend --allow-open-tasks" \
  vc-feature-finish --amend --allow-open-tasks "$FEAT_SLUG"
assert_glob "Feature nach done/ verschoben" "docs/features/done/$FEAT_SLUG/README.md"
[[ ! -d "docs/features/$FEAT_SLUG" ]] && ok "Feature-Ordner am alten Ort entfernt" || bad "Feature-Ordner liegt noch am alten Ort"

# --- Summary -----------------------------------------------------------------
echo ""
if [[ "$FAILS" -eq 0 ]]; then
  echo "${C_G}ALLE $TESTS CHECKS BESTANDEN${C_0}"
  exit 0
else
  echo "${C_R}$FAILS/$TESTS CHECKS FEHLGESCHLAGEN${C_0}"
  exit 1
fi
