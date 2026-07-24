# verdant-gl — Design-Spezifikation

**Status:** Design abgeschlossen 2026-05-12, Implementierung umgesetzt 2026-05-12.
**Vorlage / Inspiration:** [`verdant-cc`](https://github.com/nilshartmann/verdant-cc) — `verdant-gl` ist eigenständig, kein Fork, kein Subtree.

---

## Kontext

`verdant-gl` ist ein leichtgewichtiger Claude-Code-Workflow für **lokale Projekte ohne externen Tracker** (macOS-only, Solo-Nutzung; Erweiterung auf 2 Personen ohne MR-Zwang denkbar). Er entsteht aus dem `verdant-cc`-Workflow, aber mit anderen Annahmen und deutlich reduzierter Komplexität.

### Wesentliche Unterschiede zu verdant-cc

| Aspekt | verdant-cc | verdant-gl |
|---|---|---|
| Tracker | GitHub Issues (`gh`) | **Lokale Markdown-Dateien**, kein Tracker |
| Hosting | GitHub | beliebig — rein als Code-Host, keine API-Zugriffe |
| MRs/PRs | Pro Task ein PR nach main | **Keine MRs**, Working-Branch-Modell |
| Branches | Pro Task ein Branch + Worktree | **Working-Branch `work`**, Per-Task-Branch nur optional |
| Skill-Anzahl | 14 Skills | **4 Skills + 7 Bash-Scripts** |
| Footprint im Projekt | `.claude/`, `.github/`, `WORKFLOW.md`, `.verdant-cc/` | **`.claude/`, `.verdant-gl/` und `CLAUDE.md`** |
| Sync | Git Subtree + Sync-Script | **rsync von lokalem Master-Repo** |
| Plattform | OS-agnostisch | **Nur macOS** |

### Zielsetzung

1. **Strikte Trennung Plan/Ausführung.** Das ist das eine zentrale Ziel — physisch, durch zwei Dateien pro Task; durch zwei Sessions (Plan-Session + Execute-Session); durch klare Skill-Trennung `/task-plan` vs. `/task-execute`.
2. **Maximale Reduktion.** So wenig Mechanik wie nötig. Lieber von Hand machen als einen Skill dafür.
3. **Minimaler Footprint im Zielprojekt.** Nur `.claude/` (Skills), `.verdant-gl/` (Scripts + Templates) und `CLAUDE.md` — kein Workflow-Wildwuchs in Projekt-Roots.
4. **Offline-fähig.** Kein API-Call gegen einen externen Tracker (gerade bei Hosts hinter VPN ein Vorteil).

---

## Designentscheidungen — Übersicht

| Entscheidung | Wahl | Begründung (kurz) |
|---|---|---|
| Task-Storage | Lokale Markdown-Dateien | VPN-Latenz, leichtgewichtig, kein MR-Workflow |
| Plan-Storage | Separate Datei `*.plan.md` neben Task-Datei | Physische Trennung Plan/Ausführung |
| Stand-Abschnitt | `## Stand` in jeder Plan-Datei, deterministisch vom Skill angelegt | Externalisiertes Gedächtnis für Mehr-Session-Zyklen; Wiedereinstieg ohne Kontext-Rekonstruktion |
| ID-Vergabe | Global eindeutig, 4-stellig zero-padded (`0042`); Counter-Datei `.verdant-gl/task-sequence` | Eindeutig im Commit-Prefix `#42:`, überlebt Umzüge; Counter verhindert Kollisionen bei verzögertem Commit |
| Status-Tracking | Ordner-basiert (`done/` für erledigt) | Keine Frontmatter-Pflege, visuell durch `ls` |
| `ideas/`-Trichter | weg | Solo-Setup, schärfen geht von Hand |
| Features | Optional, als Ordner mit `README.md` + eigenem `tasks/`-Unterordner; Abschluss via `vc-feature-finish` (Ordner nach `docs/features/done/`) | Lockere Klammer, kein eigener Skill — Archiv-Übergang symmetrisch zu `vc-task-finish` |
| Branching | Pro Projekt wählbare Branch-Strategie (`.verdant-gl/templates/config.local.md`): `work` (Default — Working-Branch `work`, Per-Task-Branch/Worktree optional) oder `single` (alles auf dem aktuellen Branch) | `work` reduziert Overhead bei Solo; `single` für Projekte, die nur einen Branch nutzen, ohne Branch-Mechanik |
| Merge nach main | Manuell, kein Skript | Kein MR-Zwang, du entscheidest |
| Skill-Anzahl | 4 Skills | `/task-plan`, `/task-execute`, `/commit`, `/docs-update` |
| Mechanik | 7 Bash-Scripts | `vc-task-new`, `vc-task-list`, `vc-task-start`, `vc-task-finish`, `vc-feature-new`, `vc-feature-finish` (vom User aufgerufen); `vc-plan-context` (skill-intern, von `/task-plan` aufgerufen) |
| Commit-Format | `<EXTERN>: <Subject> (#<id>)` bzw. `<Subject> (#<id>)`; Mehrfach-Refs als `Refs:`-Trailer | Externe Ref (Jira) prominent für Release-Planning, interne ID konsistent am Ende |
| Extern-Tracker-Referenz | Optionales Feld `**Extern:**` im Task/Feature, Jira-Format `[A-Z][A-Z0-9]+-[0-9]+` | Brücke zu Jira ohne API-Call; bewusst freitext und nicht validiert |
| Plattform | primär macOS (nur dort getestet), aber GNU-only-Konstrukte gemieden; BSD-Abhängigkeit in `vc-plan-context` per BSD/GNU-Weiche abgefangen | Vereinfachung ohne Portabilitäts-Garantie/CI |
| Sync | `rsync` aus Master, manuell | Eine Quelle der Wahrheit |
| Override-Mechanismus | `*.local.md` für Templates pro Projekt | Anpassbarkeit ohne Master-Edits |

---

## Topologie

### Master-Repo (`~/develop/verdant-gl/`)

```
verdant-gl/
├─ .claude/
│  ├─ skills/                         ← Skills
│  │  ├─ task-plan/SKILL.md
│  │  ├─ task-execute/SKILL.md
│  │  ├─ commit/SKILL.md
│  │  └─ docs-update/SKILL.md
│  └─ scripts/                        ← Bash-Helper
│     ├─ vc-task-new
│     ├─ vc-task-list
│     ├─ vc-task-start
│     ├─ vc-task-finish
│     ├─ vc-feature-new
│     ├─ vc-feature-finish
│     └─ vc-plan-context        ← skill-intern (von /task-plan genutzt)
├─ templates/
│  ├─ task.md                         ← Task-File-Template
│  ├─ feature-README.md
│  └─ handoff.md                      ← Vorlage für Handoff-Block in Plan-Datei
├─ install.sh                         ← rsync-Sync nach Zielprojekt
└─ README.md
```

### Zielprojekt (nach `install.sh`)

```
echtes-projekt/
├─ .claude/
│  └─ skills/                         ← rsync-Kopie aus Master
├─ .verdant-gl/
│  ├─ scripts/                        ← rsync-Kopie aus Master
│  └─ templates/                      ← rsync-Kopie + lokale Overrides
│     ├─ task.md
│     └─ task.local.md                ← optional, vom Sync ausgenommen
├─ CLAUDE.md                          ← projekt-spezifisch, von Hand gepflegt
└─ docs/
   ├─ tasks/
   │  ├─ 0042-watering-endpoint.md
   │  ├─ 0042-watering-endpoint.plan.md
   │  └─ done/
   │     └─ 0041-cleanup-logging.md
   └─ features/
      ├─ auth-revamp/
      │  ├─ README.md
      │  └─ tasks/
      │     ├─ 0050-add-jwt.md
      │     ├─ 0050-add-jwt.plan.md
      │     └─ done/
      └─ done/                          ← abgeschlossene Features (vc-feature-finish)
         └─ old-onboarding/
```

---

## Skill-Spezifikationen

### `/task-plan <id>`

**Zweck:** Plan-Agent erstellt Implementierungsplan, schreibt `<id>-<slug>.plan.md`.

**Ablauf:**

1. Task-Datei finden (rekursive Suche unter `docs/` nach `<id>-*.md`, nicht in `done/` oder `.plan.md`).
2. Falls `<...>.plan.md` schon existiert: User fragen (überschreiben/anhängen/abbrechen).
3. Kontext sammeln:
   - Task-Datei (Ziel-Beschreibung)
   - Falls Task in Feature-Ordner: `README.md` des Features
   - `CLAUDE.md` des Projekts (Build-Befehle, Konventionen)
   - `.verdant-gl/templates/handoff.md` (Vorlage für Handoff-Block, ggf. `.local.md`-Override)
4. Plan-Agent (`subagent_type: Plan`) briefen: schreib `## Plan` und `## Handoff` in die Datei `docs/.../<id>-<slug>.plan.md`. Bei Branch-Strategie `single` (siehe `config.local.md`) entfallen Branch-Empfehlung und `vc-task-start`-Block im Handoff.
5. Am Ende: kopier-fertigen Block ausgeben für den User — in fester Reihenfolge: zuerst der Rename-Vorschlag, dann `Plan erstellt: …`, dann die nächsten Schritte. `vc-task-start` läuft bewusst außerhalb von Claude (Session wird ohnehin gewechselt) und erscheint **nur bei Strategie `work`**; Flag ergibt sich aus der Branch-Empfehlung. Modell und Effort kommen aus dem Handoff (Beispiel `work`):
   ```
   /rename #42: Plan - Watering-Endpoint hinzufügen

   Plan erstellt: docs/tasks/0042-watering-endpoint.plan.md

   Nächste Schritte (außerhalb dieser Session):
     vc-task-start 42 --branch
     claude --model claude-sonnet-4-6 --effort medium
   Dann in der neuen Session:
     /task-execute 42
   ```
   Bei Strategie `single` fehlt die `vc-task-start`-Zeile.

**Format der `.plan.md`-Datei:**

```markdown
# Plan: <Task-Titel> (#<id>)

## Plan

1. Schritt …
2. Schritt …
…

## Handoff

**Modell:** Sonnet 4.6
**Effort:** medium
**Grund:** Klare Schrittfolge, keine Architektur-Entscheidungen.
**Branch-Empfehlung:** Working-Branch (Default) — oder `--branch` / `--worktree` falls isoliert nötig

**Session starten:**

```
claude --model sonnet-4.6 --effort medium
```

**Prompt für Execute-Session** (wird von `/task-execute` automatisch geladen):

> Du sollst Task #<id> umsetzen. Lies `docs/tasks/<id>-<slug>.md` (Ziel) und `docs/tasks/<id>-<slug>.plan.md` (Plan). Setze die Schritte aus `## Plan` der Reihe nach um. Nach jedem Schritt: <verifikations-befehl laut CLAUDE.md> — und `## Stand` aktualisieren. Wenn alle Schritte abgeschlossen sind, schlage `/commit <id> -m "<subject>"` vor — einmal, am Ende. Wenn du auf Unklarheiten stößt, halte an und frag den User.

## Stand

**Erledigt:** —
**Nächster Schritt:** Schritt 1
**Entscheidungen & Abweichungen:** —
```

### `/task-execute <id>`

**Zweck:** Execute-Session bootstrappen — den Handoff-Prompt aus der `.plan.md`-Datei laden und ausführen.

**Ablauf:**

1. `<id>-<slug>.plan.md` finden und lesen.
2. Bei Branch-Strategie `work`: Branch-Empfehlung aus `## Handoff` extrahieren und mit dem aktuellen Branch/Worktree abgleichen. Bei Abweichung: stoppen und User auf manuelles `vc-task-start <id> [--branch|--worktree]` hinweisen — der Skill ruft das Script bewusst nicht selbst auf, weil der User ohnehin die Session wechselt. Bei Strategie `single` (oder fehlender Branch-Empfehlung) diesen Abgleich überspringen — gearbeitet wird auf dem aktuellen Branch.
3. Den `Prompt für Execute-Session`-Abschnitt aus `## Handoff` extrahieren und als eigene Operating-Anweisung anwenden — d.h. die Session arbeitet ab jetzt nach diesem Prompt.
4. Schritte aus `## Plan` der Reihe nach umsetzen, Verifikation laut CLAUDE.md, Commits via `/commit`.

### `/commit`

**Zweck:** Commit mit Extern-Ref-Prefix und interner ID-Suffix anlegen.

**Ablauf:**

1. `git status`, `git diff` lesen.
2. Aktuellen Branch lesen (`task/<id>-<slug>` oder Working-Branch — beim Working-Branch: aktuelle Task-ID erkennen, z.B. anhand des zuletzt geöffneten Plan-Files oder explizit per Argument).
3. Extern-Refs aus Task-File lesen (Zeile `**Extern:**`, Regex `[A-Z][A-Z0-9]+-[0-9]+`).
4. Subject formulieren: englisch, Imperativ.
   - Mit Extern-Ref: `<EXTERN>: <Subject> (#<id>)`
   - Ohne: `<Subject> (#<id>)`
   - Ohne Task-Kontext: `<Subject>`
5. Bei mehreren Extern-Refs: erster ins Subject, restliche als `Refs:`-Trailer im Body.
6. Sensitive Pfade ausschließen (`.env*`, `*credentials*`, `*.pem`, `*.key`, `*.p12`, `*.local.json`, `*.token`).
7. Staged + Unstaged anzeigen, User bestätigen, dann committen.
8. Kein `Co-Authored-By` / kein Claude-Hinweis (Konvention).

**Optionales `-m <subject>`:** für den Aufruf aus `task-execute`, wo das Subject bereits feststeht. Dann wird das Subject nicht erneut aus dem Diff abgeleitet, und **alle** offenen Änderungen landen in einem Commit, statt nur staged. Sprache (laut `commit.local.md`), Format-Zusammenbau (Prefix/Suffix, Extern-Ref) und Sensible-Pfade-Check bleiben im Skill — bewusst nicht in den Aufrufer verlagert, damit Sprach-/Format-Garantie und `.env`-Schutz zentral bleiben. Die ID gibt `task-execute` explizit als erstes Argument mit (`/commit <id> -m …`), damit das Suffix `(#<id>)` nicht von der „genau eine offene `.plan.md`"-Heuristik abhängt.

### `/docs-update`

**Zweck:** Doku-Drift erkennen (CLAUDE.md, README im Repo).

Im Wesentlichen wie heutiger verdant-cc-Skill, leicht angepasst: gleicht Branch-Diff (Working-Branch vs. `main` oder explizit `origin/main..HEAD`) gegen CLAUDE.md/README.md ab und schlägt konkrete Edits vor.

---

## Bash-Script-Spezifikationen

Alle Scripts in `.verdant-gl/scripts/` (im Zielprojekt), ausführbar (`chmod +x`), Shebang `#!/usr/bin/env bash`, `set -euo pipefail`.

### `vc-task-new "<titel>" [--feature <name>]`

**Funktion:**
1. Nächste freie ID finden: Maximum aus (a) höchster vorhandener ID unter `docs/**/*.md` und (b) Counter-Datei `.verdant-gl/task-sequence` + 1, 4-stellig zero-padded. Counter-Datei wird bei jedem Aufruf aktualisiert und verhindert Kollisionen, wenn die Task-Datei nicht sofort committed wird.
2. Extern-Refs aus Titel-Prefix extrahieren: matched `^<JIRA>(, <JIRA>)*:\s*` (Format `[A-Z][A-Z0-9]+-[0-9]+`). Refs landen ins `**Extern:**`-Feld, Prefix wird vom Titel gestrippt. Slug wird aus dem **vollen** Titel gebildet — Jira-ID bleibt so im Dateinamen erhalten.
3. Slug aus Titel: lowercase, Sonderzeichen → `-`, Mehrfach-`-` zusammenziehen.
4. Ziel-Verzeichnis:
   - Ohne `--feature`: `docs/tasks/`
   - Mit `--feature <name>`: `docs/features/<name>/tasks/` (Verzeichnis muss existieren, sonst Abbruch mit Hinweis auf `vc-feature-new`).
5. Datei aus `.verdant-gl/templates/task.md` (oder `.local.md`-Override) anlegen, Platzhalter ersetzen (`{{id}}`, `{{slug}}`, `{{title}}` = gestrippter Titel, `{{extern}}` = Refs, `{{date}}`).
6. Pfad der angelegten Datei ausgeben.

### `vc-task-list`

**Funktion:**
1. Alle `*.md`-Files unter `docs/tasks/` und `docs/features/*/tasks/` finden (nicht in `done/`, nicht `*.plan.md`).
2. Pro Eintrag formatiert ausgeben: ID, Titel (aus erster `# …`-Zeile oder Frontmatter), Pfad, Feature (falls), Plan-vorhanden-Indikator (✓ wenn `.plan.md` existiert).
3. Sortierung: nach ID aufsteigend.

### `vc-task-start <id> [--branch|--worktree]`

**Funktion:**
1. Task-Datei zur ID finden.
2. Ohne Flag: Branch-Strategie aus `.verdant-gl/templates/config.local.md` (Zeile `Branch-Strategie:`) lesen. Bei `single`: kein Branch-Wechsel — aktuellen Branch anzeigen und auf `/task-execute <id>` verweisen. Bei `work` (Default): `git switch work` (Branch `work` von `main` erstellen falls noch nicht da).
3. Mit `--branch`: `git switch -c task/<id>-<slug>` (oder `git switch` falls schon existiert), abgezweigt von `work`. Überschreibt die Strategie.
4. Mit `--worktree`: `git worktree add ../<reponame>-worktrees/task/<id>-<slug> task/<id>-<slug>` (Branch wird mit angelegt). Überschreibt die Strategie.
5. Kopier-fertige nächste Schritte ausgeben (z.B. `cd ...`, `/task-execute <id>`).

### `vc-task-finish <id>`

**Funktion:**
1. Task-Datei und `.plan.md` zur ID finden.
2. Prüfen: alles committet? (`git status --porcelain`); sonst Abbruch.
3. `mv` Task-Datei + `.plan.md` in die `done/`-Schwester des Quell-Ordners (sowohl bei Solo `docs/tasks/done/` als auch bei Feature `docs/features/<name>/tasks/done/`).
4. Commit `<EXTERN>: archive task (#<id>)` bzw. `archive task (#<id>)` (je nach Extern-Feld im Task) auf aktuellem Branch. Mehrere Extern-Refs → `Refs:`-Trailer.
5. **Kein** automatischer Merge nach main — User macht das selbst, wenn `work` reif ist.

### `vc-feature-new "<name>"`

**Funktion:**
1. Extern-Refs aus Name-Prefix extrahieren (analog vc-task-new). Refs ins `**Extern:**`-Feld, Name gestrippt.
2. Slug aus dem **vollen** Name (Jira-ID bleibt im Verzeichnisnamen).
3. `docs/features/<slug>/` anlegen mit `tasks/` und `tasks/done/`.
4. `README.md` aus Template kopieren, Platzhalter ersetzen (`{{name}}` = gestrippter Name, `{{slug}}`, `{{extern}}`, `{{date}}`).
5. Pfad ausgeben.

Der Slug `done` wird abgewiesen — er ist als Archivordner reserviert (siehe `vc-feature-finish`).

### `vc-feature-finish [--allow-open-tasks] [--amend] <feature>`

Pendant zu `vc-task-finish` auf Feature-Ebene — stellt die Symmetrie
„anlegen/abschließen" her, die bei Features vorher fehlte (`vc-feature-new`
existierte, ein Abschluss nicht). Kein Skill: bleibt im Rahmen der
„4 Skills"-Reduktion, gehört als reine Mechanik zu den Scripts (analog dazu,
dass `vc-feature-new` trotz weggelassener Feature-*Skills* ein Script ist).

`<feature>` ist der Feature-Slug oder ein Pfad auf den Feature-Ordner
(trailing Slash und `docs/features/`-Prefix werden gestrippt, Basename genommen).

**Funktion:**
1. Repo-Root cwd-unabhängig auflösen (Walk-up nach `.verdant-gl/workflow.md`,
   nicht `git rev-parse`), Slug ableiten, Feature-Ordner-Existenz prüfen. Ziel
   `docs/features/done/<slug>/` darf noch nicht existieren.
2. Uncommittete Änderungen prüfen (`git status --porcelain`, untracked ignoriert);
   sonst Abbruch — wie `vc-task-finish`.
3. Offene Tasks ermitteln: `*.md` direkt unter `tasks/` (nicht `tasks/done/`,
   nicht `*.plan.md`). Gibt es welche und **kein** `--allow-open-tasks`: Abbruch
   mit Auflistung. Mit `--allow-open-tasks`: Hinweis + Weitermachen; die offenen
   Tasks wandern **unverändert** (bleiben in `tasks/`) mit dem Ordner nach `done/`
   — bewusst, als Doku-Spur für Tasks, die nie umgesetzt wurden (z.B. anderweitig
   erledigt).
4. Extern-Refs aus der Feature-`README.md` ziehen (`**Extern:**`, Jira-Format) —
   **vor** dem `mv`.
5. Ganzen Ordner `docs/features/<slug>/` → `docs/features/done/<slug>/` verschieben.
6. Archiv-Commit: `<EXTERN>: archive feature (<slug>)` bzw. `archive feature (<slug>)`,
   Mehrfach-Refs als `Refs:`-Trailer. Da Features **keine numerische ID** haben,
   steht bewusst der `<slug>` im Subject statt `(#<id>)`. `--amend` hängt an den
   letzten Commit an (ohne Nachfrage), sonst interaktive Abfrage wie
   `vc-task-finish`; EOF/kein TTY wird wie „neuer Commit" behandelt, damit nach
   dem `mv` unter `set -e` nichts uncommittet zurückbleibt.
7. **Kein** Auto-Merge nach main.

Kollidiert nicht mit `vc-task-list`: dessen Glob `docs/features/*/tasks/` trifft
`docs/features/done/<slug>/tasks/` nicht, archivierte Features verschwinden also
aus der Liste.

### `vc-plan-context <id>` *(skill-intern — von `/task-plan` aufgerufen, nicht vom User)*

**Zweck:** Bündelt die Datei-Suchen, die `/task-plan` sonst per `find`
(inkl. `find … -exec` für mtime-Sortierung) selbst absetzen müsste, in
**einem** statisch analysierbaren Aufruf. `/task-plan` ruft es über den literalen
relativen Pfad `.verdant-gl/scripts/vc-plan-context <id>` auf (PATH-unabhängig,
da Claudes Session-Shell kein Shell-Profil lädt), per
`Bash(.verdant-gl/scripts/vc-plan-context*)` in `settings.json` pauschal erlaubt
— damit entfallen die Rückfragen, die der `auto` Permission-Mode bei `-exec`
sonst erzwingt (siehe „Permission-Reibung in `/task-plan`"). Read-only, keine
Tracker-API.

**Funktion:**
1. ID mit Basis 10 (`10#`, sonst Oktal-Falle bei führender Null) auf 4 Stellen
   padden. `REPO_ROOT` ausgeben (Pfade darunter sind repo-relativ).
2. Offene Task-Datei finden (`<id>-*.md`, ohne `done/`, ohne `*.plan.md`):
   `TASK_STATUS: ok|not-found|multiple` + `TASK_PATH:`.
3. `FEATURE_NAME:` aus dem Pfad (`docs/features/<name>/tasks/`), sonst leer.
4. Sektion `=== REFERENCED TASKS ===`: `#<n>`-Muster aus dem Task-Text ziehen
   (eigene ID raus), jede Referenz zu einem Pfad auflösen (inkl. `done/`) oder
   `(not-found)`.
5. Sektion `=== PLAN CANDIDATES ===`: `*.plan.md` sammeln (aktueller Task raus),
   mtime-absteigend sortiert, gruppiert in `FEATURE` (alle Feature-Pläne, kein
   Limit) und `REPO` (übrige; bis 15 → alle, mehr → 7 neueste, `REPO_LIMIT:`
   zeigt die Kürzung).

Die interaktive Plan-Auswahl bleibt im Skill — das Script liefert nur die
Kandidaten.

---

## Template-Spezifikationen

### `templates/task.md`

```markdown
# {{title}}

**ID:** #{{id}}
**Extern:** {{extern}}
**Angelegt:** {{date}}

## Ziel

_Was soll erreicht werden? 2–4 Sätze._

## Kontext / Hintergrund

_Optional: warum, woraus folgt das, was sind die Randbedingungen?_

## Akzeptanzkriterien

- [ ] …
- [ ] …
```

### `templates/feature-README.md`

```markdown
# Feature: {{name}}

**Extern:** {{extern}}
**Angelegt:** {{date}}

## Ziel

_Was soll das Feature erreichen?_

## Hintergrund / Motivation

_Optional._

## Tasks

(automatisch via `vc-task-list` einsehbar — keine manuelle Liste pflegen)
```

### `templates/handoff.md`

Vorlage, die `/task-plan` für den `## Handoff`-Abschnitt nutzt. Repo-spezifische Anpassungen möglich via `handoff.local.md`.

```markdown
## Handoff

**Modell:** {{model}}
**Effort:** {{effort}}
**Grund:** {{rationale}}
**Branch-Empfehlung:** {{branch_recommendation}}

**Arbeitsumgebung vorbereiten** (außerhalb von Claude):

```
{{vc_task_start_command}}
```

**Session starten:**

```
{{claude_command}}
```

> `{{claude_command}}` ist die vollständige Kommandozeile, vom Plan-Agent komponiert aus den oben gewählten Werten — z.B. `claude --model sonnet-4.6 --effort medium`. Modell *und* Effort müssen immer enthalten sein.

(dann in der neuen Session): `/task-execute {{id}}`

**Prompt für Execute-Session:**

> Du sollst Task #{{id}} umsetzen. Lies `{{task_path}}` (Ziel) und `{{plan_path}}` (Plan). Setze die Schritte aus `## Plan` der Reihe nach um. Nach jedem Schritt: {{verification_command}}. Commit nach jedem logischen Schritt mit `/commit`. Wenn du auf Unklarheiten stößt, halte an und frag den User.
> 
> {{task_specific_hints}}
```

### `templates/commit.local.md.example`

Beispiel-Konfiguration für `/commit`. Mitgeliefert (synct, da nicht auf
`.local.md` endend); der Nutzer kopiert sie zu `commit.local.md`, das
vom Sync ausgenommen ist und allein vom Skill gelesen wird. Steuert
Commit-Sprache (Default Englisch) und optional Single-Line-only. Bewusst
Freitext statt Key-Value-Format — kein zusätzlicher Parser, konsistent
mit `planning-hints.local.md`.

### `templates/config.local.md.example`

Beispiel-Konfiguration für die **Branch-Strategie**. Mitgeliefert (synct,
da nicht auf `.local.md` endend); der Nutzer kopiert sie zu
`config.local.md`, das vom Sync ausgenommen ist. Anders als
`commit.local.md` wird sie von **drei** Stellen gelesen: dem Bash-Script
`vc-task-start` sowie den Skills `/task-plan` und `/task-execute`. Weil
Bash mitliest, ist hier **eine Key-Value-Zeile** (`Branch-Strategie:
single|work`) der operative Teil — bewusste Abweichung vom reinen
Freitext bei `commit.local.md`, damit `vc-task-start` ohne fragilen
Prosa-Match parsen kann. Default ohne Datei/Schlüssel: `work`
(abwärtskompatibel).

### `templates/planning-hints.local.md.example`

Beispiel für projektspezifische Planungshinweise an den Plan-Agenten.
Mitgeliefert (synct, da nicht auf `.local.md` endend); der Nutzer kopiert
sie zu `planning-hints.local.md`, das vom Sync ausgenommen ist und allein
von `/task-plan` gelesen wird (Schritt 4 und 4b, Vorrang vor generischen
Planungsdefaults). Reiner Freitext — kein Parser, der Inhalt geht
unverändert ins Agent-Briefing. Beschreibt die Hinweise optional eine
Klärungsphase, führt `/task-plan` sie vor dem Plan-Agenten interaktiv
durch.

---

## Sync-Mechanik

### `install.sh` (im Master-Repo)

```bash
#!/usr/bin/env bash
set -euo pipefail
# Wird im Zielprojekt-Root aufgerufen: ~/develop/verdant-gl/install.sh

SRC="$(cd "$(dirname "$0")" && pwd)"
DEST="$(pwd)"

if [[ ! -d "$DEST/.git" ]]; then
  echo "Fehler: kein Git-Repo im aktuellen Verzeichnis." >&2
  exit 1
fi

mkdir -p "$DEST/.claude/skills" "$DEST/.verdant-gl/scripts" "$DEST/.verdant-gl/templates"

# Pro verdant-gl-Skill syncen, damit projekt-eigene Skills im Ziel
# nicht durch --delete gelöscht werden.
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

chmod +x "$DEST/.verdant-gl/scripts/"vc-*

echo "verdant-gl synced. Optional: PATH=\$PATH:./.verdant-gl/scripts hinzufügen."
```

Manueller Aufruf:
```bash
cd ~/projekte/echtes-projekt
~/develop/verdant-gl/install.sh
```

`docs/tasks/` und `docs/features/` werden vom Sync **nicht** angefasst — die sind Projekt-Inhalt.

---

## Modellkatalog

Modell-IDs, Kosten und die Auswahl-Heuristik für `/task-plan` liegen zentral in
`models.md` (Master-Repo-Root; via `install.sh` nach `.verdant-gl/models.md`
verteilt) — die **einzige Quelle der Wahrheit** dafür. `README.md`, `CLAUDE.md`,
der `task-plan`-Skill und die Handoff-Vorlage verweisen darauf, statt IDs zu
enumerieren; das verhindert das Auseinanderdriften, das vorher zwischen diesen
Stellen entstand (drei verschiedene Opus-/Sonnet-IDs in verschiedenen Dateien).

**Manuell gepflegt.** Automatische Ermittlung der von Claude Code unterstützten
Modelle scheidet aus — keine stabile Quelle im Skill, und das Projekt macht
bewusst keine API-Calls. Der Katalog ist kurz (wenige Modelle); Pflege ist ein
Zweizeiler pro neuem Modell.

**Kosten folgen nicht der Fähigkeits-Klasse.** Die Heuristik liest konkrete
Output-Kosten aus der Tabelle, statt Kosten an den Tier zu koppeln (z. B. ist
Sonnet 5 per Token günstiger als Opus 4.8). Der `task-plan`-Skill bekommt den
Katalog in Schritt 5 ins Plan-Agent-Briefing eingebettet und wählt daraus.

**Bewusst geändert — auto-Mode-Warnung entfernt:** Früher warnte `/task-plan`
bei einer Haiku-Empfehlung, dass `claude-haiku-4-5` den `auto` Permission-Mode
nicht unterstützt und die Execute-Session dann wieder Permission-Prompts zeigt.
Diese Warnung ist entfernt: gearbeitet wird faktisch in Sandboxes, wo
Permission-Prompts ohnehin nicht feuern — die Warnung war damit gegenstandslos.
(Der separate Bash-Analyzer-Hinweis zum `auto`-Mode bei komplexen Bash-Aufrufen
ist ein anderes Thema, davon unberührt und bleibt.)

---

## Permission-Reibung in `/task-plan`

`/task-plan` setzte zur Kontext-Beschaffung selbst `find`-Befehle ab: Task-Datei
finden, referenzierte Tasks auflösen, verwandte Pläne nach Änderungsdatum
sortieren. Letzteres lief auf `find … -exec ls -lt {} +` hinaus — und das `-exec`
kann Claude Codes statischer Bash-Analyzer nicht verifizieren, also Rückfrage in
**jeder** Plan-Session, auch im `auto` Mode (eine `Bash(find:*)`-Regel deckt
`-exec` nicht ab). Anders als beim Plan-Agenten (nächster Abschnitt) sind das
**fixe, mechanische** Aufrufe des Skills, keine freie Exploration.

**Entscheidung:** Diese Suchen wandern in ein dediziertes Script
`vc-plan-context <id>` (skill-intern), das `/task-plan` über seinen **literalen
relativen Pfad ab Repo-Root** aufruft — `.verdant-gl/scripts/vc-plan-context
<id>` — und per `Bash(.verdant-gl/scripts/vc-plan-context*)` in `settings.json`
pauschal erlaubt ist. Konsumiert wird die sektionierte Ausgabe (Task-Pfad,
`FEATURE_NAME`, referenzierte Tasks, Plan-Kandidaten); kein `find` mehr im Skill.

**Warum relativer Pfad statt Bare-Name?** Die fünf bestehenden `vc-*`-Scripts
ruft der **User** im Terminal auf (PATH via Shell-Profil gesetzt) — ihre
`Bash(vc-task-*)`-Regeln bauen auf den PATH. `vc-plan-context` ruft dagegen
**Claude selbst** in der Session-Shell auf, und die lädt das Shell-Profil
**nicht** — der Bare-Name wäre dort oft `command not found`. Ein
`$(git rev-parse …)` an der Programm-Stelle scheidet ebenfalls aus: eine
Command-Substitution im `argv[0]` wird vom statischen Analyzer als
„runtime-determined" hart abgefragt. Der literale relative Pfad ist
PATH-unabhängig, statisch analysierbar und per Prefix-Glob sauber allowlistbar;
die `/task-plan`-Session läuft im Repo-Root, wo er auflöst.

**Begründung:** Ein Allow-Prefix auf einen festen, literalen Pfad ist zuverlässig
analysierbar — im Gegensatz zu beliebigen `find`-Varianten. Damit läuft die
Plan-Session prompt-frei, ohne ein breites (und riskanteres) `Bash(find:*)` zu
öffnen. Abgegrenzt vom read-only-Bash-Hook (siehe „Bewusst weggelassen"): der
zielt auf beliebige lesende Befehle und ist projektspezifisch; `vc-plan-context`
kapselt nur die fixen Suchen dieses einen Skills und gehört deshalb mitgeliefert.

---

## Permission-Reibung in `/commit` (Compound-Befehle)

`/commit` fragte beim Ermitteln des Stands zurück, obwohl die einzelnen
Git-Befehle (`git status`, `git diff`, …) längst in der Allow-Liste stehen.
Ursache war eine **zusammengesetzte** Bash-Zeile: Claude packte `git status
--porcelain` mit dem optionalen Lesen von `commit.local.md` in einen Befehl —
`git status --porcelain && cat …/commit.local.md 2>/dev/null || echo "(keine …)"`.
Claude Code zerlegt einen Befehl an `&&`, `||`, `;`, `|` und prüft **jedes**
Segment einzeln gegen die Allow-Regeln; das `echo`-Fallback-Segment hatte keine
Regel → Rückfrage für die ganze Zeile. (Redirects wie `2>/dev/null` brechen das
Matching dagegen nicht.)

**Entscheidung — zwei Ebenen:**
1. **Skill-seitig (durable):** `/commit` bekommt eine Sektion
   „Permission-schonend arbeiten" — keine Compound-Bash-Zeilen für die
   Discovery, optionale Dateien (`commit.local.md`, Task-Datei, Plan-Suche) über
   die `Read`/`Glob`-Tools statt `cat`/`grep`/`find`, Git-Status/-Diff je als
   eigenständiger Befehl. Tools prompten nie; die Auswertung (Extern-Regex,
   `done/`-Filter) passiert im Modell.
2. **Settings-seitig (Insurance):** `Bash(echo *)` und `Bash(grep *)` in die
   Allow-Liste — beide read-only. Damit bleibt auch eine versehentlich gebaute
   Compound-Zeile mit `echo`/`grep`-Segment prompt-frei.

**Begründung:** Die Skill-Anweisung adressiert die Wurzel (Compounds gar nicht
erst bauen), die zwei Allow-Regeln fangen den Rest ab, ohne die Liste nennenswert
zu öffnen. Anders als bei `/task-plan` braucht `/commit` **kein** Helper-Script:
die Discovery besteht aus erlaubten Einzel-Git-Befehlen plus Tool-Lookups, nicht
aus nicht-analysierbaren `find`-Konstrukten.

---

## Explorationsstil des Plan-Agenten

Der Plan-Agent erkundet die Codebase, bevor er den Plan schreibt. `find … -exec`,
`for`-Schleifen über `$(...)` und verschachtelte Command-Substitution kann Claude
Codes statischer Bash-Analyzer nicht verifizieren — solche Befehle erzeugen auch
im `auto` Permission-Mode harte Rückfragen (der statische Analyzer ist dem
Classifier vorgeschaltet, eine Allow-Prefix-Regel wie `Bash(find:*)` deckt
`-exec` nicht ab). Das bremst gerade die Planungsphase mit ihren vielen
Explorations-Aufrufen.

**Entscheidung:** Das Plan-Agent-Briefing in `/task-plan` weist den Agenten an,
für Exploration die strukturierten Tools (`Glob`/`Grep`/`Read`) bzw. die in der
Projekt-`CLAUDE.md` vorgesehenen MCP-Navigations-Tools zu bevorzugen und Bash nur
für nicht abgedeckte Fälle zu nutzen — dann ohne die nicht analysierbaren
Konstrukte. Bewusst eine **starke Vorgabe, kein hartes Verbot**: ein absolutes
Bash-Verbot ließe sich beim eingebauten Plan-Agenten nicht zuverlässig
durchsetzen und manche Exploration braucht Bash. Ziel ist die Reduktion der
Rückfragen, nicht deren vollständige Eliminierung.

**Begründung:** Reibungsärmere Planungsphase, ohne den Plan-Agenten umzubauen.
Orthogonal dazu kann ein Zielprojekt einen read-only PreToolUse-Hook einsetzen,
der nachweislich lesende Bash-Befehle automatisch erlaubt — das ist
projektspezifisch und wird hier bewusst nicht mitgeliefert (siehe „Bewusst
weggelassen").

---

## Stand-Abschnitt als Session-Checkpoint

~65–70 % der Session-Kosten entstehen durch den Konversationsverlauf selbst;
Verlaufskosten wachsen näherungsweise quadratisch mit der Sessionlänge. Früh
gelesene Dateien (insbesondere die Plan-Datei) werden in jeder Execute-Session
vielfach wiedergelesen. Weiche Prosa-Anweisungen am Session-Ende werden
erfahrungsgemäß übergangen.

**Entscheidung — drei Bausteine:**

1. **`## Stand` deterministisch vom Skill, nicht vom Plan-Agenten.** Das
   Briefing bleibt unverändert; `/task-plan` hängt den Boilerplate nach dem
   Write fest an. Kein Interpretationsspielraum, kein Vergessen.

2. **Checkpoint-Verhalten in `/task-execute`.** Stand nach jedem Schritt per
   Edit aktualisieren; nach Abschnittsgrenzen bei bereits langer Session aktiv
   Commit + Session-Wechsel vorschlagen — Wiedereinstieg via `/task-execute
   <id>`.

3. **Nacharbeits-Modus statt fünftem Skill.** Ist der Stand vollständig oder
   der Plan in `done/`, bricht `/task-execute` nicht ab, sondern fragt nach
   Nacharbeit. Eigener Skill wäre Overhead; Task, Plan und Stand sind zu diesem
   Zeitpunkt ohnehin bereits geladen.

---

## Repo-Root-Auflösung (cwd-Unabhängigkeit)

Alle `vc-*`-Skripte und die Skills müssen ihren Repo-Root **cwd-unabhängig**
und **robust gegen verschachtelte innere Git-Repos** bestimmen. Früher wurde
dafür durchgängig `git rev-parse --show-toplevel` genutzt — das ist der Fehler:
Enthält der verdant-gl-Workspace ein inneres Git-Repo (eigenes `.git`, per
`.gitignore` ausgeblendet) und driftet das cwd der Session dorthin, liefert
`--show-toplevel` den **inneren** Root. Task-/Feature-/Plan-Dateien landeten
dann im inneren Repo oder wurden nicht gefunden.

**Auflösungsreihenfolge (Skripte):**
1. `VERDANT_GL_ROOT` (falls gesetzt) — expliziter Override, wird validiert.
2. **Walk-up ab cwd** nach dem Anker `.verdant-gl/workflow.md` (dem einzigen
   Artefakt, das jeder Install committet und das im inneren Repo fehlt).
3. Sonst **harter Abbruch** — kein „irgendein Git-Repo"-Fallback. Ein cwd
   außerhalb jedes Workspace ist ein Fehler und soll laut scheitern, nicht
   still auf dem falschen Repo arbeiten.

Warum Walk-up statt Skript-Anker (`$SCRIPT_DIR/../..`): Der Anker wäre für den
Nested-Fall korrekt, **bricht aber das Worktree-Modell**. Ein Worktree ist ein
vollständiger Checkout mit **eigener** committeter `.verdant-gl/`-Kopie; ein
per PATH aufgerufenes Skript liegt physisch im Haupt-Repo, sein Anker zeigte
also aufs Haupt-Repo statt auf den Worktree. Der Walk-up ab cwd trifft dagegen
in **beiden** Fällen richtig: Nested → äußerer Workspace (innerer hat keinen
Anker), Worktree → Worktree-Root (eigener Anker). In flachen Repos ist er
verhaltensgleich zu `--show-toplevel`.

Zusätzlich nutzt `vc-task-start` für **alle** Git-Mutationen `git -C
"$REPO_ROOT"` statt cwd-implizit, damit Branch-/Worktree-Operationen am
aufgelösten Root ansetzen (`vc-task-finish` tat das bereits).

**Skills:** `/task-plan` ermittelt den Root im Regelfall gar nicht selbst,
sondern übernimmt den von `vc-plan-context` ausgegebenen `REPO_ROOT`; nur der
Ausnahme-Fallback (relativer Script-Pfad zeigt ins Leere) nutzt denselben
Walk-up. `/task-execute` findet die Plan-Datei über das **Glob-Tool** (am
Workspace-Root verankert, cwd-unabhängig, kein `find docs`) und leitet
`<projekt-root>` aus dem absoluten `PLAN_PATH` ab (Anteil vor `/docs/`).
`/commit` und `/docs-update` tragen den Bug nicht: ihre Datei-Discovery läuft
ohnehin über die am Workspace-Root verankerten `Glob`/`Read`-Tools und ohne
`--show-toplevel`.

---

## Bewusst weggelassen

- API-Aufrufe gegen Tracker (`gh`, `glab` o.ä.) — alles lokal
- Sub-Issues / Feature-Hierarchie via API — nur Ordner-Konvention
- Status-Labels / Frontmatter — Ordner-Bewegung als einziger State
- Triage-Trichter (`/idea`, `/task-clarify`)
- Feature-Skills (`/feature-new`, `/feature-plan`, `/feature-close`, `/feature-next`)
- `/task-next` als Skill — reines `vc-task-list` reicht
- `/gh-setup` — kein Tracker-Setup nötig
- `/rebase-main` — Working-Branch braucht keine Rebase-Mechanik
- `/worktree-cleanup` — Worktrees sind opt-in, Cleanup von Hand
- `/intellij`, `/claude-here` — IDE-Integration weg
- Priority-/Komponente-/Art-Label
- Subtree-Einbindung, Issue-Templates, GitHub-Actions-Files
- Dashboard-Anbindung
- Multi-Plattform als Garantie/CI (Entwicklung + Tests laufen nur auf macOS).
  Faktisch sind die Scripts aber weitgehend portabel: sie vermeiden GNU-only-
  Konstrukte, und die einzige echte BSD-Abhängigkeit (`stat`/`date` in
  `vc-plan-context`) ist über eine BSD/GNU-Weiche abgefangen. Linux dürfte
  laufen — nur ohne Zusage.
- Co-Authored-By / Claude-Hinweis in Commits
- Read-only-Bash-Hook zur Permission-Prompt-Reduktion — projektspezifisch, gehört ins Zielprojekt (siehe „Explorationsstil des Plan-Agenten")

---

## Implementierungs-Reihenfolge (Vorschlag)

**Aufgeteilt auf zwei Sessions** (siehe Handoff unten):

**Session 1 — Bash & Templates:**
1. **Master-Repo anlegen** (`~/develop/verdant-gl/`, `git init`, `.gitignore`).
2. **Bash-Scripts schreiben** (zuerst `vc-task-new` und `vc-task-list` — testbar gegen ein Beispiel-Projekt, das nebenher aufgesetzt wird).
3. **Templates schreiben** (`task.md`, `feature-README.md`, `handoff.md`).
4. **`install.sh` schreiben** und gegen ein leeres Test-Projekt durchspielen.
5. **`vc-task-start`, `vc-task-finish`, `vc-feature-new` schreiben** — git-Mechanik testen.
6. **Stand committen** und Session abschließen.

**Session 2 — Skills + End-to-End:**

7. **Skills schreiben:** `/commit` (einfachster), dann `/docs-update`, dann `/task-plan` (komplexester), dann `/task-execute` (dünner Wrapper).
8. **End-to-End-Durchlauf:** in einem echten Test-Projekt: `vc-task-new` → `/task-plan` → neue Session → `/task-execute` → `/commit` → `vc-task-finish`.
9. **README.md** im Master-Repo schreiben — kurz: was es ist, wie man's installiert, kompletter Workflow-Durchlauf.

---

## Handoff — zwei Sessions

Die Implementierung wird auf **zwei Sessions** verteilt. Natürlicher Bruch nach Bash/Templates: die Scripts sind dann isoliert testbar, bevor sich die Skills darauf beziehen. Modell-Wechsel zahlt sich ebenfalls aus — Mechanik mit Sonnet, Skill-Prompts mit Opus.

---

### Session 1 — Bash-Scripts, Templates, Installer

**Modell:** Sonnet 4.6
**Effort:** medium
**Grund:** Mechanisches Schreiben nach klarer Spec. Bash-Scripts brauchen Sorgfalt bei Edge-Cases (Pfade mit Spaces, fehlende Verzeichnisse, ID-Parsing) — wenn du dort an Grenzen stößt, punktuell mit `/model opus-4.7` hochschalten. Keine Architektur-Fragen offen.

**Session starten:**

```
claude --model sonnet-4.6 --effort medium
```

**Prompt für Session 1:** liegt copy-paste-fertig in [`verdant-gl-session1-prompt.md`](./verdant-gl-session1-prompt.md) (selbes Verzeichnis).

**Vor Session-Ende:**
- Stand committen
- Übergabe-Notiz (was lief, was nicht) speichern — z.B. ans Ende der Spec-Datei anhängen oder als eigene Datei `~/develop/verdant-gl/SESSION1-NOTES.md`
- Session schließen

---

### Session 2 — Skills, End-to-End-Test, README

**Modell:** Opus 4.7
**Effort:** medium
**Grund:** Skill-Prompts (besonders `/task-plan` mit Plan-Agent-Briefing und `/task-execute` mit Handoff-Extraktion) profitieren von Sprach- und Struktur-Qualität. Beim End-to-End-Test deckst du Design-Lücken auf, die Urteilskraft brauchen.

**Session starten:**

```
claude --model opus-4.7 --effort medium
```

**Prompt für Session 2:** liegt copy-paste-fertig in [`verdant-gl-session2-prompt.md`](./verdant-gl-session2-prompt.md) (selbes Verzeichnis).
