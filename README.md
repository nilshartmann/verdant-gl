# verdant-gl

Leichtgewichtiger Claude-Code-Workflow für **lokale Projekte ohne
externen Tracker** (macOS, Solo-Nutzung). Tasks und Pläne als Markdown
im Repo, keine MRs, Working-Branch-Modell.

## Zentrale Idee — Plan vs. Ausführung

Pro Task gibt es zwei Dateien: `<id>-<slug>.md` enthält das Ziel und
die Akzeptanzkriterien; `<id>-<slug>.plan.md` enthält den konkreten
Implementierungsplan. Diese Trennung spiegelt zwei Phasen wider, die
typischerweise in **zwei Claude-Sessions** ablaufen — Plan-Session mit
Opus, Execute-Session mit dem vom Plan-Agenten empfohlenen Modell.

## Installation

```bash
cd ~/dein/projekt
~/develop/verdant-gl/install.sh
```

Synchronisiert `.claude/skills/`, `.verdant-gl/scripts/` und
`.verdant-gl/templates/` ins Zielprojekt. Vor dem Sync wird gefragt
(`--yes` zum Überspringen). `*.local.md`-Templates im Ziel bleiben
unverändert.

Optional in `~/.zshrc` oder `.envrc`:

```bash
export PATH="$PATH:./.verdant-gl/scripts"
```

## Nach der Installation

`install.sh` legt Skills, Scripts, Templates und `.verdant-gl/workflow.md`
ins Zielprojekt — Claude selbst muss noch auf die Workflow-Doku
hingewiesen werden. Zwei kleine Schritte:

### CLAUDE.md ergänzen

In die projekt-eigene `CLAUDE.md` (falls nicht vorhanden: anlegen)
eine kurze Referenz aufnehmen:

```markdown
## Workflow

Dieses Projekt nutzt verdant-gl für Task-Management. Den vollständigen
Workflow (Datei-Layout, Skills, Scripts, Branch-Modelle, Konventionen)
beschreibt `.verdant-gl/workflow.md` — vor neuen Tasks oder unklarem
Vorgehen dort nachschlagen.
```

Inhaltliche Updates landen automatisch beim nächsten `install.sh`-Lauf
in `.verdant-gl/workflow.md`; die CLAUDE.md-Referenz bleibt stabil.

### Onboarding-Prompt für eine erste Claude-Session

In einer frischen Claude-Session im Projekt einmalig ausführen, damit
Claude Projektstruktur und Workflow zusammen verinnerlicht:

```
Mach dich mit diesem Projekt vertraut:
- Lies CLAUDE.md und .verdant-gl/workflow.md komplett.
- Scanne die Verzeichnisstruktur auf oberster Ebene.
- Schau dir – falls vorhanden – einen abgeschlossenen Task in
  docs/tasks/done/ an, um den verdant-gl-Workflow in der Praxis zu sehen.
- Fasse anschließend in 5–10 Sätzen zusammen: Worum geht es im Projekt,
  wie ist es strukturiert, und wie läuft der verdant-gl-Workflow hier
  konkret ab.
```

## Footprint im Zielprojekt

```
projekt/
├─ .claude/
│  └─ skills/           ← Skills (rsync)
├─ .verdant-gl/
│  ├─ scripts/          ← vc-* Bash-Helper (rsync)
│  ├─ templates/        ← Templates + lokale *.local.md
│  └─ workflow.md       ← Workflow-Doku für Claude (rsync)
├─ CLAUDE.md            ← projekt-spezifisch, von Hand
└─ docs/
   ├─ tasks/
   │  ├─ 0042-foo.md
   │  ├─ 0042-foo.plan.md
   │  └─ done/
   └─ features/
      └─ <name>/
         ├─ README.md
         └─ tasks/
```

## Workflow — ein kompletter Durchlauf

### Schritt 1 — Task anlegen

_Branch: `main`_

Neuen Task mit Titel anlegen, optional unter einem Feature-Ordner.

```bash
.verdant-gl/scripts/vc-task-new "Watering-Endpoint hinzufügen"
# → docs/tasks/0042-watering-endpoint-hinzufuegen.md
```

**Extern-Refs (Jira) direkt im Titel:** Prefix der Form `<JIRA>:` (mehrere
kommagetrennt) wird automatisch ins `**Extern:**`-Feld übernommen und vom
Titel gestrippt. Die Jira-ID bleibt im Dateinamen erhalten.

```bash
.verdant-gl/scripts/vc-task-new "ABC-123: Refactor auth module"
# → docs/tasks/0042-abc-123-refactor-auth-module.md
# Titel im File: "Refactor auth module", Extern: ABC-123
```

Gleiches Schema für `vc-feature-new`.

### Schritt 2 — Task beschreiben

_Branch: `main`_

Task-Body von Hand ausfüllen: Ziel und Akzeptanzkriterien.

```markdown
# docs/tasks/0042-watering-endpoint-hinzufuegen.md
## Ziel

POST /api/watering/:zoneId soll eine Bewässerungszone für eine
angegebene Dauer starten. Der Endpoint soll Eingaben validieren
und Fehler als JSON zurückgeben.

## Akzeptanzkriterien

- [ ] POST /api/watering/:zoneId akzeptiert `{ duration: number }`
- [ ] Ungültige Zone-IDs liefern 404
- [ ] Fehlende oder negative duration liefert 400
```

### Schritt 3 — Plan-Session

_Branch: `main`_

Claude (typisch Opus) erstellt den Implementierungsplan. Der Skill
liest automatisch das zugehörige Task-Dokument (`0042-….md`) als
Eingabe. Der Plan-Agent schreibt `docs/tasks/0042-…plan.md` mit
`## Plan` und `## Handoff`. Im Handoff steht das empfohlene Modell
für die Execute-Session — der Plan-Agent wählt es aus dem Modellkatalog
`.verdant-gl/models.md` (verfügbare Modelle mit Kosten und Auswahl-Heuristik).

```bash
claude --model claude-opus-4-8 --effort medium
> /task-plan 42
```

### Schritt 4 — Execute-Session

_Branch: bei Strategie `work` vorher mit `vc-task-start` setzen (Flag
laut Handoff-Empfehlung); bei `single` entfällt das — du bleibst auf dem
aktuellen Branch._

Bei Strategie `work` `vc-task-start` außerhalb von Claude ausführen,
danach neue Claude-Instanz mit dem Modell aus dem Handoff starten.
`/task-execute` lädt den Plan und arbeitet die Schritte aus `## Plan` ab.

```bash
vc-task-start 42 --branch         # nur bei Strategie 'work'; bzw. --worktree oder ohne Flag
claude --model claude-sonnet-5 --effort medium
> /task-execute 42
```

**Mehr-Session-Zyklus:** `/task-execute` aktualisiert nach jedem Schritt den
`## Stand`-Abschnitt der Plan-Datei (*Erledigt*, *Nächster Schritt*). Bei
langer Session und Abschnittsgrenzen schlägt der Skill vor, zu committen und
die Session zu beenden — Wiedereinstieg: neue Session, `/task-execute <id>`,
der Stand führt direkt zum nächsten Schritt. Ist der Task laut Stand fertig
(oder bereits in `done/`): Nacharbeits-Modus — der Skill fragt, was
nachzubearbeiten ist, statt abzubrechen.

### Schritt 5 — Committen

_Branch: `work` oder `task/0042-…` (je nach gewähltem Branch-Modell)_

Erstellt einen Commit. Subject-Format: `<EXTERN>: <Subject> (#<id>)` wenn
im Task ein Extern-Ref (Jira-ID) gepflegt ist, sonst `<Subject> (#<id>)`.

```bash
> /commit
# mit Extern-Ref:  "ABC-123: Add watering endpoint (#42)"
# ohne:            "Add watering endpoint (#42)"
```

Aus einer `task-execute`-Session wird am Ende `/commit <id> -m "<subject>"`
vorgeschlagen: das Subject steht dort schon fest, der Skill leitet es dann
nicht erneut aus dem Diff ab und committet alle offenen Änderungen in einem
Commit (sensible Pfade bleiben ausgeschlossen). Sprache (laut
`commit.local.md`), Prefix/Suffix und Extern-Ref wendet der Skill weiterhin
selbst an.

### Schritt 6 — Doku-Drift prüfen (optional)

_Branch: `work` oder `task/0042-…` (je nach gewähltem Branch-Modell)_

Erkennt Abweichungen zwischen Dokumentation und den Branch-Änderungen
und schlägt konkrete Edits vor.

```bash
> /docs-update
```

### Schritt 7 — Task abschließen

_Branch: `work` oder `task/0042-…` (je nach gewähltem Branch-Modell)_

Verschiebt `.md` + `.plan.md` nach `done/` und macht einen
Archiv-Commit. Kein automatischer Merge nach main.

```bash
.verdant-gl/scripts/vc-task-finish 42
```

**Feature abschließen:** Sind alle Tasks eines Features erledigt, archiviert
`vc-feature-finish <feature>` den ganzen Ordner nach `docs/features/done/`
(Archiv-Commit, kein Auto-Merge). Bei noch offenen Tasks bricht es ab;
`--allow-open-tasks` archiviert sie unverändert mit — z.B. für Tasks, die
auf anderem Weg erledigt wurden und nur zur Doku mitwandern sollen.

```bash
.verdant-gl/scripts/vc-feature-finish user-onboarding
```

## Komponenten

### Skills (`.claude/skills/`)

| Skill | Zweck |
|---|---|
| `/task-plan <id>` | Plan-Agent erstellt Implementierungsplan, schreibt `<id>-<slug>.plan.md` |
| `/task-execute <id>` | Lädt Plan, prüft Arbeitsumgebung, arbeitet Schritte ab (`vc-task-start` läuft davor außerhalb von Claude) |
| `/commit [<id>] [-m <subject>]` | Commit `<EXTERN>: <Subject> (#<id>)` bzw. `<Subject> (#<id>)` (Default englisch/Imperativ, pro Projekt via `commit.local.md` umstellbar). Mit `-m` wird das Subject vorgegeben (kein Diff-Ableiten) und alle offenen Änderungen landen in einem Commit |
| `/docs-update` | Erkennt Doku-Drift gegenüber Branch-Diff, schlägt konkrete Edits vor |

### Bash-Scripts (`.verdant-gl/scripts/`)

| Script | Zweck |
|---|---|
| `vc-task-new "<titel>" [--feature <name>]` | Task-Datei anlegen, ID 4-stellig zero-padded |
| `vc-task-list` | Alle offenen Tasks listen, mit Plan-Indikator |
| `vc-task-start <id> [--branch\|--worktree]` | Branch wechseln (richtet sich nach Branch-Strategie; `single` = kein Wechsel) |
| `vc-task-finish <id>` | Task + Plan nach `done/`, Archiv-Commit |
| `vc-feature-new "<name>"` | Feature-Ordner mit README anlegen |
| `vc-feature-finish [--allow-open-tasks] <feature>` | Feature-Ordner nach `docs/features/done/`, Archiv-Commit. Bricht bei offenen Tasks ab, `--allow-open-tasks` archiviert sie mit |
| `vc-plan-context <id>` | _Skill-intern:_ bündelt die Datei-Suchen von `/task-plan` (Task-Datei, referenzierte Tasks, Plan-Kandidaten) in einem Aufruf — spart Permission-Rückfragen. Nicht von Hand aufrufen. |

### Templates (`.verdant-gl/templates/`)

Mitgelieferte Templates können projektspezifisch angepasst werden: Eine
`*.local.md`-Datei (z.B. `task.local.md`) im selben Verzeichnis wird
beim `install.sh`-Sync **nicht** überschrieben.

| Template | Zweck | Override |
|---|---|---|
| `task.md` | Vorlage für neue Task-Dateien, wird von `vc-task-new` befüllt | `task.local.md` |
| `feature-README.md` | Vorlage für Feature-Ordner, wird von `vc-feature-new` angelegt | `feature-README.local.md` |
| `handoff.md` | Struktur des `## Handoff`-Abschnitts, den der Plan-Agent schreibt | `handoff.local.md` |
| `planning-hints.local.md.example` | Beispiel für projektspezifische Planungshinweise an den Plan-Agenten — zu `planning-hints.local.md` kopieren und anpassen; nur Letztere wird von `/task-plan` eingelesen, falls vorhanden | `planning-hints.local.md` |
| `commit.local.md.example` | Beispiel-Konfiguration für `/commit` (Sprache, Single-Line-only) — zu `commit.local.md` kopieren und anpassen; nur Letztere wird gelesen | `commit.local.md` |
| `config.local.md.example` | Beispiel-Konfiguration für die Branch-Strategie (`single`/`work`) — zu `config.local.md` kopieren; gelesen von `vc-task-start`, `/task-plan`, `/task-execute` | `config.local.md` |

## Branch-Strategie

Pro Projekt konfigurierbar über `.verdant-gl/templates/config.local.md`
(Zeile `Branch-Strategie: single|work`; vom Sync ausgenommen, als
Startpunkt `config.local.md.example` dorthin kopieren). Default ohne
Datei: `work`.

### Strategie `single` — alles auf einem Branch

Für Projekte, in denen du nur auf **einem Branch** arbeitest (typisch
`main` oder ein einzelner Dev-Branch). Es gibt keinen separaten
`work`-Branch und keine Per-Task-Isolation:

- `/task-plan` lässt die Branch-Empfehlung und die Branch-Abfrage weg;
  der Handoff enthält keinen `vc-task-start`-Aufruf.
- `/task-execute` überspringt die Branch-Verifikation und arbeitet auf
  dem aktuellen Branch.
- `vc-task-start` wird nicht gebraucht. Ein explizites
  `--branch`/`--worktree` überschreibt die Strategie aber weiterhin, falls
  du einen einzelnen Task doch isolieren willst.

Aktivieren:

```bash
cp .verdant-gl/templates/config.local.md.example \
   .verdant-gl/templates/config.local.md
# enthält bereits: Branch-Strategie: single
```

## Strategie `work` — Working-Branch-Modell

`vc-task-start` kennt drei Modi. Der Plan-Agent empfiehlt den passenden
im `## Handoff`-Abschnitt; der User führt `vc-task-start` damit selbst
außerhalb von Claude aus, bevor `/task-execute` in einer neuen Session
startet.

### Modus 1 — `work` (Standard)

Alle Tasks laufen auf einem gemeinsamen `work`-Branch. Das ist der
Default und reicht für die meisten Solo-Projekte, bei denen Tasks
sequenziell abgearbeitet werden.

```bash
vc-task-start 42
# → wechselt zu 'work' (legt ihn an, falls noch nicht vorhanden)
```

### Modus 2 — `--branch`

Für jeden Task wird ein eigener Branch `task/<id>-<slug>` von `work`
abgezweigt. Sinnvoll, wenn Tasks parallel laufen oder einzeln in
`work` gemergt werden sollen.

```bash
vc-task-start 42 --branch
# → legt 'task/0042-watering-endpoint-hinzufuegen' von 'work' ab
#   und wechselt dorthin
```

Existiert der Branch bereits (z.B. nach einem Abbruch), wird
einfach zu ihm gewechselt, ohne ihn neu anzulegen.

### Modus 3 — `--worktree`

Legt einen Git-Worktree in einem separaten Verzeichnis an. Das
Haupt-Repo bleibt unberührt — beide Tasks sind gleichzeitig in
verschiedenen Terminal-Fenstern bearbeitbar.

```bash
vc-task-start 42 --worktree
# → legt Worktree an unter:
#   ~/develop/<repo>-worktrees/task/0042-watering-endpoint-hinzufuegen
# → Hinweis: cd in dieses Verzeichnis, dann /task-execute 42
```

Der Worktree-Branch wird von `work` abgezweigt (Fallback: `main`,
falls `work` noch nicht existiert).

### Empfehlung: `main` im Haupt-Repo, `work` als Worktree

Egal welches Branch-Modell — es lohnt sich, das Haupt-Repo dauerhaft
auf `main` stehen zu lassen und den Arbeits-Branch in einem separaten
Worktree zu führen. Damit ist `main` jederzeit „sauber und ready":
neue Tasks (`vc-task-new`, `/task-plan`) lassen sich starten, ohne den
laufenden `work`- oder `task/*`-Branch zu unterbrechen.

```bash
# einmalig, neben dem Haupt-Repo:
git worktree add ../<repo>-work work
```

Damit ergibt sich ein einfaches Arbeitsmodell:

- `<repo>/` — Haupt-Repo, immer auf `main`, für `vc-task-new` und Plan-Sessions
- `<repo>-work/` — Worktree mit `work` (oder `task/*`), für Execute-Sessions
- ggf. weitere `task/*`-Worktrees, wenn `--worktree` verwendet wird

Plan-Sessions laufen so im Haupt-Repo, Execute-Sessions im
Worktree — beide Claude-Instanzen können parallel offen bleiben.

## Konventionen

- **Commits:** englisch, Imperativ. Format `<EXTERN>: <Subject> (#<id>)`
  bzw. `<Subject> (#<id>)`. Mehrere Extern-Refs → `Refs:`-Trailer. Kein
  `Co-Authored-By`-Footer, kein Claude-Hinweis.
- **Extern-Refs:** optionales Feld `**Extern:**` im Task/Feature für
  Jira-IDs (`PROJ-123`). Mehrere kommagetrennt. Wird automatisch in
  Commits übernommen.
- **Plattform:** primär macOS (nur dort getestet). Die Scripts vermeiden aber
  GNU-only-Konstrukte; die einzige BSD-Abhängigkeit (`stat`/`date` in
  `vc-plan-context`) ist über eine BSD/GNU-Weiche abgefangen, daher unter Linux
  vermutlich lauffähig — ohne Garantie. Angenommen: `rsync`, Bash 3.2+.
- **Offline-fähig:** keine API-Aufrufe gegen externe Tracker.
