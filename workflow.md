# verdant-gl — Workflow im Zielprojekt

Diese Datei wird von [verdant-gl](https://github.com/) per `install.sh`
ins Zielprojekt nach `.verdant-gl/workflow.md` gesynkt und soll Claude
in einer frischen Session den Workflow erklären. Sie ist
**read-only** im Sinne von: nicht im Zielprojekt anpassen — Änderungen
werden beim nächsten `install.sh` überschrieben. Projektspezifische
Ergänzungen gehören in `CLAUDE.md` oder in `*.local.md`-Templates.

## Was verdant-gl ist

Leichtgewichtiges Task-Management für lokale Solo-Projekte ohne
externen Tracker. Tasks und Pläne liegen als Markdown im Repo.

## Datei-Layout

```
docs/
├─ tasks/
│  ├─ <id>-<slug>.md          ← Ziel + Akzeptanzkriterien
│  ├─ <id>-<slug>.plan.md     ← Implementierungsplan + Handoff
│  └─ done/                   ← abgeschlossene Tasks (.md + .plan.md)
└─ features/
   └─ <name>/
      ├─ README.md
      └─ tasks/               ← Feature-spezifische Tasks (gleiche Struktur)
```

`<id>` ist 4-stellig zero-padded (`0042`), `<slug>` aus dem Titel
abgeleitet.

## Workflow — pro Task

1. **Anlegen** auf `main`:
   `vc-task-new "<titel>" [--feature <name>]`
   → erzeugt `docs/tasks/<id>-<slug>.md`.
   Optional: `--body-file .verdant-gl/tmp/<task-slug>-body.md` übergibt
   einen vorformulierten Markdown-Body (Ziel/Kontext/Akzeptanzkriterien).
   Dateiname slug-basiert und eindeutig halten; Datei wird nach dem
   Einlesen automatisch gelöscht.
2. **Beschreiben** (von Hand oder per `--body-file`): Ziel und Akzeptanzkriterien ausfüllen.
3. **Plan-Session** auf `main` (typisch Opus):
   `/task-plan <id>` → schreibt `<id>-<slug>.plan.md` mit `## Plan`
   und `## Handoff` (inkl. empfohlenem Modell und Branch-Modus).
   **Hinweis:** Empfiehlt der Plan-Agent `claude-haiku-4-5`, erscheint eine
   Warnung — Haiku 4.5 unterstützt den `auto` Permission-Mode nicht, die
   Execute-Session zeigt dann Permission-Prompts. Alternativ: `claude-sonnet-4-6`.
4. **Execute-Session** in neuer Claude-Instanz gemäß Handoff:
   bei Strategie `work` vorher `vc-task-start <id>` (außerhalb Claude)
   mit dem empfohlenen Branch-Modus; bei `single` entfällt das.
   `/task-execute <id>` lädt dann den Plan und arbeitet die Schritte ab.
5. **Committen**: `/commit` → Commit mit Prefix `#<id>: <Subject>`
   (englisch, Imperativ).
6. **Doku-Drift** (optional): `/docs-update` → schlägt Edits an
   Dokumentation vor, falls Code abweicht.
7. **Abschließen**: `vc-task-finish <id>` → verschiebt `.md` +
   `.plan.md` nach `done/` und macht Archiv-Commit. **Kein**
   automatischer Merge nach `main`.

## Skills

| Skill | Zweck |
|---|---|
| `/task-plan <id>` | Plan-Agent erstellt Implementierungsplan |
| `/task-execute <id>` | Lädt Plan, wechselt Branch, arbeitet Schritte ab |
| `/commit [<id>]` | Commit mit Prefix `#<id>:` |
| `/docs-update` | Erkennt Doku-Drift, schlägt Edits vor |

## Bash-Scripts (`.verdant-gl/scripts/`)

| Script | Zweck |
|---|---|
| `vc-task-new "<titel>" [--feature <name>] [--body-file <pfad>]` | Task-Datei anlegen |
| `vc-task-list` | Offene Tasks listen |
| `vc-task-start <id> [--branch\|--worktree]` | Branch wechseln |
| `vc-task-finish <id>` | Task archivieren |
| `vc-feature-new "<name>"` | Feature-Ordner anlegen |
| `vc-feature-finish [--allow-open-tasks] <name>` | Feature archivieren |
| `vc-plan-context <id>` | _Skill-intern_, von `/task-plan` aufgerufen — nicht von Hand nutzen |

## Branch-Strategie

Pro Projekt konfigurierbar über `.verdant-gl/templates/config.local.md`
(Zeile `Branch-Strategie: single|work`, vom Sync ausgenommen; als
Startpunkt `config.local.md.example` dorthin kopieren). Default ohne
Datei: `work`.

### `single` — alles auf einem Branch

Tasks werden auf dem **aktuellen Branch** abgearbeitet (typisch `main`
oder ein einzelner Dev-Branch). Kein separater `work`-Branch, keine
Per-Task-Isolation. `/task-plan` lässt Branch-Empfehlung und -Abfrage
weg, der Handoff enthält keinen `vc-task-start`-Aufruf, und
`/task-execute` überspringt die Branch-Verifikation. `vc-task-start`
wird nicht gebraucht.

### `work` — Working-Branch-Modell

Der Plan-Agent empfiehlt im `## Handoff` einen Modus; `vc-task-start`
setzt ihn um:

- **`work` (Default):** alle Tasks auf einem gemeinsamen `work`-Branch.
- **`--branch`:** eigener Branch `task/<id>-<slug>`, abgezweigt von `work`.
- **`--worktree`:** separater Git-Worktree unter
  `<repo>-worktrees/task/<id>-<slug>`.

Empfohlenes Setup: Haupt-Repo bleibt auf `main` (für `vc-task-new`
und Plan-Sessions), `work` läuft in einem Worktree daneben — beide
Claude-Instanzen können parallel offen bleiben.

Ein explizites `--branch`/`--worktree` an `vc-task-start` überschreibt
die Strategie auch in einem `single`-Projekt (One-off-Isolation).

## Konventionen

- **Commits:** englisch, Imperativ, Prefix `#<id>:` wo Task vorhanden.
  Kein `Co-Authored-By`-Footer, kein Claude-Hinweis.
- **Tasks** werden nicht automatisch nach `main` gemergt — das macht
  der User bewusst.
- **Templates** (`.verdant-gl/templates/*.md`) sind per `*.local.md`
  projektspezifisch überschreibbar; `*.local.md` wird vom Sync nicht
  angefasst.

## Kontext aus verwandten Plänen

`/task-plan` sucht vor dem Start automatisch nach vorhandenen Plänen
und zeigt sie als Kandidaten an — du wählst, welche als Kontext in den
Plan-Agenten einfließen sollen.

**Feature-Task:** Alle Pläne aus demselben Feature-Ordner werden
vollständig angeboten (aktive und abgeschlossene, kein Mengen-Limit).
Zusätzlich kannst du Pläne aus dem Rest des Repos ergänzen.

**Solo-Task:** Alle Pläne aus `docs/` werden nach Datum sortiert
angeboten; ab 15 Kandidaten nur die 7 neuesten.

Da Task- und Plan-Dateien lokal liegen, kann der Plan-Agent bei Bedarf
auch die zugehörige Task-Datei eines gewählten Plans nachlesen — der
Pfad ist im Kandidaten-Display sichtbar.
