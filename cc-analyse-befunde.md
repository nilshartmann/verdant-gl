# Claude-Code-Kostenanalyse — Befunde (ohne Maßnahmen)

> Reines Analyse-Ergebnis als Arbeitsgrundlage. Enthält bewusst **keine Lösungsvorschläge**;
> Verbesserungen werden mit Kenntnis der jeweiligen Projekt-/Skill-Struktur separat erarbeitet.

## Methodik und Datenbasis

Analysiert wurden die lokalen Claude-Code-Session-Logs (`~/.claude/projects/*/  *.jsonl`)
der Projekte **patientenportal** (21.05.–10.06.2026, 148 Sessions inkl. 1 Worktree) und
**paula** (12.05.–02.06.2026, 59 Sessions inkl. 16 Worktrees), ergänzt um ccusage-Reports
(Kosten je Modell und Projekt).

Zentrale Metrik: **Kontext-Exposition** einer gelesenen Datei = geschätzte Tokens des
Tool-Ergebnisses × Anzahl der danach noch folgenden Assistant-Turns derselben Session.
Sie misst nicht die Erstlesung, sondern was eine Datei über die Session-Restlaufzeit an
Cache-Reads nach sich zieht.

**Kalibrierungs-Hinweis:** Die aus den Logs aufsummierten Token-Werte liegen etwa beim
Doppelten der ccusage-Werte (Claude Code schreibt pro Assistant-Nachricht mehrere
Log-Snapshots; ccusage dedupliziert nach Message-ID, das Analyse-Skript nicht).
Alle **Verhältnisse, Anteile und Vergleiche** sind davon unberührt; absolute Dollar-Angaben
unten sind auf die ccusage-Werte kalibriert.

## Kostenmechanik (Grundlage für alle Befunde)

- Abrechnung pro Turn: Der gesamte bisherige Sessionkontext (Präfix + Verlauf + gelesene
  Inhalte) wird bei jedem Turn erneut als Cache-Read gelesen (~10 % des Input-Preises).
  Neue Inhalte werden als Cache-Write geschrieben.
- **Die Writes laufen praktisch vollständig über den 1-Stunden-Cache** (patientenportal:
  55,7 M von 55,7 M; paula: 31,6 M von 31,6 M) und kosten damit 2× Input-Preis statt 1,25×.
  Das passt zum interaktiven Arbeitsmuster mit Pausen > 5 Minuten und ist per se kein Defekt.
- Folge der Mechanik: Verlaufskosten wachsen näherungsweise **quadratisch** mit der
  Sessionlänge (jeder Turn liest den gesamten bisherigen Verlauf).

## Kostenstruktur (kalibriert)

| | patientenportal | paula |
|---|---:|---:|
| Gesamtkosten (ccusage, Analysezeitraum) | ~$600 | ~$306 |
| Output-Tokens (dedupliziert ~½ der Log-Summe) | ~6,6 M | ~3,6 M |
| Output pro Assistant-Turn | ~1.040 tok | ~1.014 tok |

Zusammensetzung der Cache-Reads (Anteile aus den Logs, in beiden Projekten ähnlich):

| Block | patientenportal | paula |
|---|---:|---:|
| Konversationsverlauf (v. a. eigener Output, Tool-Ausgaben) | ~65–70 % | ~65 % |
| Gelesene Dateien (Read + MCP) | ~18 % | ~22 % |
| Statischer Präfix (System-Prompt, CLAUDE.md, Tool-Definitionen) | ~13 % | ~13 % |

Der initiale Präfix liegt bei ~11–13k Tokens pro Session (Median; Minimum ~5–7k).

## Gelesene Dateien: Verteilung nach Kategorie

Kontext-Exposition der Read-/MCP-Zugriffe:

| Kategorie | patientenportal | paula |
|---|---:|---:|
| tasks-plans (`docs/`) | **112,0 M (54 %)** | 41,9 M (26 %) |
| java-backend | 82,8 M (40 %) | **91,4 M (57 %)** |
| frontend | ~0 (2 Reads, 391 tok) | 21,7 M (14 %) |
| claude-config | 4,2 M | 0,7 M |
| dependencies-generated | 0,2 M | 0,05 M |
| other | 6,8 M | 4,1 M |

Befunde daraus:

- **Greenfield vs. Bestand unterscheiden sich im Profil deutlich:** Im Greenfield-Projekt
  (patientenportal) ist die größte gelesene Kategorie die eigene Plan-/Doku-Ablage; im
  Bestandsprojekt (paula) dominiert das Lesen von Bestandscode.
- **Lock-Dateien, node_modules, Build-Output spielen keine Rolle** (< 10 k Tokens Erstlesung
  in beiden Projekten zusammen). Klassische Deny-Regeln gegen solche Pfade hätten im
  Analysezeitraum unter $0,10 gespart.
- Das Angular-Frontend des patientenportals wurde faktisch nie gelesen (2 Zugriffe).
- Durchschnittlicher Expositions-Multiplikator (Exposition ÷ Erstlesungs-Tokens):
  patientenportal 88×, paula 155× — jeder gelesene Token wurde im Schnitt so oft wiedergelesen.

## Heißeste Einzeldateien (Exposition)

**patientenportal:**

| Datei | Exposition | Reads | Sessions |
|---|---:|---:|---:|
| `backend/.../pvs/PvsOfficeSimulator.java` | 16,9 M | 146 | 36 |
| `docs/offene-fragen.md` | 9,1 M | 88 | 34 |
| `docs/manual-tests/viewer/viewer.js` | 6,6 M | 89 | 9 |
| `docs/architektur.md` | 4,9 M | 100 | 28 |
| `docs/pvs-rabbitmq.html` | 3,8 M | 106 | 8 |
| `docs/roadmap.md` | 2,9 M | 110 | 43 |

Kontext vom Projektinhaber: Simulator ist zentral und wird mit fast jedem Feature angepasst;
`viewer.js` und `pvs-rabbitmq.html` sind aktiv und komplex; die drei `docs/*.md` sind
lebende Dokumente.

**paula:** Acht der Top-10-Dateien gehören zum Stripe-Umfeld (Service, Adapter, Controller,
Tests, `stripe-test-tools.tsx` mit 9,4 M / 125 Reads / 10 Sessions). Auffällig:
`implementation-plan-invoices.md` erreichte mit nur 2 Reads 6,0 M Exposition — früh in sehr
langen Sessions gelesen. (Vom Projektinhaber als bewusstes Ausreizen der Grenzen eingeordnet.)

## Session-Profile

| | patientenportal | paula |
|---|---:|---:|
| Sessions | 148 | 59 |
| Assistant-Turns: Median / Max | 71 / 425 | 52 / 725 |
| Finale Kontextgröße: Median / p90 / Max | 100k / 181k / 436k | 86k / 173k / 487k |
| Sessions mit finalem Kontext > 150k | 25 (17 %) | 9 (15 %) |
| Kompaktierungs-Ereignisse | 32 (in 11 Sessions) | 25 (in 7 Sessions) |

Workflow-Kontext (vom Projektinhaber, patientenportal): Features werden mit Opus geplant
(Ergebnis: Plan-Datei) und i. d. R. mit Sonnet umgesetzt; Plan-Sessions werden teils lang,
und in Umsetzungs-Sessions wird teils nachgearbeitet, wodurch Sessions weiter wachsen.

## Tool-Nutzung

- patientenportal: Read 2.007×, Bash 2.641×, Edit 1.384×, Write 466×, Agent (Subagent) 58×.
  Write/Edit-Payloads zusammen ~0,8 M Tokens (Log-Summe) — klein gegenüber dem Gesamt-Output;
  der Großteil des Outputs ist Reasoning/Erklärung, nicht Code-Payload.
- paula: Read 908×, Bash 1.851×, Edit 850×, Write 151×, Agent 29×.
- Größte Bash-Einzelausgaben ~5–7,5k Tokens (Maven-Läufe, breite Greps, `pnpm check`) —
  relevant, aber kein dominanter Block.
- JetBrains-MCP (`mcp__idea__*`): 33 Aufrufe (patientenportal) bzw. 40 (paula) mit insgesamt
  wenigen hundert Tokens Ergebnis — aktive Nutzung minimal. Der passive Präfix-Beitrag der
  Tool-Definitionen konnte nicht isoliert gemessen werden (Skript-Bug: Flag suchte
  `mcp__jetbrains`, Tools heißen `mcp__idea__`).
- `mcp__idea__get_file_problems` wurde 11× aufgerufen, obwohl die CLAUDE.md des
  patientenportals die Nutzung untersagt (Aufrufe vermutlich vor dem Eintrag; zeitlich
  nicht verifiziert). Genereller Befund: CLAUDE.md-Anweisungen wirken weich.
- Subagenten wurden genutzt (58/29 Läufe); deren Sidechain-Usage war in den Logs nicht
  über das `isSidechain`-Feld identifizierbar.

## Einordnung der Blöcke nach Kostenrelevanz

1. Konversationsverlauf (≈ ⅔ der Cache-Reads) — Treiber: Sessionlänge, quadratisches Wachstum.
2. Gelesene Dateien (~18–22 %) — Treiber: wenige heiße Dateien (s. o.), v. a. `docs/`-Inhalte
   (patientenportal) bzw. Bestandscode im Stripe-Umfeld (paula).
3. Statischer Präfix (~13 %) — Treiber: Root-CLAUDE.md + Tool-/MCP-Definitionen, zahlt in
   jedem Turn jeder Session ein.
4. Cache-Write-Aufschlag durch 1h-Cache — strukturell bedingt, Größenordnung ~$120 über
   beide Projekte gegenüber dem 5-Minuten-Satz; steht vermiedenen Komplett-Neuschreibungen
   nach Pausen gegenüber.
