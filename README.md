# verdant-gl

Leichtgewichtiger Claude-Code-Workflow für **lokale, private
GitLab-Projekte** (macOS, Solo-Nutzung). Tasks und Pläne als Markdown
im Repo, kein Tracker, keine MRs, Working-Branch-Modell.

Inspiriert von [`verdant-cc`](../verdant-cc), aber bewusst reduziert:
**4 Skills + 5 Bash-Scripts**, keine GitHub-API-Aufrufe.

## Zentrale Idee — Plan vs. Ausführung

Pro Task gibt es zwei Dateien: `<id>-<slug>.md` (Ziel) und
`<id>-<slug>.plan.md` (Plan). Die zwei Phasen laufen typischerweise in
**zwei Claude-Sessions** — Plan-Session mit Opus, Execute-Session mit
dem vom Plan-Agenten empfohlenen Modell.

## Installation

```bash
cd ~/dein/projekt
~/develop/verdant-gl/install.sh
```

Synchronisiert `.claude/commands/`, `.claude/scripts/` und
`.claude/templates/` ins Zielprojekt. Vor dem Sync wird gefragt
(`--yes` zum Überspringen). `*.local.md`-Templates im Ziel bleiben
unverändert.

Optional in `~/.zshrc` oder `.envrc`:

```bash
export PATH="$PATH:./.claude/scripts"
```

## Footprint im Zielprojekt

```
projekt/
├─ .claude/
│  ├─ commands/         ← Skills (rsync)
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

```bash
# 1. Task anlegen (optional unter einem Feature)
.claude/scripts/vc-task-new "Watering-Endpoint hinzufügen"
# → docs/tasks/0042-watering-endpoint-hinzufuegen.md

# 2. Task-Body ausfüllen (Ziel, Akzeptanzkriterien) — von Hand.

# 3. Plan-Session (typisch: Opus)
claude --model claude-opus-4-7 --effort medium
> /task-plan 42
# Plan-Agent schreibt docs/tasks/0042-…plan.md mit `## Plan`
# und `## Handoff`. Im Handoff steht das empfohlene Modell und
# der claude-Kommandozeilen-Aufruf für die Execute-Session.

# 4. Execute-Session in neuer Claude-Instanz, gemäß Handoff
claude --model claude-sonnet-4-6 --effort medium
> /task-execute 42
# Skill ruft vc-task-start mit passender Branch-Option,
# arbeitet die Schritte aus `## Plan` ab.

# 5. Committen
> /commit
# → "#42: Add watering endpoint"

# 6. (Optional) Doku-Drift prüfen
> /docs-update

# 7. Task abschließen — verschiebt .md + .plan.md nach done/,
#    macht Archiv-Commit. Kein automatischer Merge nach main.
.claude/scripts/vc-task-finish 42
```

## Komponenten

### Skills (`.claude/commands/`)

| Skill | Zweck |
|---|---|
| `/task-plan <id>` | Plan-Agent erstellt Implementierungsplan, schreibt `<id>-<slug>.plan.md` |
| `/task-execute <id>` | Lädt Plan, ruft `vc-task-start` mit empfohlener Branch-Option, arbeitet Schritte ab |
| `/commit [<id>]` | Commit mit Prefix `#<id>: <Subject>` (englisch, Imperativ) |
| `/docs-update` | Erkennt Doku-Drift gegenüber Branch-Diff, schlägt konkrete Edits vor |

### Bash-Scripts (`.claude/scripts/`)

| Script | Zweck |
|---|---|
| `vc-task-new "<titel>" [--feature <name>]` | Task-Datei anlegen, ID 4-stellig zero-padded |
| `vc-task-list` | Alle offenen Tasks listen, mit Plan-Indikator |
| `vc-task-start <id> [--branch\|--worktree]` | Branch wechseln (Default: `work`) |
| `vc-task-finish <id>` | Task + Plan nach `done/`, Archiv-Commit |
| `vc-feature-new "<name>"` | Feature-Ordner mit README anlegen |

### Templates (`.claude/templates/`)

| Template | Override |
|---|---|
| `task.md` | `task.local.md` |
| `feature-README.md` | `feature-README.local.md` |
| `handoff.md` | `handoff.local.md` |

`*.local.md` werden vom Sync **nicht** überschrieben — Anpassbarkeit
pro Projekt ohne Master-Edits.

## Branch-Modelle

Per Default `work` (Working-Branch). Pro Task isolierbar:

- `--branch` → `task/<id>-<slug>` von `work` abgezweigt
- `--worktree` → eigener Git-Worktree unter `~/develop/<repo>-worktrees/`

Der Plan-Agent empfiehlt das passende Modell im `## Handoff`-Abschnitt;
`/task-execute` reicht es automatisch an `vc-task-start` weiter.

## Modell-IDs

In den Handoff-Blöcken und `claude`-Aufrufen werden immer die vollen
Model-IDs verwendet:

- `claude-opus-4-7`
- `claude-sonnet-4-6`
- `claude-haiku-4-5`

## Design-Spec

Vollständige Designentscheidungen, Begründungen und bewusst Weggelassenes
in [`verdant-gl-design.md`](../claude-code-workshop/verdant-cc/docs/plans/verdant-gl-design.md)
(im Schwester-Repo).

## Konventionen

- **Commits:** englisch, Imperativ, Prefix `#<id>:`. Kein
  `Co-Authored-By`-Footer, kein Claude-Hinweis.
- **Plattform:** macOS-only. `rsync`, `chmod`, `find -E`, Bash 3.2.
- **Offline-fähig:** keine API-Aufrufe an GitLab/GitHub.
