# Session 1 — Übergabe-Notiz

**Datum:** 2026-05-12
**Scope:** Schritte 1–6 der Implementierungs-Reihenfolge (Bash-Scripts, Templates, installer)

---

## Was funktioniert

- **`vc-task-new`** — legt Task-Datei korrekt an, ID-Sequenz fortlaufend, Slug-Generierung, `--feature`-Flag, Template-Override (`task.local.md`)
- **`vc-task-list`** — listet offene Tasks aus `docs/tasks/` und `docs/features/*/tasks/`, Plan-Indikator (P wenn `.plan.md` existiert), Feature-Spalte, sortiert nach ID
- **`vc-task-start`** — drei Modi: Working-Branch `work` (default), `--branch` (per-Task), `--worktree` (git worktree). Alle getestet außer `--worktree` (kein `git worktree`-Test im Test-Repo durchgeführt, aber Logik ist analog zu `--branch`)
- **`vc-task-finish`** — prüft uncommittete staged/modified Änderungen, verschiebt Task + Plan nach `done/`, macht Archiv-Commit mit korrektem `#<id>:`-Prefix
- **`vc-feature-new`** — legt Feature-Verzeichnis mit `tasks/done/`-Struktur und README an
- **`install.sh`** — rsync-Sync korrekt, `*.local.md` ausgenommen, Scripts werden `chmod +x` gesetzt, Schutz gegen Aufruf im Master-Repo selbst

## Gefundene Auffälligkeiten und Fixes

### 1. `mapfile` fehlt in Bash 3.2 (macOS default)
`vc-task-list` verwendete initial `mapfile -d ''` — ist erst in Bash 4.0. Auf macOS (Bash 3.2) sofortiger Fehler. **Gefixt:** Script auf POSIX-kompatible `while IFS= read -r -d ''`-Schleife umgeschrieben.

### 2. Oktal-Fallstrick bei ID-Arithmetik
`${BASH_REMATCH[1]#0}` bei ID `0001` → `001` — in `(( ... ))` als Oktal interpretiert. Bei IDs `008`+ Syntax-Fehler. **Gefixt:** Überall `$((10#$var))` für explizite Dezimal-Interpretation.

### 3. Status-Check in `vc-task-finish` zu streng
`git status --porcelain` sah untracked `.claude/`-Dateien (nach rsync-Sync) als Grund zum Abbruch. **Gefixt:** `grep -qv "^??"` — nur staged/modified Dateien blockieren den Finish.

### 4. Commit-Prefix hatte führende Nullen (`#001:` statt `#1:`)
ID-Entfernung führender Nullen war einstellig. **Gefixt:** `$((10#$ID))` ergibt die reine Dezimalzahl.

## Bewusst nicht getestet / aufgeschoben

- **`vc-task-start --worktree`** — Logik ist implementiert, aber im Test-Repo nicht durchgespielt (kein sinnvolles Szenario ohne echtes Projekt-Setup). Kandidat für Session-2-End-to-End-Test.
- **`vc-task-list` Plan-Indikator** — nur auf Dateiexistenz geprüft, kein Test mit echter `.plan.md`-Datei (die wird erst in Session 2 durch `/task-plan` erzeugt).
- **Skills** — `.claude/commands/` ist leer. Schritte 7–9 kommen in Session 2 mit Opus.
- **README.md** im Master-Repo — fehlt noch, kommt in Session 2.

## Was Session 2 braucht

1. Skills schreiben: `/commit`, `/docs-update`, `/task-plan`, `/task-execute` (in dieser Reihenfolge — von einfach nach komplex)
2. End-to-End-Durchlauf: `vc-task-new` → `/task-plan` (Plan-Agent) → neue Session → `/task-execute` → `/commit` → `vc-task-finish`
3. README.md im Master-Repo

**Test-Repo:** `~/develop/verdant-gl-test/` ist vorhanden und hat bereits einen `work`-Branch mit Commit-Historie.

## Repo-Stand

```
~/develop/verdant-gl/     ← Master-Repo, 1 Commit: "init: bash scripts, templates, installer"
~/develop/verdant-gl-test/ ← Test-Repo, Branch "work", mit ein paar Demo-Commits
```
