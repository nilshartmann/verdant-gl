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

Synchronisiert `.claude/commands/`, `.verdant-gl/scripts/` und
`.verdant-gl/templates/` ins Zielprojekt. Vor dem Sync wird gefragt
(`--yes` zum Überspringen). `*.local.md`-Templates im Ziel bleiben
unverändert.

Optional in `~/.zshrc` oder `.envrc`:

```bash
export PATH="$PATH:./.verdant-gl/scripts"
```

## Footprint im Zielprojekt

```
projekt/
├─ .claude/
│  └─ commands/         ← Skills (rsync)
├─ .verdant-gl/
│  ├─ scripts/          ← vc-* Bash-Helper (rsync)
│  └─ templates/        ← Templates + lokale *.local.md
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

Neuen Task mit Titel anlegen, optional unter einem Feature-Ordner.

```bash
.verdant-gl/scripts/vc-task-new "Watering-Endpoint hinzufügen"
# → docs/tasks/0042-watering-endpoint-hinzufuegen.md
```

### Schritt 2 — Task beschreiben

Task-Body von Hand ausfüllen: Ziel und Akzeptanzkriterien.

### Schritt 3 — Plan-Session

Claude (typisch Opus) erstellt den Implementierungsplan. Der
Plan-Agent schreibt `docs/tasks/0042-…plan.md` mit `## Plan` und
`## Handoff`. Im Handoff steht das empfohlene Modell für die
Execute-Session.

```bash
claude --model claude-opus-4-7 --effort medium
> /task-plan 42
```

### Schritt 4 — Execute-Session

In einer neuen Claude-Instanz, gemäß Handoff-Empfehlung. Der Skill
ruft `vc-task-start` mit der passenden Branch-Option und arbeitet
die Schritte aus `## Plan` ab.

```bash
claude --model claude-sonnet-4-6 --effort medium
> /task-execute 42
```

### Schritt 5 — Committen

Erstellt einen Commit mit dem Prefix `#<id>:`.

```bash
> /commit
# → "#42: Add watering endpoint"
```

### Schritt 6 — Doku-Drift prüfen (optional)

Erkennt Abweichungen zwischen Dokumentation und den Branch-Änderungen
und schlägt konkrete Edits vor.

```bash
> /docs-update
```

### Schritt 7 — Task abschließen

Verschiebt `.md` + `.plan.md` nach `done/` und macht einen
Archiv-Commit. Kein automatischer Merge nach main.

```bash
.verdant-gl/scripts/vc-task-finish 42
```

## Komponenten

### Skills (`.claude/commands/`)

| Skill | Zweck |
|---|---|
| `/task-plan <id>` | Plan-Agent erstellt Implementierungsplan, schreibt `<id>-<slug>.plan.md` |
| `/task-execute <id>` | Lädt Plan, ruft `vc-task-start` mit empfohlener Branch-Option, arbeitet Schritte ab |
| `/commit [<id>]` | Commit mit Prefix `#<id>: <Subject>` (englisch, Imperativ) |
| `/docs-update` | Erkennt Doku-Drift gegenüber Branch-Diff, schlägt konkrete Edits vor |

### Bash-Scripts (`.verdant-gl/scripts/`)

| Script | Zweck |
|---|---|
| `vc-task-new "<titel>" [--feature <name>]` | Task-Datei anlegen, ID 4-stellig zero-padded |
| `vc-task-list` | Alle offenen Tasks listen, mit Plan-Indikator |
| `vc-task-start <id> [--branch\|--worktree]` | Branch wechseln (Default: `work`) |
| `vc-task-finish <id>` | Task + Plan nach `done/`, Archiv-Commit |
| `vc-feature-new "<name>"` | Feature-Ordner mit README anlegen |

### Templates (`.verdant-gl/templates/`)

`task.md` ist die Vorlage für neue Task-Dateien — `vc-task-new` füllt
sie aus. `feature-README.md` wird von `vc-feature-new` beim Anlegen
eines Feature-Ordners verwendet. `handoff.md` definiert die Struktur
des `## Handoff`-Abschnitts im Plan, den der Plan-Agent schreibt.

Jedes Template kann projektspezifisch angepasst werden: Eine
`*.local.md`-Datei (z.B. `task.local.md`) im selben Verzeichnis wird
beim `install.sh`-Sync **nicht** überschrieben.

| Template | Override |
|---|---|
| `task.md` | `task.local.md` |
| `feature-README.md` | `feature-README.local.md` |
| `handoff.md` | `handoff.local.md` |

## Branch-Modelle

Per Default `work` (Working-Branch). Pro Task isolierbar:

- `--branch` → `task/<id>-<slug>` von `work` abgezweigt
- `--worktree` → eigener Git-Worktree unter `~/develop/<repo>-worktrees/`

Der Plan-Agent empfiehlt das passende Modell im `## Handoff`-Abschnitt;
`/task-execute` reicht es automatisch an `vc-task-start` weiter.

## Konventionen

- **Commits:** englisch, Imperativ, Prefix `#<id>:`. Kein
  `Co-Authored-By`-Footer, kein Claude-Hinweis.
- **Plattform:** macOS-only. `rsync`, `chmod`, `find -E`, Bash 3.2.
- **Offline-fähig:** keine API-Aufrufe gegen externe Tracker.
