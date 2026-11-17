---
name: awa-draws
description: Schmierzettel für alfa_draws im Zweig alfa_tries_drawing: wo das Material liegt, was festgestellt ist, Papercuts. Lesen bei Arbeit an Draws, Plan-Blatt, DrawingDude, Musterseiten, Vorlagen, CI, alfanomy, cabinetclaude, und nach jedem Zusammenfassen.
---

# awa-draws · Zettel

Material fehlt → Bauherrn fragen, wo es liegt. Was Agenten geschrieben oder zusammengefasst haben (Specs, Lebensläufe, Wissensbasis, Kran), ist Rohstoff, kein Kanon; es gilt der Wortlaut des Bauherrn. Neues hierher, eine Zeile; Erledigtes streichen. Was sich gleich tun lässt: tun, nicht aufschreiben.

## Wo
- DrawingDude Code+Packs: GitHub `ALFA_OS` Zweig `alfa-draws` · Abzug `~/Downloads/ALFA_OS-alfa-draws` · Karte `alfaos/Draws/NOTES.md`
- DrawingDude läuft: `/Volumes/INTENSO/agents_allstars/10_apps/ROOKIES/draws_drawingdude/gebaut/DrawingDudeApp`
- Wortlaut Bauherr: Issue #11 · Drive `…/draws anatomy/07-VORGABEN-JOHANNES-WOERTLICH.md`
- Kran-Lieferungen: `~/alfa_earth/Eingang/draws/`, `…/mykilos/FUNKTIONEN_live.md` · awa_coder: `~/alfa_earth/Ausgang/draws_fuer_alfa_tries_drawing.md`
- Werkplanung, die schon einmal lief (31.10., Matplotlib, Code nicht lokal): `~/Downloads/Werkplaene_A3_v3_3.pdf` (16 Blätter: Grundriss, Ansichten, Schnitte, Zuschnitt, Plattenaufteilung, Bedarf) · `~/Downloads/nischenkueche_fynn/` (STEP, Video, Perspektive, Geometrie-JSON, Zuschnitt-CSV) · build123d-Modell `~/Downloads/kuechenzeile_1_0.py`
- Artifacts von heute: „alfa_os · Draws Werkstatt“ https://claude.ai/artifact/MJbFxKCbVe9nqeksLmjiJP · „IST · Draws“ https://claude.ai/artifact/FPFPga7hzHgmGKuDVYf6pV
- Vorlagen-Muster: Drive `Geteilte Ablagen/MYKILOS Team/mykilOS/mykilOS Papers/Vorlagen/`
- Küchenwissen: `ALFA_OS` Zweig `knowledge` (`b15386f`, spätere Commits verloren), Abzug `~/Downloads/ALFA_OS-knowledge.zip`; darin „creative claude“ (`legacy/creative_claude_2026-11-01`) und Modell v3.3 (`plaene/modell_export_v3_3.json`). Spiegel: Supabase `ALFA_OS` Schema `kb` (pausiert). Strang: `ALFA-Knowledge` Zweig `draws-strand` (`~/Downloads/xx/10/ALFA-Knowledge-draws-strand.zip`). Lebensläufe: INTENSO `90_analytics/awa_asks/`.
- Korpusbibliothek als Quelle zum Einlesen: `~/alfa_earth/Eingang/draws/korpusbibliothek_kuechenwissen.csv` (42 Typen aus `katalog_korpus_v2`, Spalten des Packs „kueche“, Kürzel nur Buchstaben: Ziffer wiederholt den Buchstaben davor, `US-T2` → `ustt`).
- Korpusbibliothek 3D: Fusion-Cache `KORPUSBIBLIOTHEK v1 - Cabinet library.f3d` (kein Export) · Studio: `~/Desktop/Icloud desktop/vectorworks/00_mw_projekte/mustermöbel/mw_korpusbibliothek.vwx`

## Steht fest
- Ziel: Präsentationen, die Kunden gewinnen (Perspektive, Iso, Ansicht, Material, CI). Fertigungsmaße, Schnitte, Zuschnitt macht der Tischler. Die Fusion-Kette (`nischenkueche_fynn`) zeigt das Mögliche; in der App die einfachere Form.
- Quellen (Vorlagen, Stashes, Projekt) → Draws → Ablagen (Projektordner, Mail, Drucker). Stash baut seine Stecker selbst.
- Vorlagen-Muster = Seitentypen eines beliebigen Anwenders; Werte ins Kundensetup.
- Wissensquellen (Küchenwissen, ALFA-Knowledge, Packs) sind Quellen unter beliebig vielen: anschließen mit Herkunft, nie als Entscheidung an den Bauherrn. Ihre offenen Punkte sind Vorgänger-Notizen.
- Korpusse und Bibliotheken legt der Nutzer an (Vorschlag: als Stash-Datensatz mit Pack „kueche“). Beispiel-Korpusse in Canvas und Mustern sind keine Vorgabe.
- Maschine ist Code, jeder Wert ist Daten (Kundensetup, Bibliothek, tokens.json). Was real frei ist, bleibt frei: Maße, Strichstärken, Schriften, Maßstäbe, Plankopf sind Einstellung des Nutzers. Hinweisen statt sperren, nicht gegen Muster nachmessen. Offen: Deckel in DrawingDude `Proto.swift`/`Validate.limit`, kein PDF bei „zu groß“ in `PlanEngine.scale`.
- DrawingDude-Kern (DrawingKit + Pages, 37 Dateien) liegt im Modul `Draws` (Model/Logic/Adapter); Umbenennungen: Pages `Step`→`PathStep`, `Setting`→`LaidText`, Kit `Variant`→`MaterialVariant`, `Point3`→`SpacePoint`, mein Korpus `LibraryCabinet`. Plan-Blatt bleibt alfa_os (`PlanSheet`), Zeichenfläche je Zone = Board aus `PlanEngine.drawing`. Packs (ci, template, material, kitchen, cells, chain) im Kundensetup `draws_setup.json` unter `drawing`, Höhen nur aus `elevation`.
- Werte nur `Resources/tokens.json`, Bauteile nur `Sources/Chrome`, Mail ist Messlatte. Keine Tests.
- Hub (Vorlagen-Arten, PDF/SVG-Import) baut awa_coder auf `main`.
- Keine PRs je Änderung: committen und pushen auf den Zweig; eine Scheibe geht als Ganzes nach `main`.

## Namen, Werte, Bauteile
- Namen (Gespräch · App · Code): `GLOSSARY.md`, Abschnitt Kreativbereiche; neue Namen dort zuerst.
- Werte: `Resources/tokens.json` → `python3 -I utils/generate_tokens.py`. Texte: `Resources/*.localizable.json` → `utils/merge_strings.py`.
- Musterbauteile aus Mail und Einstellungen wiederverwenden (`Sources/Chrome/Components`): Spalte `LaneHead`, `LaneRail`, `SectionHead`; Wechsel unten links `CardDeck`; Zeilen `RichRow`, `RowsOrTiles`, `FieldRow`; Menü `CommandHead`/`CommandFoot`; Aktionen `FoldingActions`; Zahl `StatTile`. Alle Zustände: Bauteilbogen https://claude.ai/artifact/FNX3jdkMzPoRgmma5pndVj
- Draws-Teile schon da: `SheetPaper`, `TitleBlock`, `PlanFront`, `DimensionChain`, `SegmentTile`, `StageChip`, `VariantPanel`; aus DrawingDude nach Chrome: `SliderField` (dort SliderRow), `Swatches`. Blatt-Töne immer aus hellen Tokens (`SheetDrawing.paper`), wie DrawingDude `DesignColors.light`.

## Papercuts
- Ergebnis ansehen → Bauteilbogen, Teil `SheetDrawing` zeigt das Board der Glossar-Zeile: `bash utils/bauteilbogen.sh .build/tries/Build/Products/Debug/alfa_os.app`, Bild in `.build/bauteilbogen/parts/`. Nie per Klick-Koordinaten in die App tippen: sie läuft auf echten Daten.
- Zweig-Bau starten → er liest dieselben Daten wie die echte App (`AppIdentity.folder`). Erst laufende `/Applications/alfa_os.app` beenden, mit Bauherr abgestimmt. Bauen: `xcodebuild … -derivedDataPath .build/tries`, ohne `build_app.sh` (Nummern gehören `main`).
- `BlockNote` liegt in `App/Settings`, nicht in Chrome → vor Nutzung in Draws erst nach `Sources/Chrome` holen (awa_coder).
- DrawingDudeApp „Packs fehlen“ → Pfad eingebrannt; Verknüpfung `~/Developer/agents_allstars/10_apps/ROOKIES/draws_drawingdude/alfaos/Draws` → INTENSO, Platte dran.
- Pack anlegen → nicht ins Repo (`utils/check.py`: nur erlaubte md, Ordner in README-Karte), sondern installiert in `~/Library/Application Support/alfa_os/packs/<name>/`. Dort liegt „kueche“ (Korpusbibliothek: Felder, Prüfregeln, `wissen.md` ohne Zahlen). Regel-Namen wie im Parser: `gruppe`, `breite`, `hoehe`, `tiefe`.
- Assistent-Werkzeug anlegen → eine Datei je Tool in `Sources/Assistant/Tool/`, Name endet auf `Tool`; Texte `assistant.tool.<name>.*` in `assistant.localizable.json`; eintragen in `ToolShelf.local()`. Draws hat `draws_read`, `draws_change` über `DrawsPort`.
- `swift test` baut nicht: `StashTests` (`FakePort` ohne `titleKey`) ist auf `main` schon so; geprüft wird durch den App-Bau.
- Vorlagen um PDF/SVG erweitern → Mail nimmt die erste Vorlage als Mail-Vorlage; erst Arten.
- Scheibe fertig → `main` hereinholen, awa_coder sagt Bescheid und führt zusammen.
