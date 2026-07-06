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

1. **Datei-Kontext sammeln.**

   Einmalig das Sammel-Script über seinen **relativen Pfad ab Repo-Root**
   aufrufen (die `/task-plan`-Session läuft im Repo-Root; in `settings.json`
   als `Bash(.verdant-gl/scripts/vc-plan-context*)` pauschal erlaubt — keine
   Rückfrage):

   ```bash
   .verdant-gl/scripts/vc-plan-context <id>
   ```

   Den relativen Pfad **literal** so verwenden — **kein** `$(git rev-parse …)`
   an der Programm-Stelle: eine Command-Substitution im `argv[0]` erzwingt
   immer eine Rückfrage („Command name is runtime-determined"), und ein
   PATH-Bare-Name (`vc-plan-context`) ist in der Session-Shell nicht zwingend
   verfügbar. Nur falls der relative Pfad ins Leere zeigt (cwd in einem
   Unterverzeichnis oder in einem inneren, verschachtelten Git-Repo):
   Repo-Root per **Aufwärtssuche nach dem `.verdant-gl/workflow.md`-Anker**
   ermitteln — **nicht** per `git rev-parse --show-toplevel`, das bei
   verschachtelten Repos den falschen (inneren) Root liefert:

   ```bash
   d="$(pwd -P)"; while [[ "$d" != / && ! -f "$d/.verdant-gl/workflow.md" ]]; do d="$(dirname "$d")"; done; echo "$d"
   ```

   Das Script dann mit dem **fertig eingesetzten absoluten Pfad**
   `<root>/.verdant-gl/scripts/vc-plan-context <id>` aufrufen (kostet diesen
   einen Aufruf eine Rückfrage).

   Es ersetzt **alle** find-Suchen dieses Skills (Task-Datei,
   referenzierte Tasks, Plan-Kandidaten) durch einen einzigen, statisch
   analysierbaren Aufruf — so entfallen die `find … -exec`-Rückfragen,
   die der `auto` Permission-Mode sonst auslöst. Die Ausgabe ist in
   Sektionen gegliedert; Pfade sind **repo-relativ**, für `Read` jeweils
   den ausgegebenen `REPO_ROOT` voranstellen.

   Aus dem Kopf der Ausgabe auswerten:
   - `TASK_STATUS: not-found` → Abbruch: `Keine offene Task-Datei für #<id>`.
   - `TASK_STATUS: multiple` → Abbruch mit der Liste der `TASK_PATH:`-Zeilen
     (sollte nicht vorkommen, aber defensiv behandeln).
   - `TASK_STATUS: ok` → `TASK_PATH` merken. Slug aus Basename ableiten:
     `<id>-<slug>` → `PLAN_PATH=<dir>/<id>-<slug>.plan.md`.

   Die übrigen Sektionen (`FEATURE_NAME`, `=== REFERENCED TASKS ===`,
   `=== PLAN CANDIDATES ===`) werden in den Schritten 1b, 3 und 3b
   verwendet — **kein** weiterer `find`-Aufruf nötig.

1a. **Task-Inhalt anzeigen und bestätigen.**

   Task-Datei mit dem `Read`-Tool einlesen und den **rohen Dateiinhalt
   unverändert** im Chat ausgeben — als Markdown-Fenced-Block mit
   ` ```markdown `. Kein Umformulieren, keine Zusammenfassung,
   kein Weglassen.

   Danach fragen:

   > Soll ich jetzt mit Klärung und Planung für Task #\<id\> beginnen? (j/n)

   Bei „n": Abbruch. Bei „j": mit Schritt 1b weitermachen.

1b. **Referenzierte Tasks einlesen.**

   Aus der Sektion `=== REFERENCED TASKS ===` der `vc-plan-context`-Ausgabe
   (Schritt 1). `vc-plan-context` hat die `#<Zahl>`-Muster im Task-Text
   bereits extrahiert, die eigene ID ausgeschlossen und jede Referenz zu
   einem Pfad (aktiv oder in `done/`) aufgelöst. Jede Zeile hat die Form
   `#<id>\t<pfad>` oder `#<id>\t(not-found)`. Für jede Zeile:

   - Pfad vorhanden → Datei vollständig lesen (`REPO_ROOT` voranstellen).
   - `(not-found)`: Hinweis ausgeben und fragen, ob trotzdem
     weitergemacht werden soll:
     > Hinweis: Task #\<id\> nicht gefunden (kein Treffer unter docs/).
     > Kontext fehlt im Plan. Trotzdem weitermachen? (j/n)

     Bei „n": Abbruch. Bei „j": ohne diese Referenz weitermachen.

   Gelesene Dateien werden im Plan-Agent-Briefing als Sektion
   **"Referenzierte Tasks"** mitgegeben (jede Datei mit Pfad als Überschrift).
   Falls keine Referenzen gefunden: Schritt überspringen, ohne Meldung.

2. **Existierenden Plan prüfen.**

   - Wenn `PLAN_PATH` existiert: ersten Abschnitt anzeigen und fragen:
     > Plan existiert bereits. Überschreiben / abbrechen? (o/a)

     Bei "a": Abbruch. Bei "o": weiter, Datei wird in Schritt 6
     komplett überschrieben.
     **Achtung:** Enthält der Plan einen `## Stand`-Abschnitt mit erledigten
     Schritten, vor dem Überschreiben ausdrücklich warnen — ein Re-Plan
     vernichtet den dokumentierten Fortschritt. User muss explizit bestätigen.

3. **Feature-Kontext (falls vorhanden).**

   `FEATURE_NAME` aus der `FEATURE_NAME:`-Zeile der `vc-plan-context`-Ausgabe
   (Schritt 1) übernehmen — leer bei einem Solo-Task.

   - `FEATURE_NAME` gesetzt: `docs/features/<FEATURE_NAME>/README.md` lesen
     → Feature-Ziel und -Hintergrund als Kontext für den Plan-Agenten merken.
     `FEATURE_NAME` wird zusätzlich in Schritt 3b genutzt.
   - Leer: ohne Feature-Kontext weiter — legitimer Solo-Task.

3b. **Verwandte Pläne ermitteln und auswählen.**

   Dieser Schritt läuft **vor** einer etwaigen Klärungsphase (Schritt 4b) —
   die Plan-Auswahl ist Kontext-Beschaffung und gehört zu den mechanischen
   Schritten, nicht hinter das abschließende OK der Klärung.

   **Kandidaten stammen aus der Sektion `=== PLAN CANDIDATES ===` der
   `vc-plan-context`-Ausgabe (Schritt 1).** Das Script hat bereits
   gesammelt, nach Änderungsdatum absteigend sortiert, den aktuell
   geplanten Task ausgeschlossen und das Mengen-Limit angewandt. Jede
   Kandidatenzeile hat die Form `<GRUPPE>\t<pfad>\t<datum>`:

   - `FEATURE`-Zeilen: alle Plandateien aus dem Feature des Tasks (aktive
     und abgeschlossene, kein Limit — Feature-Pläne sind per Definition
     verwandt). Nur vorhanden, wenn `SCOPE: feature`.
   - `REPO`-Zeilen: übrige Plandateien aus dem Repo. Limit: bis 15 → alle,
     mehr als 15 → die 7 neuesten. Die Zeile `REPO_LIMIT:` zeigt an, ob
     gekürzt wurde (`none` oder z.B. `7 of 23`).

   **Falls keine Kandidatenzeilen vorhanden:** Schritt überspringen, ohne
   Meldung.

   **Falls Kandidaten vorhanden:** Liste im Chat ausgeben — eine Zeile
   pro Datei mit Pfad (damit `done/` erkennbar ist) und Änderungsdatum.
   Bei Feature-Tasks zusätzlich deutlich kennzeichnen:

   ```
   Pläne aus Feature "<name>" (alle angeboten):
     [1] docs/features/auth/tasks/done/0038-jwt-setup.plan.md  (2026-04-10)
     [2] docs/features/auth/tasks/0041-refresh-token.plan.md   (2026-05-01)

   Weitere Pläne aus dem Repo:
     [3] docs/tasks/done/0035-cleanup-logging.plan.md          (2026-03-20)

   Welche davon sollen als Kontext in den Plan einfließen?
   Nummern eingeben (z.B. "1 3"), "alle" oder "keine":
   ```

   Bei Solo-Tasks entfällt der Feature-Block, nur die allgemeinen
   Kandidaten werden angezeigt.

   Auf Antwort des Nutzers warten. Danach:
   - `keine` oder leere Eingabe → ohne Plan-Kontext weitermachen.
   - `alle` → alle Kandidaten einlesen.
   - Nummern → nur die gewählten Dateien einlesen.

   Gewählte Plandateien vollständig lesen. Inhalte werden im
   Plan-Agent-Briefing als Sektion **"Verwandte Pläne (Kontext)"**
   mitgegeben (jeder Plan mit Dateipfad als Überschrift).

4. **Projektkontext lesen.**

   - `CLAUDE.md` im Repo-Root (Struktur, Konventionen,
     **Verifikationsbefehle**).
   - `.verdant-gl/templates/handoff.md` (oder `handoff.local.md`, falls
     vorhanden) — Vorlage für den Handoff-Abschnitt.
   - `.verdant-gl/templates/planning-hints.local.md` — falls vorhanden, als
     projektspezifische Planungshinweise einlesen; sonst überspringen.
   - `.verdant-gl/templates/config.local.md` — falls vorhanden, die Zeile
     `Branch-Strategie:` lesen. Wert `single` → **Branch-Strategie
     `single`** merken; alles andere oder Datei fehlt → `work` (Default).
     Die Strategie steuert Schritt 5 (Agent-Briefing) und Schritt 7
     (Branch-Entscheidung).

4b. **Klärungsphase (falls planning-hints.local.md eine vorschreibt).**

   **Voraussetzung:** Schritte 3b (Plan-Auswahl) und 4 (Projektkontext) sind
   abgeschlossen. Die Klärungsphase ist die **letzte** Interaktion vor dem
   Plan-Agenten — nach ihrem abschließenden OK darf **keine** weitere
   Rückfrage mehr kommen (insbesondere nicht die Plan-Auswahl aus 3b, die
   bereits erledigt sein muss).

   Falls die gelesene `planning-hints.local.md` eine Klärungsphase vor dem
   Planen enthält (z.B. „Phase 1", „Fachliche Klärung", o.ä.), führe
   sie jetzt **in dieser Session** durch — du bist interaktiv, der
   Plan-Agent in Schritt 5 ist es nicht:

   - Stelle Rückfragen im Freitext, eine pro Turn.
   - Halte die geklärten Antworten als Kontext fest; sie fließen in
     Schritt 5 als **Geklärter Kontext** ins Agent-Briefing ein.
   - Warte auf explizites OK des Users. Nach dem OK geht es **direkt** zu
     Schritt 5 (Plan-Agent) — ohne weitere Zwischenfragen.

   Falls `planning-hints.local.md` keine Klärungsphase beschreibt oder die
   Datei nicht existiert: Schritt überspringen, direkt zu Schritt 5.

   Zieht sich die Klärung (Kernfragen beantwortet, Diskussion dreht sich um
   Details): geklärte Punkte in den `## Kontext / Hintergrund`-Abschnitt der
   Task-Datei schreiben und dem Nutzer anbieten, mit frischer Session auf
   Basis der aktualisierten Datei weiterzumachen.

5. **Plan-Agenten starten.**

   Subagent mit `subagent_type: "Plan"` und folgendem Briefing
   (Platzhalter ersetzen):

   > **Task #\<id\>: \<Titel aus Task-Datei\>**
   >
   > **Task-Beschreibung** (Datei: `\<TASK_PATH\>`):
   > \<vollständiger Inhalt der Task-Datei\>
   >
   > **Referenzierte Tasks** *(nur wenn Schritt 1b Dateien gefunden hat)*:
   > \<Inhalt der referenzierten Task-Dateien, je mit Dateipfad als Überschrift\>
   >
   > **Feature-Kontext** *(nur wenn Task unter `docs/features/<name>/`)*:
   > \<Feature-README-Inhalt\>
   >
   > **Geklärter Kontext aus Klärungsphase** *(nur wenn Schritt 4b durchgeführt)*:
   > \<Zusammenfassung der geklärten Punkte aus der Diskussion mit dem User\>
   >
   > **Projektstruktur und Konventionen** (aus `CLAUDE.md`):
   > \<relevante Auszüge — insbesondere Verifikationsbefehl\>
   >
   > **Handoff-Vorlage** (`.verdant-gl/templates/handoff.md`):
   > \<Inhalt der Vorlage\>
   >
   > **Projektspezifische Planungshinweise** *(nur wenn `.verdant-gl/templates/planning-hints.local.md` vorhanden)*:
   > \<Inhalt der Datei — diese Hinweise haben Vorrang vor generischen Planungsdefaults\>
   >
   > **Verwandte Pläne (Kontext)** *(nur wenn Nutzer Pläne ausgewählt hat)*:
   > \<Inhalt der gewählten Plandateien, je mit Dateipfad als Überschrift\>
   >
   > **Exploration — bevorzugte Werkzeuge:** Nutze zum Verstehen der
   > Codebase vorrangig die strukturierten Tools (`Glob`, `Grep`,
   > `Read`). Wo das Projekt laut seiner `CLAUDE.md`
   > MCP-Navigations-Tools vorsieht (z.B. `mcp__idea__*`), diese
   > vorziehen. Bash nur, wenn die Tools es nicht abdecken — und dann
   > **ohne** `find … -exec`, `for`-Schleifen über `$(...)` oder
   > verschachtelte Command-Substitution: Claude Codes statischer
   > Bash-Analyzer kann solche Befehle nicht verifizieren, sie erzeugen
   > auch unter `auto` Permission-Mode Rückfragen und bremsen die
   > Planung. Stattdessen einfache, einzeln analysierbare Aufrufe.
   > Symbole und Verwendungsstellen zuerst per Grep suchen, dann nur
   > Trefferdateien bzw. relevante Abschnitte lesen — nicht ganze Dateien,
   > wenn ein Abschnitt reicht. Große Dateien gezielt mit Offset/Limit lesen.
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
   >
   > **Branch-Strategie dieses Projekts:** \<`work` oder `single`, aus Schritt 4\>.
   > Bei `single` entfallen im Handoff die `**Branch-Empfehlung:**`-Zeile und
   > der gesamte "Arbeitsumgebung vorbereiten"-Block (siehe unten).
   >
   > **Modellwahl — Bewertungsmaßstab:** Bewerte **nicht** die abstrakte
   > Schwierigkeit der Task, sondern die *Rest-Schwierigkeit der
   > Ausführung gegeben diesen Plan*. Ein guter, detaillierter
   > Schritt-für-Schritt-Plan senkt die Anforderung an das
   > Ausführungsmodell erheblich — die anspruchsvolle Denkarbeit ist
   > dann hier in der Planung bereits geleistet. Wähle deshalb im
   > Zweifel das **günstigere** Modell und die **niedrigere** Effort-Stufe;
   > Opus wählen erfordert eine konkrete, unvermeidbare Ausführungs-Schwierigkeit
   > (z.B. „Plan lässt eine Design-Entscheidung bewusst offen, die erst beim
   > Implementieren am Code fallen kann" oder „erfordert nicht-lokales
   > Refactoring über viele Dateien"). „Task ist fachlich komplex" ist
   > **keine** gültige Begründung, wenn der Plan die Schritte eindeutig
   > vorgibt.
   >
   > Platzhalter konkret füllen:
   > - **Modell:** vollständige Model-ID — `claude-opus-4-7`,
   >   `claude-sonnet-4-6` oder `claude-haiku-4-5`.
   >   Wenn du `claude-haiku-4-5` wählst: Füge direkt nach der `**Modell:**`-Zeile
   >   einen Blockquote ein, der darauf hinweist, dass `claude-haiku-4-5` den
   >   `auto` Permission-Mode nicht unterstützt, daher in der Execute-Session
   >   wieder Permission-Prompts erscheinen, und wer das vermeiden will stattdessen
   >   `claude-sonnet-4-6` verwenden soll.
   > - **Effort:** `high`, `medium` oder `low`.
   > - **Grund:** Nur bei Wahl von `claude-opus-4-7` — füge direkt nach der
   >   `**Modell:**`-Zeile einen Satz ein, der die konkrete Ausführungs-Schwierigkeit
   >   benennt, die Opus gegenüber Sonnet erfordert. Bei Sonnet oder Haiku: kein
   >   Grund-Feld ausgeben.
   > - **Branch-Empfehlung:** *(nur bei Strategie `work`)* `Working-Branch`
   >   (Default `work`), `--branch` (per-Task-Branch) oder `--worktree` —
   >   kurze Begründung; bei Working-Branch reicht "keine Isolation nötig".
   >   **Bei Strategie `single` diese Zeile komplett weglassen** — gearbeitet
   >   wird auf dem aktuellen Branch, keine Isolation.
   > - **vc-task-start-Kommando:** *(nur bei Strategie `work`)*
   >   `.verdant-gl/scripts/vc-task-start <id>` mit dem Flag passend zur
   >   Branch-Empfehlung (`--branch`, `--worktree` oder ohne Flag bei
   >   Working-Branch). **Bei Strategie `single` den gesamten
   >   "Arbeitsumgebung vorbereiten"-Block samt `vc-task-start`-Kommando
   >   weglassen.**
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

   Den Agenten-Output **unverändert** in `PLAN_PATH` schreiben (`Write`-Tool).
   Danach deterministisch den `## Stand`-Abschnitt anhängen (Edit-Tool):

   ```markdown
   ## Stand

   **Erledigt:** —
   **Nächster Schritt:** Schritt 1
   **Entscheidungen & Abweichungen:** —
   ```

   Felder werden von `/task-execute` gepflegt: *Erledigt* — eine Zeile pro
   Schritt (wird oft wiedergelesen, hart knapp halten); *Nächster Schritt* —
   konkreter Wiedereinstiegspunkt; *Entscheidungen & Abweichungen* — 1–2 Sätze,
   nur was eine spätere Session wissen muss.

7. **Branch-Entscheidung klären** *(nur bei Strategie `work`)*.

   - Den `## Handoff`-Abschnitt **nicht** ausgeben (verbleibt nur in der
     Datei; `/task-execute` liest ihn von dort automatisch ein).
   - Branch-Empfehlung und deren Begründung aus dem `## Handoff`-Abschnitt
     extrahieren. Im Freitext die Empfehlung aussprechen und fragen, ob der
     Task auf einem eigenen Branch (`--branch`), Worktree (`--worktree`) oder
     direkt auf dem Working-Branch (kein Flag) abgearbeitet werden soll.
     Beispiel:

     ```
     Der Plan-Agent empfiehlt Working-Branch (keine Isolation nötig).
     Soll der Task auf einem eigenen Branch (--branch), Worktree (--worktree)
     oder auf dem Working-Branch (kein Flag) laufen?
     ```

   - Auf Antwort warten.
   - Falls die gewählte Option von der Empfehlung im Plan abweicht:
     `**Branch-Empfehlung:**`- und `**vc-task-start-Kommando:**`-Zeile in
     `PLAN_PATH` mit dem Edit-Tool entsprechend aktualisieren.

   **Bei Strategie `single` diesen Schritt komplett überspringen** — es wird
   auf dem aktuellen Branch gearbeitet, es gibt keine Branch-Empfehlung und
   keine Abfrage. Direkt zu Schritt 8.

8. **Schluss-Ausgabe.**

   Als finalen Output der Session genau in dieser Reihenfolge ausgeben:

   1. **Rename-Vorschlag** (immer, unaufgefordert, als erste Zeile):

      ```
      /rename #<id>: Plan - <Titel>
      ```

      `<id>` ist die nicht-gepaddete ID, `<Titel>` der Titel der Task (aus der
      Task-Datei). Dieser Schritt darf nicht ausgelassen werden.

   2. **`Plan erstellt: <PLAN_PATH>`** — Pfad der erzeugten Datei.

   3. **Nächste Schritte** mit `!`-Prefix beim `vc-task-start`-Kommando, damit
      es direkt aus der Claude-Code-Session ausgeführt werden kann:
      1. `! <projekt-root>/.verdant-gl/scripts/vc-task-start <id>` mit dem Flag
         passend zur gewählten Option — **nur bei Strategie `work`**. Bei
         `single` entfällt diese Zeile. `<projekt-root>` ist der **absolute**
         Pfad — nimm den in Schritt 1 von `vc-plan-context` ausgegebenen
         `REPO_ROOT` (**nicht** `git rev-parse --show-toplevel`, das bei
         verschachtelten Repos den inneren Root liefert), nicht relativ: der
         `!`-Befehl läuft im cwd der Session, das in ein Unterverzeichnis
         gewechselt sein kann.
      2. `claude`-Kommando aus dem Handoff (mit Modell und Effort).
      3. `/task-execute <id>` in der neuen Session.

   Format-Beispiel bei Strategie `work` (Wahl `--branch`):

   ```
   /rename #42: Plan - Watering-Endpoint hinzufügen

   Plan erstellt: docs/tasks/0042-watering-endpoint.plan.md

   Nächste Schritte (außerhalb dieser Session):
   ! /Users/du/develop/projekt/.verdant-gl/scripts/vc-task-start 42 --branch
     claude --model claude-sonnet-4-6 --effort medium
   Dann in der neuen Session:
     /task-execute 42
   ```

   Format-Beispiel bei Strategie `single` (kein `vc-task-start`):

   ```
   /rename #42: Plan - Watering-Endpoint hinzufügen

   Plan erstellt: docs/tasks/0042-watering-endpoint.plan.md

   Nächste Schritte (außerhalb dieser Session):
     claude --model claude-sonnet-4-6 --effort medium
   Dann in der neuen Session:
     /task-execute 42
   ```

   Falls das im Handoff gewählte Modell `claude-haiku-4-5` ist, vor den
   Nächsten Schritten eine deutlich abgesetzte Warnung ausgeben:

   > **WARNUNG — kein `auto` Permission-Mode:** Das gewählte Modell
   > `claude-haiku-4-5` unterstützt den `auto` Permission-Mode in Claude Code
   > nicht. Die Execute-Session zeigt daher wieder Permission-Prompts. Wer das
   > vermeiden will, startet die Session stattdessen mit `claude-sonnet-4-6`.

   Diese Warnung erscheint **nur** bei `claude-haiku-4-5`, nicht bei Sonnet oder Opus.

## Hinweise

- **Keine Code-Änderungen** im Repo außerhalb der `.plan.md`-Datei.
- Der Plan-Agent ist read-only und erstellt nur den Datei-Inhalt; die
  eigentliche `Write`-Operation macht **dieser Skill** (Schritt 6) —
  damit klar ist, was hier passiert.
- `.verdant-gl/scripts/vc-task-start` ruft der User selbst auf — bewusst außerhalb von
  Claude, weil ohnehin die Session gewechselt wird. `/task-execute`
  geht von einer bereits vorbereiteten Arbeitsumgebung aus.
