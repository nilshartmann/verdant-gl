---
description: "Task analysieren, Implementierungsplan mit Plan-Agent erstellen"
argument-hint: "<task-id>"
---

# /task-plan

Analysiert einen Task gründlich und erstellt einen Implementierungsplan
über einen dedizierten **Plan-Agenten** — bevor Code angefasst wird.
Der Plan wird in eine **separate Datei `<id>-<slug>.plan.md`** neben der
Task-Datei geschrieben (physische Trennung Plan/Ausführung).

**Wo ausführen:** überall im Repo. Es wird kein Code geändert, nur die
Plan-Datei.

## Vorbedingung

- Argument `$ARGUMENTS`: nicht leer und numerisch → als Task-ID
  verwenden. Sonst abbrechen mit `ID fehlt: /task-plan <id>`.
- ID auf 4 Stellen zero-padded normalisieren (z.B. `42` → `0042`).
- Für das Subject/Commit-Prefix wird die nicht-gepaddete Form genutzt
  (`#42`).

## Ablauf

1. **Task-Datei finden.**

   ```bash
   find docs -name "<id>-*.md" -not -name "*.plan.md" -not -path "*/done/*"
   ```

   - Kein Treffer → Abbruch: `Keine offene Task-Datei für #<id>`.
   - Mehrere Treffer → Abbruch mit Liste (sollte nicht vorkommen, aber
     defensiv prüfen).
   - Pfad merken als `TASK_PATH`. Slug aus Basename ableiten:
     `<id>-<slug>` → `PLAN_PATH=<dir>/<id>-<slug>.plan.md`.

2. **Existierenden Plan prüfen.**

   - Wenn `PLAN_PATH` existiert: ersten Abschnitt anzeigen und fragen:
     > Plan existiert bereits. Überschreiben / abbrechen? (o/a)

     Bei "a": Abbruch. Bei "o": weiter, Datei wird in Schritt 6
     komplett überschrieben.

3. **Feature-Kontext (falls vorhanden).**

   Wenn `TASK_PATH` unter `docs/features/<name>/tasks/` liegt:
   - `docs/features/<name>/README.md` lesen → Feature-Ziel und
     -Hintergrund als Kontext für den Plan-Agenten merken.
   - Sonst: ohne Feature-Kontext weiter — legitimer Solo-Task.

4. **Projektkontext lesen.**

   - `CLAUDE.md` im Repo-Root (Struktur, Konventionen,
     **Verifikationsbefehle**).
   - `.verdant-gl/templates/handoff.md` (oder `handoff.local.md`, falls
     vorhanden) — Vorlage für den Handoff-Abschnitt.
   - `.verdant-gl/templates/planning-hints.md` — falls vorhanden, als
     projektspezifische Planungshinweise einlesen; sonst überspringen.

5. **Plan-Agenten starten.**

   Subagent mit `subagent_type: "Plan"` und folgendem Briefing
   (Platzhalter ersetzen):

   > **Task #\<id\>: \<Titel aus Task-Datei\>**
   >
   > **Task-Beschreibung** (Datei: `\<TASK_PATH\>`):
   > \<vollständiger Inhalt der Task-Datei\>
   >
   > **Feature-Kontext** *(nur wenn Task unter `docs/features/<name>/`)*:
   > \<Feature-README-Inhalt\>
   >
   > **Projektstruktur und Konventionen** (aus `CLAUDE.md`):
   > \<relevante Auszüge — insbesondere Verifikationsbefehl\>
   >
   > **Handoff-Vorlage** (`.verdant-gl/templates/handoff.md`):
   > \<Inhalt der Vorlage\>
   >
   > **Projektspezifische Planungshinweise** *(nur wenn `.verdant-gl/templates/planning-hints.md` vorhanden)*:
   > \<Inhalt der Datei — diese Hinweise haben Vorrang vor generischen Planungsdefaults\>
   >
   > Erstelle für die Datei `\<PLAN_PATH\>` zwei Abschnitte:
   >
   > **1. `## Plan`** — konkret und umsetzbar, als nummerierte Schritte:
   > - Welche Dateien werden angelegt oder geändert (mit Pfad)?
   > - In welcher Reihenfolge — und warum diese Reihenfolge?
   > - Abhängigkeiten zwischen den Schritten?
   > - Edge Cases, Konventionen, Fallstricke?
   > - Verifikation nach jedem Schritt (Befehl laut `CLAUDE.md`).
   >
   > **2. `## Handoff`** — nach dem Format aus `.verdant-gl/templates/handoff.md`.
   > Platzhalter konkret füllen:
   > - **Modell:** vollständige Model-ID — `claude-opus-4-7`,
   >   `claude-sonnet-4-6` oder `claude-haiku-4-5`.
   > - **Effort:** `high`, `medium` oder `low`.
   > - **Grund:** 1–2 Sätze, warum diese Wahl zur Plan-Komplexität passt.
   > - **Branch-Empfehlung:** `Working-Branch` (Default `work`),
   >   `--branch` (per-Task-Branch) oder `--worktree` — kurze
   >   Begründung; bei Working-Branch reicht "keine Isolation nötig".
   > - **claude-Kommandozeile:** vollständig, z.B.
   >   `claude --model claude-sonnet-4-6 --effort medium`. Modell **und**
   >   Effort müssen enthalten sein.
   > - **Prompt für Execute-Session:** in den Block einsetzen, mit
   >   konkretem Verifikationsbefehl aus `CLAUDE.md` und ggf.
   >   task-spezifischen Hinweisen.
   >
   > Schreibe das Ergebnis als vollständigen Markdown-Inhalt für die
   > Plan-Datei. Beginne mit `# Plan: <Titel> (#<id>)`, danach die
   > beiden Abschnitte `## Plan` und `## Handoff`. Gib **nur** den
   > Datei-Inhalt zurück — kein Vorwort, kein Nachwort.

6. **Plan-Datei schreiben.**

   Den Agenten-Output **unverändert** in `PLAN_PATH` schreiben
   (`Write`-Tool).

7. **Im Chat zusammenfassen.**

   - Pfad der erzeugten Datei nennen.
   - Den gesamten `## Handoff`-Abschnitt aus der Plan-Datei wörtlich
     in den Chat ausgeben — damit der User das `claude`-Kommando
     kopieren kann.

   Format-Beispiel:

   ```
   Plan erstellt: docs/tasks/0042-watering-endpoint.plan.md

   Execute-Session starten:
     claude --model claude-sonnet-4-6 --effort medium
   Dann in der neuen Session:
     /task-execute 42
   ```

## Hinweise

- **Keine Code-Änderungen** im Repo außerhalb der `.plan.md`-Datei.
- Der Plan-Agent ist read-only und erstellt nur den Datei-Inhalt; die
  eigentliche `Write`-Operation macht **dieser Skill** (Schritt 6) —
  damit klar ist, was hier passiert.
- Bei `--branch` oder `--worktree` als Branch-Empfehlung: das wird in
  `/task-execute` automatisch an `vc-task-start` weitergereicht.
