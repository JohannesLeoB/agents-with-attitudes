# alfa_draws

Der Bereich in alfa_os für Zeichnen, Aufmessen und Rendern. Wörter: [GLOSSARY.md](../GLOSSARY.md). mykilOS Alpha, wo vieles davon schon läuft, ist Anschauungsmaterial, keine Vorlage. Es wird in der Gestaltung von alfa_os umgebaut: sauberere Ansichtsbereiche, ordentlichere Wege, und was nicht gebraucht wird, fällt weg.

## Ziel

Aus einem Raum wird ein Entwurf und aus dem Entwurf alles, was andere brauchen: Pläne für Gewerke, ein Set für den Kunden, ein Rendering.

## Was dazugehört

Fünf Editoren, zusammengefasst nach dem, was sich ähnelt. Grobe Orientierung: Zeichnen denkt wie Illustrator, Plan und Moodboard wie InDesign, der Konfigurator wie CAD.
- **Zeichnen:** Aufmaß und Skizze in einem. Foto oder Plan als Unterlage, darauf Maße, Symbole, Linien und Ebenen. Ergebnis ist ein Aufmaß-Plan mit Plankopf.
- **Konfigurator:** je Projekt Varianten, Zonen, Segmente und Material, Ansicht und 3D. Dazu eine Preisspanne aus Katalog und Preiswissen.
- **Plan:** Blatt mit Plankopf; der Planvergleich ist ein Modus davon, zwei Varianten nebeneinander.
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

Der Bereich „Draws“ im Blobmenü hat drei Bahnen. Links liegt in Konfigurator und Plan die Bibliothek: Korpusse als Bildkacheln mit kleiner Isometrie, gruppiert nach Unterschränken, Hochschränken, Oberschränken, Geräten und Abschlüssen, aus dem Küchen-Pack des Kundensetups und den Stash-Datensätzen mit dem Pack „kueche“, mit Suche im Kopf. In den anderen Editoren stehen links die Ebenen; in Konfigurator und Plan schalten sie im Kopf der Leinwand. Gewechselt wird der Editor über den Stapel unten links; sein Kopf ist der Editor mit seiner Hauptaktion (Konfigurator: Zone ergänzen, Plan: Plansatz als PDF), ausgeklappt zeigt er die anderen Editoren. Die Mitte trägt das Projekt (aus den aktiven Projekten des Bereichs Projekte, nur gelesen; ohne Projekt steht dort nichts), die Varianten A, B, + und die Leinwand. Rechts liegt die aktuelle Variante mit Stufe und dem, was gewählt ist: Zone, der gewählte Korpus mit Teilen und Einheiten (zugeklappt, jedes Teil einzeln ausblendbar), im Konfigurator Material und Raum-Quelle. Lebendig sind Konfigurator und Plan; die anderen drei zeigen eine leere Leinwand. Varianten eines Projekts liegen als `entwuerfe/<Buchstabe>.json` neben `projekt.json`; ohne Projekt leben sie nur für die Sitzung. „+“ legt eine neue Variante an oder klont die aktuelle. Varianten der ersten Scheibe (nur Segmente) öffnen als eine Zone. Varianten mit Zonen liest erst ein Bau ab der zweiten Scheibe; ältere Bauten lassen sie aus, ihr Buchstabe bleibt belegt.

- **Konfigurator:** Eine Variante hat Zonen, jede mit Namen und eigener Segment-Kurzschrift; die Leinwand zeigt die gewählte Zone, gewählt, ergänzt und entfernt wird sie über „Zone“ rechts, umbenannt im Feld „Zone“ auf der Leinwand. Korpusse kommen aus der Bibliothek: eine Kachel auf die Leinwand ziehen setzt den Korpus an der Stelle ein, ein Klick hängt ihn hinter das gewählte Segment. Gesetzte Korpusse stellt man durch Ziehen um; aus der Leinwand gezogen sind sie entfernt, mit „Rückgängig“. Die Leinwand zeigt die Zone als Ansicht in echten Höhen aus dem Küchen-Pack: Unterschränke auf dem Sockel unter der Arbeitsplatte, Oberschränke darüber in eigener Reihe, Hochschränke über beide; jede Front mit ihrer Fuge und ihrem Anschlag. Ein Rechtsklick auf einen Korpus öffnet sein Menü: Typ, Teilung (Tür, Türpaar, Glas, 1 Schub + Tür, Schübe), Anschlag, Breite ändern, links oder rechts einfügen, duplizieren, zurücksetzen, entfernen; im Plan ebenso. Ein Doppelklick öffnet die Breite zum Tippen. Ein gewählter Korpus zeigt rechts Breite, Typ, Höhe, Tiefe, Teilung, Anschlag, Front und seine Fächer; Höhe und Tiefe ohne Eingabe gelten aus dem Typ. Eine Teilung ersetzt die Fächer und umgekehrt. Ein Korpus mit Gerät (Spüle, Kochfeld, Backofen, Geschirrspüler, Kühlschrank) zeichnet das Gerät mit. Je Segment Fächer (Schubkästen mit Anzahl, offenes Regal, Fachböden mit Anzahl, Geräteplatz); sie überdecken das Typkürzel und zeigen sich in der Kachel. Schnellwerte für die Breite ersetzen nur die Zahl des Segments in der Kurzschrift. Material je Front, Korpus, Sockel (analog zu Front), Schubkästen, Griff, Arbeitsplatte aus der Materialliste des Kundensetups. Raum-Quelle: Kundenfoto als Unterlage (Bild aus dem Projektordner wird relativ gespeichert, sonst mit vollem Pfad; Schalter „Unterlage“, sobald ein Foto da ist), Freie Maße B × T × H, kein Raum.
- **Rückgängig:** Jede Änderung an einer Variante und am Stil des Blatts nimmt ⌘Z zurück und ⇧⌘Z wiederholt sie, auch die des Assistenten. Tippen in einem Feld zählt als ein Schritt.
- **Assistent:** In Draws weiß der Assistent Projekt, Variante, Stufe, Zone und gewählten Korpus. Er liest und ändert Konfigurator und Plan: Korpusse aus der Bibliothek setzen, Typ, Teilung, Anschlag, Höhe, Tiefe, Material; Ansicht, Blick, hervorgehobene Front und Stufe des Blatts; er nennt die Mängel des Blatts. Ein Foto, PDF oder eine Skizze im Assistenten wird zu Korpussen der offenen Zone; jede Maßzahl der Vorlage gilt als gegeben, was er annimmt, steht unter „Annahmen“, was unklar bleibt, unter „Offene Fragen“.
- **Herkunft:** Eingetippte Werte (Breite, Typ, Höhe, Tiefe, freie Maße) tragen den Punkt „gemessen“, aus dem Kundensetup gewähltes Material und Maße eines Korpus aus der Bibliothek „übernommen“. Was niemand angegeben hat, bleibt leer; es gibt keine erfundene Höhe und keine 0.
- **Küchen-Pack:** Maße, Fugen und Höhenlagen kommen aus dem Küchen-Pack des Kundensetups, in Ebenen Default, Firma, Werkstatt, Nutzer, Projekt; jede Ebene überdeckt nur, was sie setzt, und jeder Wert trägt Status (freigegeben, vorgeschlagen, offen) und Quelle. Ein installiertes Pack mit dem Namen aus dem Kundensetup legt über `ebenen` in pack.json weitere Ebenen dazu (eine Datei oder ein Ordner mit Dateien). Der Inspektor zeigt unter „Küchen-Pack“ die Werte, die den gewählten Korpus bestimmen; was nicht freigegeben ist, trägt einen Punkt, die Quelle steht im Hinweis. Die Fuge gilt je Frontkante und zwischen zwei Fronten; daraus entstehen die Frontmaße in der Teileliste und in der Maßkette.
- **Plan:** Ein Blatt auf der Musterseite des Kundensetups: Ansicht jeder Zone mit Maßkette je Segment und Gesamtmaß und Höhenkette ab Fertigfußboden (Sockel, Fronten, Arbeitsplatte, Oberschränke; Fugen ohne Zahl), Maßstab aus der Liste der Musterseite (der erste, in den alle gefüllten Zonen passen; passt keiner, zeigt das Blatt einen Hinweis und es entsteht kein PDF), rechts Geräte, Zubehör mit Korpuszahl, Materialien, unten der Plankopf mit den Feldern der Musterseite und dem Stempel der Stufe. Plankopf-Felder lesen Projektnummer, Kunde, Titel, Datum, Maßstab, Format, Stufe, Variante; jedes weitere Feld liest den gleichnamigen Eintrag unter `fields` in `projekt.json` (etwa `revision`, `zeichner`), sonst bleibt es leer. Auf dem Blatt wählt ein Klick den Korpus; Korpusse lassen sich dort wie im Konfigurator ziehen, auch von Zone zu Zone. Planvergleich ist ein Modus des Plans, kein eigener Editor: zwei Varianten nebeneinander, geänderte Segmente der aktuellen Variante umrandet, die Liste der Änderungen rechts, auch entfernte Segmente und entfallene Zonen.
- **Kompilieren** im Kopf von Konfigurator und Plan: „Plansatz als PDF“ legt das Blatt als Vektor-PDF über den Ordner-Stecker in die Rolle Präsentation PDF des Projektordners, Name nach dem Muster des Kundensetups (Vorgabe `<JJMMTT>_<Projekt>_Entwurf<Variante>_<Stufe>.pdf`), an der Variante steht danach „Im Projektordner abgelegt“. „Anfrage Tischler als Mail-Entwurf“ erzeugt dasselbe PDF, legt es mit Projekt ab (ist die Variante unverändert schon abgelegt, nimmt es diese Datei) und öffnet in Mail einen Entwurf mit dem PDF als Anhang und einem schlichten Text aus Zonen, Segmenten, Fächern, Korpuszahl, Material und Geräten.
- **Kundensetup:** Ein neutrales Beispiel liegt als `Resources/draws_setup.json` in der App: Materialliste mit Beschreibung, Schnellbreiten, Küchen-Pack mit den Startwerten aus cabinetclaude und dem Küchenwissen als Default-Ebene und den Studiowerten als Firmen-Ebene, Musterseite A3 quer mit Spalte und leerem Logo-Platz, Dateinamen-Muster.

## Offen

- Welche Editoren aus Alpha mitkommen, wählt der Bauherr aus der Funktionsliste.
- Preisquelle für das Preisband; 3D-Ansicht.
- Aufmaß meldet Änderungen an Varianten (Flag `surveyChanged`, Punkt am Editor Zeichnen im Stapel), sobald es ihn gibt; Aufmaß als Raum-Quelle kommt mit dem Editor Zeichnen.
- Kundensetup aus einem installierten Pack lesen statt aus der Datei in der App; Logo als Datei des Packs.
- Material „Aus Moodboard übernehmen“, sobald das Moodboard lebt.
- Teilkette je Objekt (Zeile, Insel, Hochschrank) statt einer Höhenkette über die ganze Zone.
- Projekt-Ebene des Küchen-Packs aus dem Projektordner; Werte freigeben in der App.
- Fächer hängen an der Stelle des Segments; wer davor ein Segment einschiebt, verschiebt sie.
- Den Mail-Entwurf im Stil des Nutzers schreibt später der Assistent ([alfa_mails.md](alfa_mails.md)); heute ist der Text schlicht.
- Plansatz mit mehreren Blättern, Kunden-Set, Planvergleich als PDF; Eingabe für Revision und Zeichner.
- Reihenfolge der Editoren im Bau.
- Variante löschen; Varianten, die noch in der Cloud liegen, erscheinen erst nach dem Laden.
- Vorlagen für den Assistenten vorbereiten wie in DrawingDude: Farbpalette aus Moodboards, Text und Rahmen aus Musterseiten, DXF und IDML.
- Die Werkzeuge Auswahl, Linie, Maß, Symbol, Text stehen im Editor Zeichnen und tun noch nichts.
