# alfa_draws

Der Bereich in alfa_os für die Vorplanung. Wörter: [GLOSSARY.md](../GLOSSARY.md). mykilOS Alpha, wo vieles davon schon läuft, ist Anschauungsmaterial, keine Vorlage. Es wird in der Gestaltung von alfa_os umgebaut: sauberere Ansichtsbereiche, ordentlichere Wege, und was nicht gebraucht wird, fällt weg.

## Ziel

Draws macht die unbezahlte Arbeit vor dem Auftrag schneller. In 30 Minuten entsteht ein überzeugender Plansatz für den Kunden: Linienzeichnung, Eindruck, Moodboard und Schätzpreis. Es muss nicht millimetergenau sein, und es gibt nichts, wogegen geprüft werden müsste; Typwerte sind gut aussehende Startwerte. Den Millimeter macht die beauftragte Tischlerei. Die bezahlte Werkplanung bleibt bei Vectorworks und InDesign; Rendern gehört zu Draws und ist zurückgestellt.

## Was dazugehört

Fünf Editoren, zusammengefasst nach dem, was sich ähnelt. Grobe Orientierung: Zeichnen denkt wie Illustrator, Plan und Moodboard wie InDesign.
- **Zeichnen:** Aufmaß und Skizze in einem. Foto oder Plan als Unterlage, darauf Maße, Symbole, Linien und Ebenen. Ergebnis ist ein Aufmaß-Plan mit Plankopf.
- **Konfigurator:** je Projekt Varianten, Zonen, Segmente und Material, Ansicht und 3D. Dazu ein Schätzpreis aus dem [Schätzer](alfa_assists.md#schätzen).
- **Plan:** Blatt mit Plankopf; der Planvergleich ist ein Modus davon, zwei Varianten nebeneinander.
- **Moodboard:** Seiten mit Bildern aus dem Katalog oder aus Dateien, beschriftet aus den Katalogdaten.
- **Rendern:** zurückgestellt.

## Dokumente

Vorlagen sind Musterseiten, wie in InDesign: Blatt, Plankopf, Briefpapier, Moodboard-Layout liegen als Musterseite unter dem Entwurf, der Inhalt darüber. Sie kommen aus dem Kundensetup als Pack.

Vorlagen und Dokumente lassen sich in der App selbst bearbeiten und bauen: Mustache, HTML, PDF. alfa_os erkennt den Input, macht ihn in der App nach und daraus etwas Editierbares. Die Dokumente kommen aus dem Kundensetup ([pack.md](pack.md)).

## Wie es zusammenhängt

- Ein Entwurf kann zu einem Projekt gehören und liegt dann in dessen Projektordner in [alfa_earth](alfa_earth.md); ob ein Projektordner an Draws angebunden wird, ist eine Einstellung.
- Material und Geräte kommen aus den Datensätzen, Preise vom Schätzer.
- Ausgaben sind der Plansatz als PDF für den Kunden, die Anfrage an den Tischler als Mail-Entwurf und Aufträge an fremde Werkzeuge über ein [Pack](pack.md) mit Vehikel.

## Material

Anschauungsmaterial, keine Vorgabe. Was gilt, entscheidet sich hier und heute.

- Paket „DrawingDude“ im Drive: `Meine Ablage/AGENTS ALLSTARS/agents allstars/10_apps /alfa_os os draws creative/draws anatomy`, mit Originalen in `inputs/` (Aufmaß-Vorlage A3, DWG-Layouts, Moodboards, Präsentation, Grundriss).
- Die Vorlagen des Studios im Drive unter `MYKILOS Team/mykilOS/mykilOS Papers/Vorlagen/`: Aufmaß-Vorlage A3 quer (PDF), Moodboard-Vorlage und -Beispiele, `VECTORWORKS PLÄNE` (DWG A0–A3, Elektro/Sanitär, PDF „DINA0-A3 Planlayouts Leer“), `SEVDESK` (HTML-Vorlagen v1.6 für Angebot, Auftragsbestätigung, Lieferschein, Rechnung, Gutschrift, Mahnung, je Standard und CI Orange Logo, mit Manifest), `SVG-Planbibliothek` (acht Blattvorlagen a3-sidebar/classic/wide/image/cover, a4-cover/presentation/contact als SVG mit `templates.json`, `page.schema.json` für die Befüllung mit Zeichnung, Platzierung, Feldern und Spezifikationen, `pages.json` mit 44 fertigen Blättern aus vier Dokumenten, Vorschau im Browser). Daneben in Papers: Ausstattung, Geräte, Licht, Mustertexturen, Dokumente je Hersteller, Musterlisten.
- Plankopf-Schema aus der Vectorworks-Workgroup: `Standards/MYKILOS_plankopf_schema.csv`, 19 Felder mit Pflicht, Beispiel und Regel, darunter Revision R00… und die Dateinamen-Regel.
- CI: `mykilOS/Briefpapier/CI FONT LOGO` (Fonts, Logo).
- Die laufende App Alpha: Aufmaß, Konfigurator, Moodboard, Plan, Atelier. Die Funktionsliste im Eingang von alfa_earth unter `mykilos/` ist eingedampft in `FUNKTIONEN_rest.md`; Alphas Konfigurator ist Vorbild für den Ablauf bis zum PDF im Projektordner.
- Vorbild der Ausgabe sind die Vorplanungen des Studios: Deckblatt mit Stempel der Stufe, Linien-Perspektiven im Raum, Grundriss mit Gerätekürzeln, Ansichten mit Hauptmaßen, rechte Spalte mit Geräten, Zubehör und Material, Plankopf mit CI, Moodboard als beschriftete Material-Collage. Das Blatt sieht aus wie in DrawingDude.
- Im Eingang unter `draws/`: Inspiration aus IKEA-Planer und horaXpress (`inspo/`), die METOD-Kaufhilfe als Standardsatz für die unterste Ebene des Küchen-Packs, nicht freigegeben.

## Stand

- Drei Bahnen. Links in Konfigurator und Plan die Bibliothek zum Ziehen, wie im Stash; in den anderen Editoren die Ebenen. Der Stapel unten links wechselt den Editor, sein Kopf trägt dessen Hauptaktion.
- In der Mitte Projekt, Varianten A, B, + und Leinwand; rechts die Variante mit Stufe und dem, was gewählt ist. Lebendig sind Konfigurator und Plan.
- Varianten liegen im Projektordner; ohne Projekt leben sie nur für die Sitzung.
- Planvergleich ist ein Modus des Plans: zwei Varianten nebeneinander, Änderungen umrandet und rechts gelistet.
- Herkunft: Eingetipptes trägt den Punkt „gemessen“, aus Kundensetup oder Bibliothek Übernommenes „übernommen“. Was niemand angegeben hat, bleibt leer; keine erfundene Höhe, keine 0.
- Maße, Fugen und Höhenlagen kommen aus dem Küchen-Pack in Ebenen ([Glossar](../GLOSSARY.md#kreativbereiche)).
- Der Assistent liest und ändert Konfigurator und Plan; ein Foto, PDF oder eine Skizze wird zu Korpussen der offenen Zone, Annahmen und offene Fragen stehen getrennt.
- Rückgängig gilt für jede Änderung an Variante und Blatt, auch die des Assistenten.
- Kompilieren legt den Plansatz als Vektor-PDF in die Rolle Präsentation PDF des Projektordners, Name nach dem Muster des Kundensetups; „Anfrage Tischler“ öffnet dazu einen Mail-Entwurf mit dem PDF.
- Ein neutrales Kundensetup liegt als `Resources/draws_setup.json` in der App.

## Offen

- Schätzpreis im Konfigurator an den Schätzer anschließen; 3D-Ansicht.
- Aufmaß als Raum-Quelle, sobald der Editor Zeichnen lebt.
- Kundensetup aus einem installierten Pack lesen statt aus der Datei in der App; Logo als Datei des Packs.
- Material „Aus Moodboard übernehmen“, sobald das Moodboard lebt.
- Projekt-Ebene des Küchen-Packs aus dem Projektordner; Werte freigeben in der App.
- Plansatz mit mehreren Blättern, Kunden-Set mit Moodboard.
- Den Mail-Entwurf im Stil des Nutzers schreibt später der Assistent ([alfa_mails.md](alfa_mails.md)).
- Vorlagen für den Assistenten vorbereiten wie in DrawingDude: Farbpalette aus Moodboards, Text und Rahmen aus Musterseiten, DXF und IDML.
