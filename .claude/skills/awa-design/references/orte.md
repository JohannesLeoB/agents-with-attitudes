# Orte

Wo was liegt. Zeiger, kein Stand.

## Im Repo

- `Resources/tokens.json`: alle Werte. `Resources/tokens.css` und der Swift-Zugriff in `Sources/Design/Model` werden daraus erzeugt (`utils/generate_tokens.py`).
- `Sources/Chrome`: gemeinsame Bauteile. `Sources/Chrome/Design/Raster.swift`: das Raster. Werte ohne Token gibt es nicht mehr; nur Glyphen-Geometrie steht als `private static let` neben der Glyphe.
- `App/Settings`, `App/Mail`, `App/Shell`: die Referenzbereiche und die Hülle. `App/Shell/Frame.swift`: Fenster, Spalten, Griffe. `App/Shell/Blob.swift`: Blob.
- `Sources/Stash`: Stash.
- `Sources/Shell/Model/AreaDirectory.swift`: die Symbole (`Icon`) als Pfade.
- `App/Shell/WindowSnapshot.swift`: „Abzug sichern …“, Bild und Maßblatt.
- `utils/parts_sheet.sh`: zieht den Bauteilbogen aus einem Bau.
- Zweig `alfa_anything`, Ordner `fundus`: siehe README; Vorrang hat, was der Bauherr zeigt.

## Issues

- Je Bereich ein Issue, die Nummern stehen im README unter „Bereiche“.
- Gestaltung: #73 (Auftrag an den Kran: neu gestalten aus Nachplanung und Bauteilbogen).
- Wörter des Bauherrn: Skill `bauherr`. Code-Namen: Bauteilbogen. Bildschirme und Maße: AGENTS.md.

## Material

- Welcher Entwurf zu welchem Bereich gilt, sagt der Bauherr.
- Wo Stash andockt: im Leitentwurf die Seite „ALFA Stash Anbindung“ mit den Ansichten Werkstatt, Hub, Konten, Projekt und Routen. Dateien stimmen, Zeilennummern im Code nachprüfen. Artikelnamen dort sind echt und bleiben draußen.

## Geschmack

- Der Geschmack des Bauherrn liegt in seinem eigenen Skill `mein-design-geschmack`, gedacht für Objekte und die Kreativbereiche. Bei Gestaltungsfragen dort lesen, nicht hierher abschreiben.
