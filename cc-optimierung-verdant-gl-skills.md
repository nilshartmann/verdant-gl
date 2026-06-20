# Claude-Code-Kostenoptimierung: Workflow-Skills (verdant-gl)

> Übergabe-Dokument. Basis: Kostenanalyse der Claude-Code-Session-Logs zweier Projekte
> (siehe `cc-analyse-befunde.md`), Maßnahmen anschließend gegen die verdant-gl-Architektur
> geprüft und angepasst. **Alle Entscheidungen sind gefallen — dies ist eine
> Umsetzungs-Session.** Zuerst die betroffenen Dateien lesen und die Änderungen konsistent
> in deren vorhandene Struktur und Tonalität einarbeiten — nicht parallel neu erfinden.
>
> Betroffene Dateien: `.claude/skills/task-plan/SKILL.md`,
> `.claude/skills/task-execute/SKILL.md`, `templates/handoff.md`, danach `docs/design.md`
> und `README.md` nachziehen.
>
> Wichtig: Die Skills laufen in mehreren Zielprojekten (Spring-Backend, React, Workshops) —
> alle Skill-Formulierungen müssen **generisch** sein, keine Projekt-Spezifika.

## Der Befund, der diese Änderungen motiviert (Kurzfassung)

- ~65–70 % der Cache-Read-Kosten entstehen durch den **Konversationsverlauf selbst**
  (v. a. Claudes eigener Output); Verlaufskosten wachsen näherungsweise **quadratisch**
  mit der Sessionlänge. Median 71 Assistant-Turns pro Session, Ausreißer bis 425.
- Typisches Muster: Session ist eigentlich fertig, dann wird „noch kurz nachgearbeitet" —
  aus 40 Turns werden 100.
- Früh gelesene Dateien werden im Schnitt ~100× wiedergelesen (Expositions-Multiplikator
  88×/155×) — die Plan-Datei ist in jeder Execute-Session so eine heiße Datei.
- ~1.000 Output-Tokens pro Turn, Großteil Reasoning/Erklärung, nicht Code.
- Statischer Präfix ~11–13k Tokens pro Session → jede zusätzliche Session hat Fixkosten;
  Session-Splitting lohnt erst ab spürbarer Sessionlänge.
- Weiche Prosa-Anweisungen (z. B. in CLAUDE.md) werden erfahrungsgemäß übergangen →
  Verhalten deterministisch bauen, wo möglich, und an der operativ wirksamen Stelle
  verankern.

Gegenstrategie: **Plan-Datei als externalisiertes Gedächtnis.** Stand in die Datei,
Session an Abschnittsgrenzen beenden, Wiedereinstieg über die Datei.

## Maßnahmen

### 1. `/task-plan`: Stand-Abschnitt deterministisch anlegen

Die Plan-Datei erhält einen dritten Abschnitt `## Stand`. **Nicht** vom Plan-Agenten
generieren lassen (Briefing unverändert lassen, Agent liefert weiter nur `## Plan` +
`## Handoff`), sondern in **Schritt 6** beim Schreiben der Datei vom Skill deterministisch
anhängen — fester Boilerplate:

```markdown
## Stand

**Erledigt:** —
**Nächster Schritt:** Schritt 1
**Entscheidungen & Abweichungen:** —
```

Bedeutung der Felder (gehört als knappe Erläuterung in den Skill, wird von
`/task-execute` gepflegt):
- **Erledigt:** abgehakte Schritte, **hart: eine Zeile pro Schritt** (die Plan-Datei
  liegt in jeder Execute-Session dauerhaft im Kontext — jeder Token hier wird ~100×
  wiedergelesen).
- **Nächster Schritt:** der konkrete Wiedereinstiegspunkt.
- **Entscheidungen & Abweichungen:** je 1–2 Sätze, **nur** was eine spätere Session
  wissen muss.

Zusätzlich in **Schritt 2** (existierender Plan): Wenn der vorhandene Plan einen
`## Stand` mit erledigten Schritten enthält, vor dem Überschreiben deutlich warnen —
ein Re-Plan vernichtet sonst den dokumentierten Fortschritt.

### 2. `/task-plan`: lange Klärungsphase entlasten (Minimal-Variante)

In verdant-gl entsteht der Plan in einem Schuss im Subagenten (eigener
Wegwerf-Kontext) — lang wird in der Hauptsession nur die **Klärungsphase**
(Schritt 4b). Dort ergänzen: Zieht sich die Klärung (Richtwert: Kernfragen sind
beantwortet, Diskussion dreht sich um Details), die bereits geklärten Punkte in den
`## Kontext / Hintergrund`-Abschnitt der **Task-Datei** schreiben und dem Nutzer
anbieten, mit frischer Session auf Basis der Datei weiterzumachen. Mehr nicht — keine
Plan-Entwurf-Persistierung, es gibt zu diesem Zeitpunkt keinen Entwurf.

### 3. `/task-execute`: Checkpoint-Verhalten (Kernänderung)

Drei Bausteine, verankert an **zwei** Stellen — im Skill (gilt auch für Alt-Pläne ohne
aktualisierten Handoff-Prompt) **und** im Prompt-Block von `templates/handoff.md`
(dort je ein Satz, denn ab Schritt 4 arbeitet die Session nach diesem Prompt):

- **Stand nach jedem Schritt aktualisieren:** Nach jedem abgeschlossenen Plan-Schritt
  den `## Stand` der Plan-Datei per Edit aktualisieren — nicht erst am Session-Ende.
  Der Stand muss jederzeit einen Wiedereinstieg erlauben (Abbruch, Kompaktierung).
  Abweichungen vom Plan und unterwegs getroffene Entscheidungen knapp unter
  *Entscheidungen & Abweichungen* festhalten.
- **Session an Abschnittsgrenzen schneiden:** Nach Abschluss eines zusammenhängenden
  Abschnitts (mehrere Schritte, Feature-Teil fertig, Tests grün) **und** wenn die
  Session bereits spürbar lang ist (Richtwert: ~20–30 Turns oder mehr — bei kurzen
  Sessions lohnt das Splitten wegen der Präfix-Fixkosten nicht): dem Nutzer aktiv
  vorschlagen, den Abschnitt mit `/commit <id> -m "<subject>"` zu committen, die
  Session zu beenden und für den nächsten Abschnitt frisch zu starten — Wiedereinstieg:
  neue Session, `/task-execute <id>`, der Stand führt zum nächsten Schritt. (Der
  Commit-Vorschlag an der Abschnittsgrenze ergänzt den bestehenden End-Vorschlag,
  ersetzt ihn nicht; „Kein Auto-Commit" bleibt — es ist ein Vorschlag.)
- **Wiedereinstieg über den Stand:** Beim Start (in Schritt 2, nach dem Lesen der
  Plan-Datei) zuerst den `## Stand` auswerten und den Wiedereinstiegspunkt kurz
  bestätigen, statt den Plan neu zu erarbeiten. Fallback: kein `## Stand` vorhanden
  (Alt-Plan) → bei Schritt 1 beginnen.

### 4. `/task-execute`: Nacharbeits-Modus (statt eines fünften Skills — Entscheidung gefallen)

- **Schritt 1 (Plan-Datei finden):** Suche um `done/` erweitern — erst ohne `done/`
  suchen, bei keinem Treffer zusätzlich in `done/`. Treffer in `done/` → Hinweis
  „Task ist archiviert", dann normal weiter.
- **Nacharbeits-Modus:** Zeigt der `## Stand`, dass alle Plan-Schritte erledigt sind
  (oder liegt der Plan in `done/`), nicht abbrechen, sondern fragen: „Task #<id> ist
  laut Stand vollständig umgesetzt. Was soll nachgearbeitet werden?" — Task, Plan und
  Stand sind dann bereits als Kontext geladen; der Nutzer beschreibt die Nacharbeit im
  Freitext. Verifikation und Commit-Abschluss wie bei normalen Schritten.
- Durchgeführte Nacharbeiten als je eine knappe Zeile im `## Stand` dokumentieren
  (unter *Erledigt*, z. B. „Nacharbeit: <was>").
- **Schluss-Ausgabe:** Hinweis ergänzen, dass Nacharbeiten und Folgeideen **nicht in
  dieser Session** erfolgen sollen, sondern in einer frischen Session via
  `/task-execute <id>` (oder als neuer Task via `vc-task-new`) — am Session-Ende ist
  der Kontext am teuersten.

### 5. Knapper Output in Execute-Sessions

Je eine Zeile in den Operating-Teil von `/task-execute` **und** in den Prompt-Block
von `templates/handoff.md`: Statusmeldungen knapp halten, keine ausführlichen
Erklärungen zu unstrittigen Schritten — der eigene Output ist der größte
Verlaufskosten-Block.

### 6. Beide Skills: Lese-Disziplin

- **`/task-plan`:** Im Plan-Agent-Briefing den bestehenden Absatz
  „Exploration — bevorzugte Werkzeuge" um 2–3 Sätze Lese-Disziplin ergänzen: Symbole
  und Verwendungsstellen zuerst per Grep suchen, dann nur Trefferdateien bzw. relevante
  Abschnitte lesen; große Dateien nicht vollständig lesen, wenn Abschnitte reichen.
  (Kein Subagenten-Hinweis hier — der Plan-Agent *ist* bereits die ausgelagerte
  Exploration.)
- **`/task-execute`:** Gleiche Lese-Disziplin als kurzer Absatz; zusätzlich:
  explorative Fragen über die Codebasis („wo wird X verwendet", „wie hängt Y
  zusammen") an einen Subagenten delegieren, damit die Exploration nicht dauerhaft
  den Hauptkontext belastet.

### 7. Kleinkram in `/task-execute` (im selben Zug fixen)

- Tippfehler `/tapwdsk-plan` → `/task-plan` (Abschnitt „Bei Unklarheiten anhalten").
- Schritt-Nummerierung repariert (springt aktuell 4 → 6 → 7).

## Danach: Doku nachziehen

- **`docs/design.md`:** Plan-Datei-Format um `## Stand` ergänzen; neuen
  Designentscheidungs-Abschnitt „Stand-Abschnitt als Session-Checkpoint" mit
  Begründung (Befund-Kurzfassung oben) inkl. der Entscheidungen „Stand deterministisch
  vom Skill statt vom Plan-Agenten" und „Nacharbeits-Modus statt fünftem Skill";
  Zeile in der Entscheidungs-Übersichtstabelle ergänzen. Bestehende Drift im
  Handoff-Beispiel („Commit nach jedem Schritt" vs. heutiges Template) bei der
  Gelegenheit korrigieren.
- **`README.md`:** Workflow-Beschreibung prüfen und um den Mehr-Session-Zyklus
  (Stand, Wiedereinstieg, Nacharbeits-Modus) ergänzen, wo sie davon erzählt.
- Skill-Frontmatter (`description`) prüfen — bei `/task-execute` ggf. um
  Wiedereinstieg/Nacharbeit ergänzen (CLAUDE.md-Konvention).

## Leitplanken

- **Kompakt bleiben:** Skills zahlen nach dem Laden in jeden Folge-Turn ein. Alle
  Ergänzungen zusammen deutlich unter 100 zusätzliche Zeilen über alle Dateien.
- **Generisch formulieren:** keine Projektnamen, keine projektspezifischen Pfade
  oder Konventionen in den Skills.
- **Bestehende Struktur respektieren:** Formulierungen, Gliederung, Template-Syntax
  der vorhandenen Dateien übernehmen; Schritt-Logik von `/task-plan` (insb.
  Briefing-Aufbau) nicht umbauen — nur die genannten Stellen ergänzen.

## Arbeitsweise für diese Session

Reihenfolge: betroffene Dateien lesen → Maßnahmen 1–7 umsetzen → Doku nachziehen →
kurze Diff-Zusammenfassung zeigen → committen (Commit-Stil wie in der Historie dieses
Repos: deutsch, knapp, Imperativ; kein Co-Authored-By, kein Claude-Hinweis). Optionaler
E2E-Test laut CLAUDE.md gegen `~/develop/verdant-gl-test/` kann der Nutzer danach
anstoßen. Danach ist diese Session fertig (`/clear`). Dieses Übergabe-Dokument und
`cc-analyse-befunde.md` nicht committen.
