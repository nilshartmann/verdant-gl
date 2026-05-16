---
description: "Execute-Session bootstrappen: Plan laden, Schritte umsetzen"
argument-hint: "<task-id>"
---

# /task-execute

Bootstrappt die Umsetzungs-Session zu einem Task: liest die `.plan.md`
und arbeitet den `## Plan`-Abschnitt der Reihe nach ab.

**Wo ausführen:** in einer neuen Claude-Session, gestartet mit dem
`claude`-Kommando aus dem `## Handoff`-Abschnitt der Plan-Datei.
Die Arbeitsumgebung (Branch/Worktree) muss vorher via `vc-task-start`
vorbereitet sein — das macht der User außerhalb von Claude.

## Vorbedingung

- Argument `$ARGUMENTS`: nicht leer und numerisch → als Task-ID
  verwenden. Sonst abbrechen: `ID fehlt: /task-execute <id>`.
- ID auf 4 Stellen zero-padded normalisieren (z.B. `42` → `0042`).

## Ablauf

1. **Plan-Datei finden.**

   ```bash
   find docs -name "<id>-*.plan.md" -not -path "*/done/*"
   ```

   - Kein Treffer → Abbruch: `Kein Plan für #<id>. Zuerst /task-plan <id>.`
   - Pfad merken als `PLAN_PATH`. Daraus ableiten:
     `TASK_PATH = ${PLAN_PATH%.plan.md}.md`.

2. **Plan lesen.** `PLAN_PATH` mit `Read` einlesen. Sicherstellen, dass
   `## Plan` und `## Handoff` vorhanden sind. Sonst Abbruch mit
   Hinweis, dass der Plan unvollständig ist.

   **Tab-Titel setzen (best effort).** Aus der ersten Zeile der Plan-Datei
   (`# Plan: <Titel> (#<id>)`) den Titel extrahieren, auf max. 50 Zeichen
   kürzen (bei Bedarf `…` anhängen) und Terminal-Tab-Titel setzen —
   nicht-gepaddete ID verwenden:

   ```bash
   osascript -e 'tell application "iTerm2" to tell current window to tell current tab to tell current session to set name to "execute #<id>: <titel-getrimmt>"' 2>/dev/null || true
   ```

   Schlägt das fehl (kein iTerm2, anderes OS, etc.) — ohne
   Fehlermeldung ignorieren und normal weitermachen.

3. **Arbeitsumgebung prüfen.**

   Aus dem `## Handoff`-Abschnitt die Zeile `**Branch-Empfehlung:** …`
   lesen. Aktuellen Branch (`git rev-parse --abbrev-ref HEAD`) mit der
   Empfehlung vergleichen:
   - Empfehlung enthält `--worktree`: Pfad sollte
     `~/develop/<repo>-worktrees/task/<id>-…` sein und der Branch
     `task/<id>-…`.
   - Empfehlung enthält `--branch`: Branch sollte `task/<id>-…` sein.
   - Sonst (Working-Branch): Branch sollte `work` sein.

   Bei Abweichung **stoppen** und User darauf hinweisen, dass
   `vc-task-start <id> [--branch|--worktree]` außerhalb von Claude
   ausgeführt werden muss (und ggf. `cd` in den Worktree). Erst
   weitermachen, wenn der User bestätigt oder die Umgebung stimmt.

4. **Operating-Anweisung übernehmen.**

   Aus dem `## Handoff`-Abschnitt den Block **"Prompt für
   Execute-Session"** extrahieren. Ab diesem Punkt arbeitet die Session
   nach diesem Prompt:
   - Task-Datei `TASK_PATH` lesen (Ziel).
   - Schritte aus `## Plan` der Reihe nach umsetzen.
   - Nach jedem Schritt: Verifikationsbefehl laut Plan/CLAUDE.md
     ausführen.
   - Nach jedem logischen Schritt: `/commit` vorschlagen — User
     entscheidet, ob jetzt oder gebündelt.

6. **Bei Unklarheiten anhalten.** Wenn der Plan an einer Stelle vage
   ist oder im Code etwas anders aussieht als im Plan beschrieben:
   **stoppen, User fragen**, nicht raten. Plan kann mit `/tapwdsk-plan
   <id>` neu erstellt werden.

7. **Nach dem letzten Schritt.**

   a) Alle Änderungen stagen:

      ```bash
      git add -A
      ```

      Damit sind die von diesem Skill gemachten Änderungen gestaged.
      Eventuelle spätere Korrekturen landen als unstaged und sind so
      klar vom ursprünglichen Umsetzungsstand abgrenzbar.

   b) Übersicht zeigen:
   - Geänderte/neue Dateien.
   - Akzeptanzkriterien aus der Task-Datei: erfüllt / offen.
   - Nächste Schritte vorschlagen:
     - `/commit` (Änderungen sind bereits gestaged).
     - `.verdant-gl/scripts/vc-task-finish <id>` zum Archivieren.

## Hinweise

- **Kein Auto-Commit.** Die Änderungen werden am Ende gestaged, aber nicht committed — `/commit` läuft mit User-OK.
- **Kein Auto-`vc-task-finish`.** Der User entscheidet, wann der Task
  als erledigt gilt.
- Wenn `/task-execute` ohne vorherigen Plan aufgerufen wird, bricht es
  sauber ab und verweist auf `/task-plan <id>` — keine impliziten
  Plan-Generierungen hier.
