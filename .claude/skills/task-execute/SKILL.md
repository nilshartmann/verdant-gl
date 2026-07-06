---
description: "Execute-Session bootstrappen: Plan laden, Schritte umsetzen, Wiedereinstieg und Nacharbeit"
argument-hint: "<task-id>"
---

# /task-execute

Bootstrappt die Umsetzungs-Session zu einem Task: liest die `.plan.md`
und arbeitet den `## Plan`-Abschnitt der Reihe nach ab.

**Wo ausführen:** in einer neuen Claude-Session, gestartet mit dem
`claude`-Kommando aus dem `## Handoff`-Abschnitt der Plan-Datei.
Bei Branch-Strategie `work` muss die Arbeitsumgebung (Branch/Worktree)
vorher via `.verdant-gl/scripts/vc-task-start` vorbereitet sein — das macht
der User außerhalb von Claude. Bei Strategie `single` entfällt das: es
wird auf dem aktuellen Branch gearbeitet.

## Vorbedingung

- Argument `$ARGUMENTS`: nicht leer und numerisch → als Task-ID
  verwenden. Sonst abbrechen: `ID fehlt: /task-execute <id>`.
- ID auf 4 Stellen zero-padded normalisieren (z.B. `42` → `0042`).

## Ablauf

1. **Plan-Datei finden.**

   Mit dem **Glob-Tool** suchen (am Workspace-Root verankert, cwd-unabhängig
   — ein rohes `find docs …` würde bei cwd in einem Unterverzeichnis oder in
   einem inneren, verschachtelten Git-Repo ins Leere greifen):
   - Zuerst aktive Tasks: Patterns `docs/tasks/<id>-*.plan.md` und
     `docs/features/*/tasks/<id>-*.plan.md`, `done/`-Treffer im Modell ausfiltern.
   - Kein Treffer → zusätzlich in `done/` suchen (Pattern
     `docs/**/done/<id>-*.plan.md`).
   - Immer noch kein Treffer → Abbruch: `Kein Plan für #<id>. Zuerst /task-plan <id>.`
   - Treffer in `done/`: Hinweis „Task #<id> ist archiviert." und normal weiter.
   - Pfad merken als `PLAN_PATH` (das Glob-Tool liefert ihn **absolut**).
     Daraus ableiten:
     - `TASK_PATH = ${PLAN_PATH%.plan.md}.md`.
     - `<projekt-root>` = der Pfad-Anteil **vor** `/docs/` — der äußere
       verdant-gl-Repo-Root, gebraucht für die absoluten
       `vc-task-start`/`vc-task-finish`-Aufrufe in Schritt 3 und 6.

2. **Plan lesen.** `PLAN_PATH` mit `Read` einlesen. Sicherstellen, dass
   `## Plan` und `## Handoff` vorhanden sind. Sonst Abbruch mit
   Hinweis, dass der Plan unvollständig ist.

   **`## Stand` auswerten:** Falls vorhanden, den **Nächster Schritt**
   kurz bestätigen — statt den Plan neu zu erarbeiten. Kein `## Stand`
   (Alt-Plan): bei Schritt 1 beginnen.

   **Nacharbeits-Modus:** Zeigt der `## Stand`, dass alle Plan-Schritte
   erledigt sind (oder liegt der Plan in `done/`): fragen „Task #<id> ist
   laut Stand vollständig umgesetzt. Was soll nachgearbeitet werden?"
   Task, Plan und Stand sind als Kontext geladen; der User beschreibt die
   Nacharbeit im Freitext. Durchgeführte Nacharbeiten als knappe Zeile
   unter *Erledigt* im `## Stand` festhalten (z.B. „Nacharbeit: <was>").

3. **Arbeitsumgebung prüfen.**

   Zuerst `.verdant-gl/templates/config.local.md` lesen, falls vorhanden,
   und die Zeile `Branch-Strategie:` auswerten.

   **Bei Strategie `single`** (oder wenn der Handoff keine
   `**Branch-Empfehlung:**`-Zeile enthält): diesen Schritt **überspringen**
   — gearbeitet wird auf dem aktuellen Branch, keine Verifikation nötig.

   **Bei Strategie `work`** (Default): aus dem `## Handoff`-Abschnitt die
   Zeile `**Branch-Empfehlung:** …` lesen. Aktuellen Branch
   (`git -C <projekt-root> rev-parse --abbrev-ref HEAD` — mit `-C`, damit bei
   cwd in einem inneren Repo der äußere Repo-Branch verglichen wird, nicht der
   des inneren) mit der Empfehlung vergleichen:
   - Empfehlung enthält `--worktree`: Pfad sollte
     `~/develop/<repo>-worktrees/task/<id>-…` sein und der Branch
     `task/<id>-…`.
   - Empfehlung enthält `--branch`: Branch sollte `task/<id>-…` sein.
   - Sonst (Working-Branch): Branch sollte `work` sein.

   Bei Abweichung **stoppen** und User darauf hinweisen, dass
   `<projekt-root>/.verdant-gl/scripts/vc-task-start <id> [--branch|--worktree]`
   außerhalb von Claude ausgeführt werden muss (und ggf. `cd` in den
   Worktree). `<projekt-root>` ist der in Schritt 1 aus `PLAN_PATH` abgeleitete
   **absolute** Pfad (Anteil vor `/docs/`) — **nicht** `git rev-parse
   --show-toplevel`, das bei verschachtelten Repos den inneren Root liefert.
   Erst weitermachen, wenn der User bestätigt oder die Umgebung stimmt.

4. **Operating-Anweisung übernehmen.**

   Aus dem `## Handoff`-Abschnitt den Block **"Prompt für
   Execute-Session"** extrahieren. Ab diesem Punkt arbeitet die Session
   nach diesem Prompt:
   - Task-Datei `TASK_PATH` lesen (Ziel).
   - Schritte aus `## Plan` der Reihe nach umsetzen.
   - Nach jedem Schritt: Verifikationsbefehl laut Plan/CLAUDE.md
     ausführen und `## Stand` in der Plan-Datei per Edit aktualisieren
     (*Erledigt*, *Nächster Schritt*, ggf. *Entscheidungen & Abweichungen*).
   - Nach Abschluss eines zusammenhängenden Abschnitts **und** bei bereits
     spürbar langer Session (~20–30 Turns oder mehr): aktiv vorschlagen,
     mit `/commit <id> -m "<subject>"` zu committen, die Session zu beenden
     und für den nächsten Abschnitt frisch zu starten — Wiedereinstieg:
     neue Session, `/task-execute <id>`.
   - Nach dem letzten Schritt: `/commit <id> -m "<subject>"` einmalig
     vorschlagen (Subject siehe Schluss-Ausgabe).
   - Statusmeldungen knapp halten — keine ausführlichen Erklärungen zu
     unstrittigen Schritten.

5. **Bei Unklarheiten anhalten.** Wenn der Plan an einer Stelle vage
   ist oder im Code etwas anders aussieht als im Plan beschrieben:
   **stoppen, User fragen**, nicht raten. Plan kann mit `/task-plan
   <id>` neu erstellt werden.

   **Lese-Disziplin:** Symbole zuerst per Grep suchen, dann nur
   Trefferdateien bzw. relevante Abschnitte lesen. Explorative Fragen
   über die Codebasis an einen Subagenten delegieren, damit Exploration
   nicht dauerhaft den Hauptkontext belastet.

6. **Schluss-Ausgabe.**

   Als finalen Output der Session nur den Abschnitt **Nächste Schritte**
   ausgeben, mit diesen Punkten in dieser Reihenfolge:

   - **Rename-Vorschlag** (immer, unaufgefordert, als erster Punkt):

     ```
     /rename #<id>: Umsetzung - <Titel>
     ```

     `<id>` ist die nicht-gepaddete ID, `<Titel>` der Titel der Task (aus der
     Task-Datei). Dieser Punkt darf nicht ausgelassen werden.

   - `/commit <id> -m "<subject>"`

     `<id>` ist die nicht-gepaddete Task-ID. `<subject>` ist der
     beschreibende Teil im Imperativ, knapp, aus den umgesetzten Schritten
     abgeleitet — **in der Projekt-Commit-Sprache**: dazu vor dem Vorschlag
     `.verdant-gl/templates/commit.local.md` lesen (falls vorhanden) und
     die dort gesetzte Sprache verwenden, sonst Default Englisch.
     Das Format-Drumherum — Extern-Ref-Prefix und das Suffix `(#<id>)` —
     ergänzt der `/commit`-Skill selbst; **nicht** ins `<subject>`
     schreiben. Mit `-m` committet `/commit` alle offenen Änderungen in
     einem Commit (sensible Pfade bleiben ausgeschlossen).

   - Nach dem Commit: Task archivieren mit (copy+paste-fertig, mit `!` zum direkten Ausführen):
     ```
     ! <projekt-root>/.verdant-gl/scripts/vc-task-finish --amend <id>
     ```
     `<projekt-root>` ist der in Schritt 1 aus `PLAN_PATH` abgeleitete
     **absolute** Pfad (Anteil vor `/docs/`) — **nicht** der relative Pfad
     `.verdant-gl/...` und **nicht** `git rev-parse --show-toplevel` (das bei
     verschachtelten Repos den inneren Root liefert). Grund: Der `!`-Befehl
     läuft im aktuellen cwd der User-Session, das während der Session in ein
     Unterverzeichnis gewechselt sein kann; ein relativer Pfad schlägt dann fehl.
     (nicht-gepaddete ID, z.B. `42` statt `0042`)

   - **Hinweis:** Nacharbeiten und Folgeideen nicht in dieser Session —
     am Session-Ende ist der Kontext am teuersten. Frische Session via
     `/task-execute <id>` oder neuer Task via `vc-task-new`.

## Hinweise

- **Kein Auto-Commit.** Am Ende wird `/commit -m "…"` vorgeschlagen — der
  User führt es selbst aus. Der Skill staged dann alle offenen Änderungen
  und committet sie in einem Commit.
- **Kein Auto-`vc-task-finish`.** Der User entscheidet, wann der Task
  als erledigt gilt.
- Wenn `/task-execute` ohne vorherigen Plan aufgerufen wird, bricht es
  sauber ab und verweist auf `/task-plan <id>` — keine impliziten
  Plan-Generierungen hier.
