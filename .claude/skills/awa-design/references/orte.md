# Orte

Wo was liegt. Zeiger, kein Stand.

## Im Repo

- `Resources/tokens.json`: alle Werte. `Resources/tokens.css` und der Swift-Zugriff in `Sources/Design/Model` werden daraus erzeugt (`utils/generate_tokens.py`).
- `Sources/Chrome`: gemeinsame Bauteile. `Sources/Chrome/Design/Raster.swift`: das Raster. `Sources/Chrome/Design/SheetValues.swift`: Werte im Code ohne Token.
- `App/Settings`, `App/Mail`, `App/Shell`: die Referenzbereiche und die Hülle. `App/Shell/Frame.swift`: Fenster, Spalten, Griffe. `App/Shell/Blob.swift`: Blob.
- `Sources/Stash`: Stash.
- `Sources/Shell/Model/AppDirectory.swift`: die Symbole (`Icon`) als Pfade. `Sources/Stash/Design/StashGlyph.swift`: weitere.
- `App/Shell/WindowSnapshot.swift`: „Abzug sichern …“, Bild und Maßblatt.
- `utils/bauteilbogen.sh`: zieht den Bauteilbogen aus einem Bau.
- Zweig `alfa_anything`, Ordner `fundus`: ältere Stände als Material (`stash-design`, `stash-db`, `DIYStash`, `alfa-os-stash`).

## Issues

- Je Bereich ein Issue, die Nummern stehen im README unter „Bereiche“.
- Gestaltung: #37 (Bau-Canvas), #73 (Auftrag an den Kran: neu gestalten aus Nachplanung und Bauteilbogen).
- Namen und Wörterbuch: #40. Bildschirme und Maße: #33.

## Material

- Welcher Entwurf zu welchem Bereich gilt: specs/entwuerfe.md.
- Wo Stash andockt: im Leit-Canvas die Seite „ALFA Stash Anbindung“ mit den Ansichten Werkstatt, Hub, Konten, Projekt und Routen. Dateien stimmen, Zeilennummern im Code nachprüfen. Artikelnamen dort sind echt und bleiben draußen.

## Geschmack

- Der Geschmack des Bauherrn liegt in seinem eigenen Skill `mein-design-geschmack`, gedacht für Objekte und die Kreativbereiche. Bei Gestaltungsfragen dort lesen, nicht hierher abschreiben.
