---
description: "Doku gegen Code-Änderungen abgleichen, Inkonsistenzen vorschlagen"
---

# /docs-update

Hält die Projekt-Doku (`README.md`, `CLAUDE.md`) konsistent zum Code.
Erkennt Drift gegenüber `main`, schlägt konkrete Edits vor, wendet sie
nach Bestätigung an. **Kein Auto-Commit** — Staging und Commit-Botschaft
bleiben beim User.

**Wo ausführen:** überall im Repo. Der Skill erkennt den Modus selbst.

## Modus-Erkennung

1. **Working-Branch `work` oder `task/<id>-<slug>`** (per
   `git rev-parse --abbrev-ref HEAD`):
   - Diff-Quelle: `git diff main..HEAD` (committet) **plus** `git diff`
     (Working-Tree).
   - Falls `origin/main` als Remote existiert, vorher
     `git fetch origin main --quiet` und gegen `origin/main..HEAD`
     diffen.
2. **Direkt auf `main` oder anderem Branch ohne Task-Bezug**:
   - Diff-Quelle: nur Working-Tree-Änderungen (`git diff HEAD`).
3. **Kein Diff vorhanden**:
   - Fragen: "Kein Diff. **Cold-Read** — `README.md` und `CLAUDE.md`
     gegen den aktuellen Repo-Zustand prüfen?" Bei Ja: weiter mit
     Cold-Read (siehe unten), Quelle = aktueller Stand statt Diff.

## Heuristik — Trigger → zu prüfende Doku

| Code-Änderung | Doku zu prüfen | Worauf achten |
|---|---|---|
| Build-Deskriptor (`package.json` scripts, `Makefile`, `pom.xml`, …) | `README.md`, `CLAUDE.md` | Build-/Verify-Befehle, Tool-Versionen |
| Neue/entfernte Quellpfade oder Module (laut CLAUDE.md) | `CLAUDE.md` | Strukturübersicht, Modulbeschreibungen |
| `compose.yaml`, `Dockerfile` | `README.md` | Setup-Voraussetzungen (DB, Services, …) |
| `.claude/skills/**` (neu/gelöscht/umbenannt) | `CLAUDE.md`, `README.md` | Skill-Aufzählungen |
| `.verdant-gl/scripts/**` (neu/gelöscht) | `CLAUDE.md`, `README.md` | Script-Aufzählungen, Usage-Hinweise |

## CLAUDE.md schlank halten

`CLAUDE.md` so schlank wie möglich halten. Keine Redundanzen, um Drift
zu vermeiden.

- Nur Informationen aufnehmen, die **nicht** aus anderen Artefakten
  (`README.md`, Source-Code, Build-Deskriptoren) ableitbar sind — oder
  die dort nur mit erheblichem Aufwand zu finden wären.
- Bei **Cold-Read** aktiv prüfen: Enthält `CLAUDE.md` Informationen,
  die direkt aus `README.md` oder dem Code ableitbar sind? → Entfernung
  vorschlagen.

## Ablauf

1. **Diff laden.** Modus bestimmen, dann `git diff --name-only` und für
   die kategorisierten Pfade `git diff <pfad>` für Inhalt.

2. **Treffer kategorisieren.** Geänderte Dateien den Heuristik-Zeilen
   zuordnen. Bei keinem Treffer: "Keine doku-relevante Änderung
   erkannt." — Ende.

3. **Doku lesen und abgleichen.** Pro betroffene Doku-Datei:
   - Datei via `Read` einlesen.
   - Inhalt gegen den Code-Diff abgleichen. Beispiele:
     - `package.json` `"check"` → `"verify"` umbenannt: alle Vorkommen
       des alten Script-Namens.
     - Neue Komponente / neuer Quellpfad (laut CLAUDE.md):
       Struktur-/Modulübersicht.

4. **Befunde komprimiert anzeigen.** Format pro Befund:

   ```
   [Datei] Zeile/Abschnitt
     Doku sagt: …
     Code sagt: …
     Vorschlag: <konkreter Edit>
   ```

   Bei vielen Befunden gruppieren nach Doku-Datei.

5. **Bestätigen.** Pro Datei (oder als Block bei kleinen Änderungen):
   > Soll ich diese Edits anwenden?

6. **Anwenden.** Nach Zustimmung pro Datei `Edit`-Calls absetzen.

7. **Zusammenfassung.**
   - Geändert: `<file>`, `<file>` …
   - Übersprungen (mit Grund): …
   - Hinweis: "Doku-Änderungen sind ungestaged — wenn sie zum aktuellen
     Task gehören, mit committen, bevor `vc-task-finish` läuft."

## Cold-Read-Modus

Wenn Modus 3 aktiv ist und der User zustimmt:

- Lies `README.md` und `CLAUDE.md`.
- Lies relevante Code-Stellen (genaue Pfade laut `CLAUDE.md`):
  Build-Deskriptoren, Hauptquellpfade, `.claude/skills/`,
  `.verdant-gl/scripts/`.
- Befunde wie in Schritt 4 zeigen, weiter ab Schritt 5.

Cold-Read ist langsamer — nur ausführen, wenn explizit gewünscht.

## Hinweise

- **Niemals committen oder pushen.** Nur Edits anwenden.
- **Nicht eigenmächtig Doku umstrukturieren.** Punktuelle Änderungen,
  nicht "ich räume den Abschnitt mal komplett um".
- **Bei Zweifeln den User fragen** — z.B. wenn unklar ist, ob ein neues
  Modul Teil der öffentlichen Architektur ist.
