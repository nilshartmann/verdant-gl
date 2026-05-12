---
description: "Execute-Session bootstrappen: Branch wechseln, Plan laden, Schritte umsetzen"
argument-hint: "<task-id>"
---

# /task-execute

Bootstrappt die Umsetzungs-Session zu einem Task: liest die `.plan.md`,
ruft `vc-task-start` mit der vom Plan-Agenten empfohlenen Branch-Option
auf und arbeitet dann den `## Plan`-Abschnitt der Reihe nach ab.

**Wo ausführen:** in einer neuen Claude-Session, gestartet mit dem
`claude`-Kommando aus dem `## Handoff`-Abschnitt der Plan-Datei.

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

3. **Branch-Empfehlung extrahieren.**

   Aus dem `## Handoff`-Abschnitt die Zeile `**Branch-Empfehlung:** …`
   parsen:
   - Enthält `--worktree` → Modus `worktree`.
   - Enthält `--branch` → Modus `branch`.
   - Sonst (Default / "Working-Branch") → Modus `work`.

4. **`vc-task-start` aufrufen.**

   Je nach Modus:

   ```bash
   .verdant-gl/scripts/vc-task-start <id>            # work (default)
   .verdant-gl/scripts/vc-task-start <id> --branch    # branch
   .verdant-gl/scripts/vc-task-start <id> --worktree  # worktree
   ```

   Die Ausgabe des Scripts dem User zeigen. Bei `--worktree`: das
   Script druckt einen `cd …`-Hinweis aus — die Session muss in dem
   neuen Pfad fortgesetzt werden. Falls die aktuelle Session **nicht**
   im Worktree läuft, halten und User bitten, in den Worktree zu
   wechseln und `/task-execute <id>` dort neu zu starten.

5. **Operating-Anweisung übernehmen.**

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
   **stoppen, User fragen**, nicht raten. Plan kann mit `/task-plan
   <id>` neu erstellt werden.

7. **Nach dem letzten Schritt.**

   Übersicht zeigen:
   - Geänderte/neue Dateien.
   - Akzeptanzkriterien aus der Task-Datei: erfüllt / offen.
   - Nächste Schritte vorschlagen:
     - `/commit` falls noch ungestaged.
     - `.verdant-gl/scripts/vc-task-finish <id>` zum Archivieren.

## Hinweise

- **Kein Auto-Commit.** Commits laufen über `/commit` mit User-OK.
- **Kein Auto-`vc-task-finish`.** Der User entscheidet, wann der Task
  als erledigt gilt.
- Wenn `/task-execute` ohne vorherigen Plan aufgerufen wird, bricht es
  sauber ab und verweist auf `/task-plan <id>` — keine impliziten
  Plan-Generierungen hier.
