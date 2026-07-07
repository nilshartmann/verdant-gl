## Handoff

**Modell:** {{model}}
**Effort:** {{effort}}
**Branch-Empfehlung:** {{branch_recommendation}}

> Die `**Branch-Empfehlung:**`-Zeile und der folgende "Arbeitsumgebung vorbereiten"-Block gelten nur für Branch-Strategie `work`. Bei Strategie `single` (`.verdant-gl/templates/config.local.md`) entfallen beide — gearbeitet wird auf dem aktuellen Branch.

**Arbeitsumgebung vorbereiten** (außerhalb von Claude):

```
{{vc_task_start_command}}
```

> `{{vc_task_start_command}}` ist `vc-task-start {{id}}` mit dem Flag aus der Branch-Empfehlung: `--branch`, `--worktree` oder ohne Flag bei Working-Branch.

**Session starten:**

```
{{claude_command}}
```

> `{{claude_command}}` ist die vollständige Kommandozeile, vom Plan-Agent komponiert aus den oben gewählten Werten — z.B. `claude --model claude-sonnet-4-6 --effort medium`. Modell *und* Effort müssen immer enthalten sein. Modell-IDs: `claude-opus-4-8`, `claude-sonnet-4-6`, `claude-haiku-4-5`.

(dann in der neuen Session): `/task-execute {{id}}`

**Prompt für Execute-Session:**

> Du sollst Task #{{id}} umsetzen. Lies `{{task_path}}` (Ziel) und `{{plan_path}}` (Plan). Setze die Schritte aus `## Plan` der Reihe nach um. Nach jedem Schritt: {{verification_command}} — und `## Stand` in der Plan-Datei aktualisieren (*Erledigt*, *Nächster Schritt*, ggf. *Entscheidungen & Abweichungen*). Nach Abschluss eines zusammenhängenden Abschnitts bei bereits langer Session (~20–30 Turns): vorschlagen, zu committen und die Session zu beenden — Wiedereinstieg: neue Session, `/task-execute {{id}}`. Statusmeldungen knapp halten. Wenn du auf Unklarheiten stößt, halte an und frag den User. Wenn alle Schritte abgeschlossen sind, schlage `/commit {{id}} -m "<subject>"` vor — einmal, am Ende, mit dem aus den umgesetzten Schritten abgeleiteten Subject (Imperativ, knapp, in der Projekt-Commit-Sprache laut `.verdant-gl/templates/commit.local.md`, sonst Englisch; Prefix/Suffix `(#{{id}})` und Extern-Ref ergänzt der Skill selbst).
>
> {{task_specific_hints}}
