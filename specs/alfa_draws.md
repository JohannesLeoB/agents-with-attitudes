# alfa_draws

Vorplanung zum Gewinnen: was noch kommt. Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut sind Konfigurator und Plan mit Planvergleich, Bibliothek, Varianten im Projektordner und Kompilieren zum Plansatz.

## Ziel

Draws macht die unbezahlte Arbeit vor dem Auftrag schneller. In 30 Minuten entsteht ein überzeugender Plansatz für den Kunden: Linienzeichnung, Eindruck, Moodboard und Schätzpreis. Es muss nicht millimetergenau sein, und es gibt nichts, wogegen geprüft werden müsste; Typwerte sind gut aussehende Startwerte. Den Millimeter macht die beauftragte Tischlerei, die bezahlte Werkplanung bleibt bei Vectorworks und InDesign.

## Editoren

Fünf Editoren, zusammengefasst nach dem, was sich ähnelt: Zeichnen denkt wie Illustrator, Plan und Moodboard wie InDesign. Reihenfolge und Funktionsvorlagen aus den Vorgängern: `~/alfa_earth/Eingang/kreativ/uebernahmeplan.txt` (Moodboard M1–M5, Zeichnen Z1–Z5, Rendern R1–R4).

- **Zeichnen:** Aufmaß, Skizze und Atelier in einem. Foto oder Plan als Unterlage, darauf Maße, Symbole, Linien und Ebenen; Ergebnis ein Aufmaß-Plan mit Plankopf. Elektro ist ein Fach darin (Symbolsatz, Ebene), kein eigener Editor. Das Aufmaß wird Raum-Quelle des Konfigurators.
- **Konfigurator:** Schätzpreis aus dem [Schätzer](alfa_assists.md#schätzen), 3D-Ansicht, Material „Aus Moodboard übernehmen“.
- **Plan:** Plansatz mit mehreren Blättern, Kunden-Set mit Moodboard.
- **Moodboard:** Seiten aus Bild, Material und Text, beschriftet aus den Katalogdaten. Teile kommen über Port und Portalflächen hinein, nicht über Warenkorb und Checkout.
- **Rendern:** Sofortbild aus der Ansicht und Render-Auftrag.

## Port

Die linke Spalte der Editoren bekommt einen Port: oben „Hereingeschickt“ (Teile aus Stashes, Mail, Dateien und Web, die man zu Draws schickt, als Kacheln zum Aufs-Blatt-Ziehen), unten „Weitergeben“ (Ziele wie Projekt, Mail-Entwurf, Stash, PDF). Beim Ziehen erscheinen Portalflächen, auch in den Stashes, die ein Teil direkt in ein Ziel legen. Jedes Ablegen ist ein Fact: Teil → Ziel. Port und Portalfläche kommen als Chrome-Bauteile mit ihren Zuständen (ruht, zieht heran, nimmt an, abgelegt) und später in jeden Bereich.

## Dokumente und Vorlagen

- Vorlagen sind Musterseiten wie in InDesign: Blatt, Plankopf, Briefpapier, Moodboard-Layout liegen unter dem Inhalt. Sie kommen aus dem Kundensetup als [Pack](pack.md); das Kundensetup wird aus einem installierten Pack gelesen statt aus der Datei in der App, das Logo ist eine Datei des Packs.
- Vorlagen und Dokumente lassen sich in der App selbst bearbeiten und bauen: Mustache, HTML, PDF. alfa_os erkennt den Input, macht ihn nach und daraus etwas Editierbares.
- Die Projekt-Ebene des Küchen-Packs kommt aus dem Projektordner; Werte werden in der App freigegeben.
- Vorlagen für den Assistenten vorbereiten wie in DrawingDude: Farbpalette aus Moodboards, Text und Rahmen aus Musterseiten, DXF und IDML.
- Ausgaben sind der Plansatz als PDF, die Anfrage an den Tischler als Mail-Entwurf im Stil des Nutzers ([alfa_mails.md](alfa_mails.md)) und Aufträge an fremde Werkzeuge über ein Pack mit Vehikel.

## Material

Funktionsvorlage, nicht Code-Quelle ([BAUWEISE.md](../BAUWEISE.md)).

- Vorbild der Ausgabe sind die Vorplanungen des Studios: Deckblatt mit Stempel der Stufe, Linien-Perspektiven im Raum, Grundriss mit Gerätekürzeln, Ansichten mit Hauptmaßen, rechte Spalte mit Geräten, Zubehör und Material, Plankopf mit CI, Moodboard als beschriftete Material-Collage. Die Plan-Qualität wird am PDF geprüft: Strichstärken und Schriftgrößen aus den Vektoren gegen das Vorbild-PDF.
- Paket „DrawingDude“ im Drive: `Meine Ablage/AGENTS ALLSTARS/agents allstars/10_apps /alfa_os os draws creative/draws anatomy`, mit Originalen in `inputs/`. Das Blatt sieht aus wie dort.
- Vorlagen des Studios im Drive unter `MYKILOS Team/mykilOS/mykilOS Papers/Vorlagen/`: Aufmaß-Vorlage A3, Moodboard-Vorlagen, `VECTORWORKS PLÄNE`, `SEVDESK` (HTML-Vorlagen für Angebot bis Mahnung), `SVG-Planbibliothek` (Blattvorlagen mit `templates.json`, `page.schema.json`, `pages.json`). Plankopf-Schema: `Standards/MYKILOS_plankopf_schema.csv`. CI: `mykilOS/Briefpapier/CI FONT LOGO`.
- mykilOS Alpha mit Aufmaß, Konfigurator, Moodboard, Plan und Atelier; Alphas Konfigurator ist Vorbild für den Ablauf bis zum PDF im Projektordner.
- Im Eingang unter `draws/`: Inspiration aus IKEA-Planer und horaXpress, die METOD-Kaufhilfe als Standardsatz für die unterste Ebene des Küchen-Packs.
