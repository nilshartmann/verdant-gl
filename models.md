# Modellkatalog — verdant-gl

Kandidaten-Pool für die Modellwahl in `/task-plan`. **Manuell gepflegt** — die
einzige Quelle der Wahrheit für Modell-IDs und Kosten im Projekt. Kommt ein
neues Modell dazu oder ändern sich Preise: hier pflegen, sonst nirgends.

Im Master-Repo liegt die Datei als `models.md` im Root; `install.sh` verteilt sie
nach `.verdant-gl/models.md`.

## Verfügbare Modelle

Kosten in USD pro 1 Mio. Tokens (In = Input, Out = Output). Stand: 2026-09-04.

| Modell-ID           | Tier    | In $/MTok | Out $/MTok | Kontext | Profil |
| ------------------- | ------- | --------- | ---------- | ------- | ------ |
| `claude-haiku-4-5`  | leicht  | 1         | 5          | 200K    | Schnell und günstig. Für mechanische Schritte nach klarer Spec. Kennt **keine** Effort-Stufen — `--effort` entfällt in der Kommandozeile. |
| `claude-sonnet-5`   | stark   | 2         | 10         | 1M      | Nahe Opus-Qualität bei Coding/Agentik, per Token deutlich günstiger als die Opus-Modelle. Neuer Tokenizer (~30 % mehr Tokens), adaptives Thinking per Default an → Effektivkosten liegen über dem Sticker. |
| `claude-opus-4-8`   | stark   | 5         | 25         | 1M      | Vorgänger von Opus 5, weiterhin verfügbar und tauglich. Höchste Autonomie bei Langhorizont-/Wissensarbeit. Thinking **nicht** per Default an — explizit setzen. |
| `claude-opus-5`     | stark   | 5         | 25         | 1M      | Wie Opus 4.8 zum selben Preis, aber deutlich stärker bei agentischem Coding und Langhorizont-Arbeit. Thinking per Default an; `low`/`medium` sind hier ungewöhnlich stark, also Effort-Stufe bewusst wählen statt reflexhaft hoch. |
| `claude-fable-5-1`  | maximal | 10        | 50         | 1M      | Stärkstes Modell, für die anspruchsvollste Denkarbeit. Premium-Preis — bei einem detaillierten Plan praktisch nie die richtige Wahl. |

*Opus 4.8 vs. Opus 5:* identischer Preis, identisches Kontextfenster. Bei
gleichem Sticker gilt die Fähigkeits-Regel der Heuristik → im Opus-Tier ist
**Opus 5 die Vorgabe**. Opus 4.8 nur wählen, wenn ein Grund dafür spricht (z. B.
eine laufende Task, deren Verhalten auf 4.8 kalibriert ist).

*Nicht gelistet:* `claude-sonnet-4-6` (3/15) und `claude-fable-5` (10/50) laufen
weiter, sind aber in ihrem Tier jeweils vom Nachfolger abgelöst — teurer bzw.
gleich teuer bei geringerer Fähigkeit. Sie kommen nur in Frage, wenn eine Task
ausdrücklich auf ihnen kalibriert ist.

## Auswahl-Heuristik

Bewerte die **Rest-Schwierigkeit der Ausführung gegeben den Plan**, nicht die
abstrakte Task-Komplexität — ein guter, detaillierter Plan senkt die Anforderung
ans Ausführungsmodell erheblich, weil die anspruchsvolle Denkarbeit dann schon in
der Planung geleistet ist. Wähle dann:

1. Das **leichteste** Modell, dessen Fähigkeit für die Rest-Schwierigkeit
   ausreicht — und im Zweifel die niedrigere Effort-Stufe.
2. Sind mehrere tauglich, das mit den **geringsten Output-Kosten** laut Tabelle.

**Sticker ≠ Effektivkosten.** Die Spalten sind Per-Token-Preise, nicht Kosten
pro Task. Was eine Task real kostet, hängt von Effort und Fehlerrate ab: ein
leichteres Modell auf hoher Effort-Stufe (mehr Thinking, mehr Nacharbeit nach
Fehlern) kann teurer ausfallen als ein stärkeres, das direkt trifft. Deshalb
gilt: erst Fähigkeit (leichtestes *taugliches* Modell), dann Sticker nur als
Tiebreaker unter gleich tauglichen — **nicht** auf den niedrigsten
Per-Token-Preis optimieren.

Kosten folgen **nicht** der Tier-Reihenfolge — lies die konkreten Zahlen ab
(z. B. ist Sonnet 5 per Token weniger als halb so teuer wie jedes Opus-Modell).
Opus oder Fable erfordern eine konkrete, unvermeidbare Ausführungs-Schwierigkeit
(z. B. „Plan lässt eine Design-Entscheidung bewusst offen, die erst am Code
fällt" oder „nicht-lokales Refactoring über viele Dateien"). „Task ist fachlich
komplex" ist **keine** gültige Begründung, wenn der Plan die Schritte eindeutig
vorgibt.
