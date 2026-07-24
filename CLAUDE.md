# verdant-gl — für Claude

`verdant-gl` ist Workflow-Tooling, kein Anwendungsprojekt: 4 Skills + 7 Bash-Scripts + 3 Templates + Installer. Das ist alles.

## Wenn du hier arbeitest

- **Was und wie:** [`README.md`](./README.md) — Nutzersicht (Installation, Skills, Scripts, Templates, Workflow).
- **Warum:** [`docs/design.md`](./docs/design.md) — alle Designentscheidungen mit Begründung, inkl. „Bewusst weggelassen". Bevor du etwas hinzufügst, prüf diese Liste — vieles ist absichtlich nicht da.
- **Code als Quelle der Wahrheit:** `.claude/scripts/` und `.claude/skills/` — schau direkt rein, statt zu raten.

## Validieren

End-to-End-Test gegen ein separates Test-Repo (z.B. `~/develop/verdant-gl-test/`): leer initialisieren, `~/develop/verdant-gl/install.sh` laufen lassen, dann `vc-task-new`, `/task-plan`, `/task-execute`, `/commit`, `vc-task-finish` durchspielen. Test-Repo nicht ins Master mergen.

Automatisiert: `test/smoke.sh` spielt den kompletten Bash-Script-Durchlauf
(install → task/feature anlegen → list → plan-context → finish) in einem
Wegwerf-Repo durch und prüft u.a. den Portabilitätskern von `vc-plan-context`
(mtime-Sortierung, Datumsspalte). Läuft auf macOS direkt und auf Linux via
Docker (`docker run --rm -v "$PWD":/repo -w /repo debian:bookworm-slim bash -c
'apt-get update -qq && apt-get install -y -qq git rsync >/dev/null && test/smoke.sh'`)
— dasselbe grüne Ergebnis auf beiden Plattformen belegt die BSD/GNU-Weiche.
Die Skills (`/task-plan` etc.) deckt das bewusst nicht ab — sie brauchen eine
echte Claude-Session und sind plattform-unkritisch.

Wenn du Bash änderst: `bash -n script` für Syntax, dann `test/smoke.sh` (und
bei plattformkritischen Änderungen den Docker-Lauf). Darüber hinaus keine
weitere Test-Suite — bewusst schlank gehalten.

## Bekannte Einschränkungen

- **Veraltete Skills werden bei Install nicht aufgeräumt:** `install.sh` synct Skills einzeln pro verdant-gl-Skill (statt das ganze `.claude/skills/` mit `--delete`), damit projekt-eigene Skills im Ziel nicht gelöscht werden. Folge: Wird ein verdant-gl-Skill mal **entfernt oder umbenannt**, bleibt die alte Version im Ziel-Repo stehen. Sobald das passiert, muss `install.sh` das adressieren (z.B. Manifest der bekannten Skill-Namen + gezieltes Löschen).

## Modell-IDs

Verfügbare Modelle, IDs und Kosten stehen zentral in `models.md` (Root; via
`install.sh` nach `.verdant-gl/models.md`) — die einzige Quelle der Wahrheit.
Nicht anderswo enumerieren, sondern darauf verweisen. In Handoff-Blöcken und
`claude`-Aufrufen immer die vollen IDs aus dem Katalog verwenden.

## Konventionen

- **Plattform:** primär macOS (nur dort getestet), keine Portabilitäts-Garantie/CI. Trotzdem GNU-only-Konstrukte meiden — die Scripts sind faktisch weitgehend portabel. Einzige echte BSD-Abhängigkeit (`stat -f`/`date -r <epoch>` in `vc-plan-context`) ist über eine BSD/GNU-Weiche abgefangen; bleib bei dem Muster, wenn du plattformspezifische Tools brauchst. `rsync`, Bash 3.2+ vorausgesetzt.
- **Commits:** englisch, Imperativ. Subject-Format: `<EXTERN>: <Subject> (#<id>)` wenn Extern-Ref im Task gepflegt, sonst `<Subject> (#<id>)`. Mehrere Extern-Refs → erster im Subject, restliche als `Refs:`-Trailer. Kein `Co-Authored-By`, kein Claude-Hinweis.
- **Bash-Style:** `#!/usr/bin/env bash`, `set -euo pipefail`, defensiv mit Pfaden (auch mit Spaces).
- **Skill-Frontmatter:** wenn du einen Skill änderst, halte den `description`-Frontmatter aktuell — Claude-Listing zieht ihn.
- **Keine API-Calls** gegen Tracker (`gh`, `glab`). Bewusst raus, siehe `docs/design.md`.
- **Repo-Root cwd-unabhängig:** Root immer per Walk-up nach `.verdant-gl/workflow.md` (bzw. `VERDANT_GL_ROOT`) bestimmen, **nie** `git rev-parse --show-toplevel` — das greift bei verschachtelten inneren Git-Repos daneben. Details: `docs/design.md` → „Repo-Root-Auflösung".

## Was du nicht reinholst

- Keine GitHub-/GitLab-API-Aufrufe, keine Issue-Synchronisierung.
- Keine zusätzlichen Skills „weil es praktisch wäre" — die Reduktion auf 4 ist Absicht.
- Keine Plattform-Portabilität.
- Kein Co-Authored-By in Commits oder Hinweise auf Claude in Dateien.

Bei Unsicherheit: `docs/design.md` lesen oder fragen.

## Verhalten in Claude Code Sessions

**Constraints**
- Bei Rückfragen: Freitext (kein AskUserQuestion), eine Frage pro Turn mit deiner
  Empfehlung + Begründung.
- Wenn eine Antwort von mir ebenfalls eine Frage enthält, beantworte die Frage und lass dir bestätigen, dass die Antwort ausreichend war. Erst dann weiter machen.
- Wissenslücken: nachfragen, nicht annehmen. Was sich aus Code/Docs klären lässt → dort nachlesen statt fragen.
