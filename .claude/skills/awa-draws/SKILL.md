---
name: awa-draws
description: Fundorte, Fluss und Stolperstellen für alfa_draws im Zweig alfa_tries_drawing. Nutzen bei Arbeit an Draws, am Plan-Blatt, an DrawingDude, an Musterseiten, Vorlagen oder CI im Kreativbereich, an den Skills alfanomy oder cabinetclaude, und bevor nach Material zu Draws gesucht wird.
---

# awa-draws

Der Zweig `alfa_tries_drawing` ist der Bauspielplatz für Draws. Regeln für Bau und Gestaltung stehen in `AGENTS.md` und `BAUWEISE.md`; der Bereich selbst in `specs/alfa_draws.md`. Dieser Skill sagt, wo das Material liegt und was schon festgestellt ist.

**Regel:** Findet eine Sitzung einen neuen Fundort oder eine Stolperstelle, schreibt sie sofort eine Zeile hierher. Was nicht mehr stimmt, wird gestrichen. Neues Material zuerst beim Bauherrn erfragen, statt zu suchen: er weiß, wo es liegt.

## Fluss

Quellen → Draws → Ablagen. Jeder Bereich baut seinen Teil, alle teilen die Bausteine.
- Quellen: Einstellungen › Vorlagen (Musterseiten, CI, Logo, Schriften je Firma = Kundensetup), Stashes (allgemeiner Typ; Stecker zu Papers, Katalogen, Mediathek baut alfa_stash), Projekt (Kundenfotos, Aufmaß, Varianten).
- Draws: Editoren Zeichnen, Konfigurator, Plan, Moodboard, Rendern; Musterseiten-Editor; Ausgabe Drucken, PDF, SVG, PNG.
- Ablagen: Projektordner nach Rolle (aus Einstellungen), Mail-Entwurf mit Anhang, Drucker.

## Fundorte

- DrawingDude, Quellcode, Packs, Specs: GitHub `JohannesLeoB/ALFA_OS`, Zweig `alfa-draws` (Stand 23.10.); Abzug in `~/Downloads/ALFA_OS-alfa-draws`. Überblick: `alfaos/Draws/NOTES.md`, Register `alfaos/Draws/CLAUDE.md`.
- DrawingDude gebaut und lauffähig: `/Volumes/INTENSO/agents_allstars/10_apps/ROOKIES/draws_drawingdude/gebaut/DrawingDudeApp`. Gleicher Code wie `alfa-draws`.
- Wortlaut des Bauherrn zu DrawingDude: Drive `agents allstars/10_apps /alfa_os os draws creative/draws anatomy/07-VORGABEN-JOHANNES-WOERTLICH.md`; zum Bereich: Issue #11.
- Lieferungen vom Kran: `~/alfa_earth/Eingang/draws/` (Alpha-Einblicke, Entwurf Bereich), `~/alfa_earth/Eingang/mykilos/FUNKTIONEN_live.md` (Alpha 730, Abschnitte mit `alfa_draws`).
- Übergabe von awa_coder: `~/alfa_earth/Ausgang/draws_fuer_alfa_tries_drawing.md`.
- Vorlagen-Muster eines Anwenders: Drive `Geteilte Ablagen/MYKILOS Team/mykilOS/mykilOS Papers/Vorlagen/` (SVG-Planbibliothek mit `data/page.schema.json`, Vectorworks-Layouts, Aufmaß, Moodboard).
- Wissensbasis: GitHub `JohannesLeoB/ALFA-Knowledge`, Zweige `draws-strand`, `kuechenwissen`.
- Schätzen: `Sources/Calculation`, Issue #22.

## Festgestellt

- Vorlagen-Muster sind Musterseiten von Typen eines beliebigen Anwenders. Übernommen werden Typen und Zonen; Schrift, Logo, Farben, Maße kommen aus dem Kundensetup.
- Ein Blatt: DrawingDude erweitert `PlanEngine`/`PlanSheet`, es entsteht kein zweites.
- DrawingDude-Gestaltung (`DesignColors`, `DesignMoods`, `Proto.swift`, `Kit/ShellCore`) ist die alte Hülle. Werte kommen aus `Resources/tokens.json`, Bauteile aus `Sources/Chrome`, Bedienung nach Mail als Messlatte.
- Stil-Werte in DrawingDude: Startwerte aus `Packs/style/studio.json`, Reglergrenzen in `Proto.swift`, Farbleitern aus den alten Tokens. Ansichtstitel aus `template.json` (`titles.iso`), Maßstab hängt `Engine.swift` an.

## Wenn … → dann …

- Wenn DrawingDudeApp „Packs fehlen“ zeigt → der Packs-Pfad ist beim Bauen eingebrannt (`DrawsModel.swift`, `#filePath`). Verknüpfung `~/Developer/agents_allstars/10_apps/ROOKIES/draws_drawingdude/alfaos/Draws` → INTENSO; Platte muss angeschlossen sein.
- Wenn Einstellungen › Vorlagen PDF oder SVG annehmen sollen → Mail nimmt heute die erste Vorlage als Mail-Vorlage (`SettingsState.currentTemplateText`). Erst brauchen Vorlagen eine Art; das ist Hub, also `main`.
- Wenn eine Scheibe fertig ist → `main` hereinholen, Bauherr und awa_coder Bescheid geben; awa_coder führt zusammen.
