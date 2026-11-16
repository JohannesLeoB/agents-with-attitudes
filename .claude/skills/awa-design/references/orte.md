# Orte

Wo was liegt. Zeiger, kein Stand.

## Im Repo

- `Resources/tokens.json`: alle Werte. Swift-Zugriff in `Sources/Design/Model` (erzeugt von `utils/generate_tokens.py`).
- `Sources/Chrome`: gemeinsame Bauteile. `Sources/Chrome/Design/SheetValues.swift`: Werte im Code ohne Token.
- `App/Settings`, `App/Mail`, `App/Shell`: die gefilzten Bereiche. `App/Shell/Frame.swift`: Fenster, Bahnen, Griffe. `App/Shell/Blob.swift`: Blob.
- `Sources/Stash`: Stash heute, mit eigener Token-Abschrift `Tok`.
- `Sources/Shell/Model/AppDirectory.swift`: die Symbole (`Icon`) als Pfade in der 16er-Box. `Sources/Stash/Design/StashGlyph.swift`: weitere.
- `App/Shell/WindowSnapshot.swift`: „Abzug sichern …“, Bild und Maßblatt.
- Zweig `alfa_anything`, Ordner `fundus`: ältere Stände. `stash-design` (Bildschirmbögen, Prototyp mit Feld-Schema, `components/bauteile.json`), `stash-db` (Schema mit freien Merkmalen), `DIYStash`, `alfa-os-stash`.

## Issues

- Bereiche: #16 alfa_os, #17 Mail, #18 Stash, #19 Assistent, #11 Draws, #25 Projekte.
- Gestaltung: #13, #37 (Bau-Canvas).
- Namen und Wörterbuch: #40. Bildschirme und Maße: #33. Zusammenarbeit: #41, #43, #49.

## Canvases

- Der Bau-Canvas steht im Design-Issue (#37). Seiten: Schablonenkasten, Einstellungen, Mail, Stash.
- Ältere Entwurfsstände als Material: „ALFA OS Interface CHEF 3010“ (Mail, Einstellungen), „ALFA OS Interface CHEF 2910“ (Editoren, Stash v3, Anbindung), „ALFA Shell A3 Bögen“ (Prinzip, Register, Konstruktion). Links im README unter alfa_os.
- Nachschlagen, wo Stash andockt: in „CHEF 2910“ die Seite „ALFA Stash Anbindung“ mit den Ansichten Werkstatt, Hub, Konten, Projekt und Routen. Die Routen-Ansicht zeigt Von, Weg und Nach mit Fundstellen im Code; Dateien stimmen, Zeilennummern im Code nachprüfen. Artikelnamen dort sind echt und bleiben draußen.
- „ALFA Shell A3 Bögen“: Druckbögen 1:1 mit Bezel-Plänen, Registern und Ausmalbögen. „ALFA Interface“ (Designsystem): zwei Generationen, die jüngere mit warmer Steinleiter. Der Link zu CHEF 3010 im README führt ins Leere.
- „ALFA · Bausteine ArcBars bis ThinkingOrb“: 29 Bauteile als React-Paket des Designsystems „ALFA Interface“ (`window.ALFA`, Typen in `index.d.ts`), dazu Ausdrucksfarben. Lokal rendern mit `artifact-type/dc-runtime.js` als `support.js`.

## Geschmack

- Der Geschmack des Bauherrn liegt in seinem eigenen Skill `mein-design-geschmack`, gedacht für Objekte und die Kreativbereiche. Bei Gestaltungsfragen dort lesen, nicht hierher abschreiben.
