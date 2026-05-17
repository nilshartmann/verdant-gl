---
description: "Commit mit Extern-Ref-Prefix und interner ID-Suffix anlegen"
argument-hint: "[<task-id>]"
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
**Vor Schritt 3** lesen, falls vorhanden; sonst Defaults verwenden:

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

## Task-ID ermitteln

Reihenfolge bis zur ersten gefundenen ID:

1. **Argument `$ARGUMENTS`** — wenn nicht leer und numerisch, verwenden.
2. **Branch-Name** — `git rev-parse --abbrev-ref HEAD`:
   - Schema `task/<id>-<slug>` → `<id>` extrahieren.
3. **Working-Branch (`work`) oder anderer Branch ohne ID:**
   - In `docs/tasks/` und `docs/features/*/tasks/` nach `*.plan.md`
     suchen (ohne `done/`). Wenn **genau eine** offene `.plan.md`
     existiert: deren ID nehmen, kurz bestätigen lassen
     (`Task #<id> erkannt — fortfahren? (j/n)`).
   - Bei mehreren offenen Plänen: User fragen
     (`Mehrere offene Tasks (#<a>, #<b>, …) — welche ID? `).
   - Bei keinem Plan und keinem ID-Branch: Commit **ohne** Prefix/Suffix.

ID-Normalisierung für das Subject: führende Nullen entfernen
(`$((10#$ID))` ergibt z.B. `42` aus `0042`).

## Extern-Refs ermitteln

Sobald eine Task-ID feststeht: zugehörige Task-Datei lesen
(`docs/tasks/<id>-*.md` oder `docs/features/*/tasks/<id>-*.md`, ohne
`done/`).

In der Datei die Zeile `**Extern:** …` suchen und alle Matches des
Regex `[A-Z][A-Z0-9]+-[0-9]+` extrahieren (Jira-Format).

- **Kein Match** (Zeile fehlt, leer oder ungültig): nur interne ID
  verwenden.
- **Genau ein Match**: als Subject-Prefix verwenden.
- **Mehrere Matches**: erster als Subject-Prefix, restliche
  kommagetrennt im `Refs:`-Trailer im Body.

## Ablauf

1. **Stand prüfen.**

   ```bash
   git status --porcelain
   ```

   Aufschlüsseln in (a) staged und (b) unstaged.

2. **Was committen?**

   - **Nur staged**: weiter mit Schritt 3.
   - **Nur unstaged**: Liste zeigen, fragen:
     > Diese Dateien stagen und committen? (j/n)

     Bei "j" jede Datei explizit `git add <pfad>` (nicht `git add -A`,
     nicht `git add .`). **Sensible Pfade ausschließen**: `.env*`,
     `*credentials*`, `*.pem`, `*.key`, `*.p12`, `*.local.json`,
     `*.token`. Treffer → warnen, **nicht** stagen, User entscheiden
     lassen. Bei "n": Abbruch.
   - **Beides**: Aufschlüsselung zeigen, fragen:
     > Nur die staged Files committen oder auch unstaged dazu? (s/all)

3. **Subject formulieren.**

   - **Imperativ, knapp** aus `git diff --staged` ableiten — in der
     laut „Projekt-Konfiguration" ermittelten Sprache (Default Englisch).
   - Subject inkl. Prefix/Suffix soll möglichst ≤ 72 Zeichen bleiben.
     Falls länger: User um kürzere Variante bitten.
   - Format nach Regeln oben zusammensetzen.

4. **Bestätigen.** Geplanten Befehl zeigen, z.B.:

   ```
   git commit -m "ABC-123: Add watering endpoint (#42)"
   ```

   Bei mehreren Extern-Refs mit Trailer:

   ```
   git commit -m "ABC-123: Add watering endpoint (#42)" -m "Refs: ABC-124, ABC-125"
   ```

   Fragen:
   > Commit so anlegen? (j/edit/n)

   - **j**: ausführen.
   - **edit**: User formuliert das Subject neu, dann Commit mit neuer
     Version.
   - **n**: Abbruch ohne Commit.

5. **Commit ausführen.**

   - **Keine** Hook-Skips (`--no-verify`, `--no-gpg-sign`).
   - **Kein** `--amend`.
   - Bei Hook-Fehler: melden, was schiefging — **kein** automatischer
     erneuter Commit-Versuch.

6. **Bestätigung.**

   > Commit `<short-sha>` angelegt: `<Subject>`

## Hinweise

- **Ein Commit pro Skill-Aufruf.** Mehrere logische Einheiten vorher
  selbst trennen (`git add -p` etc.) und `/commit` mehrfach aufrufen.
- Auf Branches ohne `task/`-Schema und ohne erkennbaren offenen Plan:
  Subject ohne Prefix/Suffix — der Skill funktioniert dort.
