---
description: "Commit mit Task-ID-Prefix anlegen (#<id>: <subject>)"
argument-hint: "[<task-id>]"
---

# /commit

Erstellt einen Single-Line-Commit. Subject-Format: `#<id>: <Subject>`,
englisch, Imperativ. **Kein Body, kein `Co-Authored-By`-Footer, kein
Claude-Hinweis.**

**Wo ausführen:** überall im Repo — Working-Branch `work`, Per-Task-Branch
oder Worktree. Ohne Task-Kontext (z.B. auf `main`) Commit ohne Prefix.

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
   - Bei keinem Plan und keinem ID-Branch: Commit **ohne** Prefix.

ID-Normalisierung für das Subject: führende Nullen entfernen
(`$((10#$ID))` ergibt z.B. `42` aus `0042`).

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

   - **Englisch, Imperativ, knapp** (ca. 50–60 Zeichen) aus
     `git diff --staged` ableiten.
   - Format: `#<id>: <Subject>` (mit erkannter ID) oder `<Subject>`
     (ohne ID).

4. **Bestätigen.** Geplanten Befehl zeigen:

   ```
   git commit -m "#42: Add watering endpoint"
   ```

   Fragen:
   > Commit so anlegen? (j/edit/n)

   - **j**: ausführen.
   - **edit**: User formuliert das Subject neu, dann Commit mit neuer
     Version.
   - **n**: Abbruch ohne Commit.

5. **Commit ausführen.**

   ```bash
   git commit -m "<Subject>"
   ```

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
  Subject ohne Prefix — der Skill funktioniert dort.
