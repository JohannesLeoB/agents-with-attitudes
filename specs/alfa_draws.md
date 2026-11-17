# alfa_draws

Der Bereich in alfa_os für Zeichnen, Aufmessen und Rendern. Wörter: [GLOSSARY.md](../GLOSSARY.md). mykilOS Alpha, wo vieles davon schon läuft, ist Anschauungsmaterial, keine Vorlage. Gebaut wird es neu in der Gestaltung von alfa_os: sauberere Ansichtsbereiche, ordentlichere Wege, und was nicht gebraucht wird, fällt weg.

## Ziel

Aus einem Raum wird ein Entwurf und aus dem Entwurf alles, was andere brauchen: Pläne für Gewerke, ein Set für den Kunden, ein Rendering.

## Was dazugehört

Fünf Editoren, zusammengefasst nach dem, was sich ähnelt. Grobe Orientierung: Zeichnen denkt wie Illustrator, Plan und Moodboard wie InDesign, der Konfigurator wie CAD.
- **Zeichnen:** Aufmaß und Skizze in einem. Foto oder Plan als Unterlage, darauf Maße, Symbole, Linien und Ebenen. Ergebnis ist ein Aufmaß-Plan mit Plankopf.
- **Konfigurator:** je Projekt Fassungen, Zonen, Segmente und Material, Ansicht und 3D. Dazu eine Preisspanne aus Katalog und Preiswissen.
- **Plan:** Blatt mit Plankopf; der Planvergleich ist ein Modus davon, zwei Fassungen übereinander.
- **Moodboard:** Seiten mit Bildern aus dem Katalog oder aus Dateien, beschriftet aus den Katalogdaten.
- **Rendern:** Der Konfigurator liefert Szene und verbindliche Geometrie als Auftrag an eine Bild-KI; das Bild hält die Geometrie.

## Dokumente

Vorlagen sind Musterseiten, wie in InDesign: Blatt, Plankopf, Briefpapier, Moodboard-Layout liegen als Musterseite unter dem Entwurf, der Inhalt darüber. Sie kommen aus dem Kundensetup als Pack.

Vorlagen und Dokumente lassen sich in der App selbst bearbeiten und bauen: Mustache, HTML, PDF. alfa_os erkennt den Input, macht ihn in der App nach und daraus etwas Editierbares. Die Dokumente kommen aus dem Kundensetup ([pack.md](pack.md)).

## Wie es zusammenhängt

- Jeder Entwurf gehört zu einem Projekt und liegt in dessen Projektordner in [alfa_earth](alfa_earth.md).
- Material und Geräte kommen aus den Datensätzen, Preise aus dem Preiswissen.
- Ausgaben sind PDFs für Gewerke und Kunden, Entwürfe in Mail und Aufträge an fremde Werkzeuge über ein [Pack](pack.md) mit Vehikel.

## Material

Anschauungsmaterial, keine Vorgabe. Was gilt, entscheidet sich hier und heute.

- Paket „DrawingDude“ im Drive: `Meine Ablage/AGENTS ALLSTARS/agents allstars/10_apps /alfa_os os draws creative/draws anatomy`, mit Originalen in `inputs/` (Aufmaß-Vorlage A3, DWG-Layouts, Moodboards, Präsentation, Grundriss).
- Die Vorlagen des Studios im Drive unter `MYKILOS Team/mykilOS/mykilOS Papers/Vorlagen/`: Aufmaß-Vorlage A3 quer (PDF), Moodboard-Vorlage und -Beispiele, `VECTORWORKS PLÄNE` (DWG A0–A3, Elektro/Sanitär, PDF „DINA0-A3 Planlayouts Leer“), `SEVDESK` (HTML-Vorlagen v1.6 für Angebot, Auftragsbestätigung, Lieferschein, Rechnung, Gutschrift, Mahnung, je Standard und CI Orange Logo, mit Manifest), `SVG-Planbibliothek` (acht Blattvorlagen a3-sidebar/classic/wide/image/cover, a4-cover/presentation/contact als SVG mit `templates.json`, `page.schema.json` für die Befüllung mit Zeichnung, Platzierung, Feldern und Spezifikationen, `pages.json` mit 44 fertigen Blättern aus vier Dokumenten, Vorschau im Browser). Daneben in Papers: Ausstattung, Geräte, Licht, Mustertexturen, Dokumente je Hersteller, Musterlisten.
- Plankopf-Schema aus der Vectorworks-Workgroup: `Standards/MYKILOS_plankopf_schema.csv`, 19 Felder mit Pflicht, Beispiel und Regel, darunter Revision R00… und die Dateinamen-Regel.
- CI: `mykilOS/Briefpapier/CI FONT LOGO` (Fonts, Logo).
- Die laufende App Alpha: Aufmaß, Konfigurator, Moodboard, Plan, Atelier (Funktionsliste im Eingang von alfa_earth unter `mykilos/`).

## Stand

Erste Scheibe: Hülle und Konfigurator. Der Bereich „Draws“ im Blobmenü hat drei Bahnen. Links das Projekt (aus den aktiven Projekten des Bereichs Projekte, nur gelesen), die sieben Editorzeilen und unten die Fassungen als Stapel mit Stufen-Chip, neue Fassung, klonen. Mitte Leinwand mit Punktraster, Werkzeugleiste, Unterlage, Zoom, Brotkrume und Stufe; nur der Konfigurator ist lebendig: Feld „Segmente“ in Kurzschrift, Küchenzeile aus klickbaren Segmenten, Maßleiste, Summe. Rechts Ebenen mit Auge, Inspektor des gewählten Segments mit Sicherheitspunkten, Varianten, Preisband (Platzhalter bis es eine Preisquelle gibt), Stufe, Hinweis auf geändertes Aufmaß (erst, wenn ein Aufmaß das meldet), Tischler-Anfrage als Mail-Entwurf (Text aus den Segmenten, offen im Bereich Mail). Fassungen eines Projekts liegen als `entwuerfe/<Buchstabe>.json` neben `projekt.json`; ohne Projekt leben sie nur für die Sitzung.

## Offen

- Welche Editoren aus Alpha mitkommen, wählt der Bauherr aus der Funktionsliste.
- Preisquelle für das Preisband und die Varianten; Zonen und Material im Konfigurator; 3D-Ansicht.
- Aufmaß meldet Änderungen an Fassungen (Flag `surveyChanged`), sobald es ihn gibt.
- Reihenfolge der Editoren im Bau.
