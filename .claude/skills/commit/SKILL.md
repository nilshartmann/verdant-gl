---
description: "Commit mit Extern-Ref-Prefix und interner ID-Suffix anlegen"
argument-hint: "[<task-id>] [-m <subject>]"
---

# /commit

Erstellt einen Single-Line-Commit (Body nur bei mehreren Extern-Refs).
Imperativ. Sprache **Englisch** als Default, pro Projekt überschreibbar
(siehe „Projekt-Konfiguration"). **Kein `Co-Authored-By`-Footer, kein
Claude-Hinweis.**

**Subject-Format:**

- Mit Extern-Ref: `<EXTERN>: <Subject> (#<id>)` — z.B. `ABC-123: Add watering endpoint (#42)`
- Ohne Extern-Ref: `<Subject> (#<id>)` — z.B. `Add watering endpoint (#42)`
- Ohne erkennbare Task-ID (z.B. auf `main`): `<Subject>` — kein Suffix.

**Wo ausführen:** überall im Repo — Working-Branch `work`, Per-Task-Branch
oder Worktree.

## Projekt-Konfiguration

Optional pro Projekt über `.verdant-gl/templates/commit.local.md`
(Freitext-Markdown, vom Sync ausgenommen). Als Startpunkt die
mitgelieferte `commit.local.md.example` dorthin kopieren.
**Vor Schritt 3** mit dem **`Read`-Tool** lesen, falls vorhanden; Datei
fehlt (Read meldet „not found") → Defaults. **Nicht** via `cat … || echo`
o.ä. einlesen — siehe „Permission-schonend arbeiten". Erkannt werden:

- **Sprache:** steuert die Sprache von Subject (und ggf. Body-Text).
  Default **Englisch**, Imperativ. Erkennt die Datei z.B. „Deutsch" /
  „Englisch", danach richten. Der `Refs:`-Trailer und das Format
  (Prefix/Suffix, `(#<id>)`) bleiben sprachunabhängig unverändert.
- **Single-Line-only** (optional): wenn gesetzt, **niemals** einen
  beschreibenden Body schreiben — es reicht stets die erste Zeile
  (Subject). Der `Refs:`-Trailer bei mehreren Extern-Refs ist davon
  **nicht** betroffen und wird weiterhin als zweite `-m`-Nachricht
  angehängt; er ist keine Beschreibung.

Datei nicht vorhanden oder Schlüssel fehlt → jeweiliger Default.

## Vorbedingung

- In einem Git-Repo.
- Mindestens eine Änderung (staged oder unstaged). Sonst Abbruch:
  "nichts zu committen".

## Argumente

`$ARGUMENTS` kann zwei optionale Teile enthalten, in beliebiger
Reihenfolge:

- **`-m <subject>`** (oder `--message`): gibt das **Subject** (den
  beschreibenden Teil, Imperativ) als Vorlage vor. Dann wird es **nicht**
  aus dem Diff neu abgeleitet. Sprache und Format laufen aber **wie
  immer**: das Subject wird in die laut „Projekt-Konfiguration" ermittelte
  Sprache gebracht (Default Englisch; bei abweichender Sprache
  umformulieren), und Extern-Ref-Prefix sowie das Suffix `(#<id>)` werden
  ergänzt. Außerdem committet der Skill in diesem Modus **alle** offenen
  Änderungen in einem Commit (siehe Schritt 2). Sensible-Check läuft
  ebenfalls. Gedacht für den Aufruf aus einer `task-execute`-Session, in
  der das Subject bereits feststeht.
- **Task-ID** (alleinstehendes numerisches Token): wie unter „Task-ID
  ermitteln".

Fehlt `-m`, wird das Subject wie bisher aus dem Diff abgeleitet und nur
staged bzw. unstaged nach den Regeln in Schritt 2 committet.

## Task-ID ermitteln

Reihenfolge bis zur ersten gefundenen ID:

1. **Task-ID aus `$ARGUMENTS`** (das numerische Token, siehe „Argumente")
   — wenn vorhanden und numerisch, verwenden.
2. **Branch-Name** — `git rev-parse --abbrev-ref HEAD`:
   - Schema `task/<id>-<slug>` → `<id>` extrahieren.
3. **Working-Branch (`work`), `main`/`single`-Strategie oder anderer
   Branch ohne ID:**
   - Mit dem `Glob`-Tool nach `*.plan.md` suchen (z.B. Patterns
     `docs/tasks/*.plan.md` und `docs/features/*/tasks/*.plan.md`),
     `done/`-Treffer im Modell ausfiltern. Wenn **genau eine** offene `.plan.md`
     existiert: deren ID automatisch verwenden (kurz ausgeben:
     `Task #<id> erkannt`). Das deckt auch die Branch-Strategie `single`
     ab, bei der direkt auf `main` o.ä. committet wird.
   - Bei mehreren offenen Plänen: User fragen
     (`Mehrere offene Tasks (#<a>, #<b>, …) — welche ID? `).
   - Bei keinem Plan und keinem ID-Branch: Commit **ohne** Prefix/Suffix.

ID-Normalisierung für das Subject: führende Nullen entfernen
(`$((10#$ID))` ergibt z.B. `42` aus `0042`).

## Extern-Refs ermitteln

Sobald eine Task-ID feststeht: zugehörige Task-Datei mit dem `Read`-Tool
lesen (`docs/tasks/<id>-*.md` oder `docs/features/*/tasks/<id>-*.md`, ohne
`done/`; den Pfad bei Bedarf per `Glob` auflösen — **nicht** per `grep`).

Im gelesenen Inhalt die Zeile `**Extern:** …` lokalisieren und alle Matches
des Regex `[A-Z][A-Z0-9]+-[0-9]+` extrahieren (Jira-Format) — im Modell,
kein `grep`-Aufruf.

- **Kein Match** (Zeile fehlt, leer oder ungültig): nur interne ID
  verwenden.
- **Genau ein Match**: als Subject-Prefix verwenden.
- **Mehrere Matches**: erster als Subject-Prefix, restliche
  kommagetrennt im `Refs:`-Trailer im Body.

## Permission-schonend arbeiten

Damit der Skill im `auto` Permission-Mode ohne Rückfragen läuft:

- **Keine Compound-Bash-Zeilen** für die Discovery. Claude Code zerlegt
  einen Befehl an `&&`, `||`, `;`, `|` und prüft **jedes** Segment einzeln
  gegen die Allow-Regeln — ein einziges nicht-erlaubtes Segment (klassisch
  ein `|| echo "(nicht da)"`-Fallback) löst eine Rückfrage für die **ganze**
  Zeile aus. Also `git status --porcelain`, `git diff --staged` etc. **je
  als eigenständigen Befehl** absetzen, nicht verketten.
- **Optionale Dateien mit dem `Read`-Tool lesen**, nicht mit
  `cat … 2>/dev/null || echo …`. Fehlt die Datei, meldet `Read` das — kein
  Bash-Fallback nötig.
- **Datei-Inhalte (Task-Datei, `**Extern:**`-Zeile, Plan-Suche) über die
  `Read`/`Glob`-Tools** ermitteln statt über `grep`/`find`/`ls`. Die Tools
  prompten nie; die Auswertung (Regex auf `**Extern:**`, `done/` ausfiltern)
  passiert im Modell.

## Ablauf

1. **Stand prüfen.**

   `git status --porcelain` als **eigenständigen** Befehl ausführen (nicht
   mit dem Lesen von `commit.local.md` o.ä. via `&&`/`||` verketten — siehe
   „Permission-schonend arbeiten").

   Aufschlüsseln in (a) staged und (b) unstaged.

2. **Was committen?**

   - **Mit `-m`** (Sammel-Commit, z.B. aus `task-execute`): **alle**
     Änderungen committen, egal ob staged oder unstaged. Zuerst sensible
     Pfade prüfen (Liste unten) — Treffer → **Abbruch** mit Warnung (keine
     Teil-Commits). Sonst alle übrigen Pfade stagen (`git add <pfad>`) und
     kurz ausgeben, was gestaged wurde. Weiter mit Schritt 3.
   - **Nur staged**: weiter mit Schritt 3.
   - **Nur unstaged**: **Sensible Pfade prüfen**: `.env*`, `*credentials*`,
     `*.pem`, `*.key`, `*.p12`, `*.local.json`, `*.token`. Treffer →
     **Abbruch** mit Warnung (keine Teil-Commits). Sonst jede Datei einzeln
     stagen (`git add <pfad>`) und kurz ausgeben, was gestaged wurde.
     **Alle anderen Dateien gehören in den Commit** — auch `.plan.md`,
     Task-Dateien und andere Projekt-Dateien. Keine eigenen Ausschluss-Regeln
     erfinden.
   - **Beides (staged und unstaged)**: nur staged committen, unstaged
     bleibt unangetastet. Kurz ausgeben, dass unstaged Dateien
     übersprungen werden.

3. **Subject formulieren.**

   - **Mit `-m <subject>`** (siehe „Argumente"): das übergebene Subject als
     Vorlage nehmen — **nicht** aus dem Diff neu ableiten —, es aber in die
     laut „Projekt-Konfiguration" ermittelte Sprache bringen (Default
     Englisch; bei abweichender Sprache umformulieren).
   - **Ohne `-m`**: **Imperativ, knapp** aus `git diff --staged` ableiten
     — in der laut „Projekt-Konfiguration" ermittelten Sprache (Default
     Englisch).
   - In beiden Fällen: Subject inkl. Prefix/Suffix soll möglichst
     ≤ 72 Zeichen bleiben. Falls länger: eigenständig kürzen.
   - Format nach Regeln oben zusammensetzen.
   - Geplanten Commit-Befehl als Info ausgeben, z.B.:
     `→ git commit -m "ABC-123: Add watering endpoint (#42)"`

4. **Commit ausführen.**

   - **Keine** Hook-Skips (`--no-verify`, `--no-gpg-sign`).
   - **Kein** `--amend`.
   - Bei Hook-Fehler: melden, was schiefging — **kein** automatischer
     erneuter Commit-Versuch.

5. **Bestätigung.**

   > Commit `<short-sha>` angelegt: `<Subject>`

## Hinweise

- **Ein Commit pro Skill-Aufruf.** Mehrere logische Einheiten vorher
  selbst trennen (`git add -p` etc.) und `/commit` mehrfach aufrufen.
- Auf Branches ohne `task/`-Schema und ohne erkennbaren offenen Plan:
  Subject ohne Prefix/Suffix — der Skill funktioniert dort.
