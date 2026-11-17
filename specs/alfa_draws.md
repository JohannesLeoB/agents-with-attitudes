# alfa_draws

Der Bereich in alfa_os für Zeichnen, Aufmessen und Rendern. Wörter: [GLOSSARY.md](../GLOSSARY.md). Vorlage ist mykilOS Alpha, wo das alles schon läuft. Gebaut wird es neu in der Gestaltung von alfa_os: sauberere Ansichtsbereiche, ordentlichere Wege, und was nicht gebraucht wird, fällt weg.

## Ziel

Aus einem Raum wird ein Entwurf und aus dem Entwurf alles, was andere brauchen: Pläne für Gewerke, ein Set für den Kunden, ein Rendering.

## Was dazugehört

- **Aufmaß:** Foto oder Plan, darauf Maße, Symbole und Ebenen. Ergebnis ist ein Aufmaß-Plan mit Plankopf.
- **Konfigurator:** je Projekt Varianten, Zonen, Segmente und Material, Ansicht und 3D. Dazu eine Preisspanne aus Katalog und Preiswissen.
- **Moodboard:** Seiten mit Bildern aus dem Katalog oder aus Dateien, beschriftet aus den Katalogdaten.
- **Plan und Atelier** sowie weitere Editoren, dazu der Planvergleich.
- **Rendering:** Der Konfigurator liefert Szene und verbindliche Geometrie als Auftrag an eine Bild-KI; das Bild hält die Geometrie.

## Wie es zusammenhängt

- Jeder Entwurf gehört zu einem Projekt und liegt in dessen Projektordner in [alfa_earth](alfa_earth.md).
- Material und Geräte kommen aus den Datensätzen, Preise aus dem Preiswissen.
- Ausgaben sind PDFs für Gewerke und Kunden, Entwürfe in Mail und Aufträge an fremde Werkzeuge über ein [Pack](pack.md) mit Vehikel.

## Material

- Paket „DrawingDude“ im Drive: `Meine Ablage/AGENTS ALLSTARS/agents allstars/10_apps /alfa_os os draws creative/draws anatomy`. Maßgeblich ist darin nur `07-VORGABEN-JOHANNES-WOERTLICH.md`; alles andere ist Vorschlag (geprüft in `06-PRUEFUNG-ERFUNDEN.md`). Brauchbar: die Originale in `inputs/` (Aufmaß-Vorlage A3, DWG-Layouts A0–A3, Moodboards, Präsentation, Grundriss), das Testobjekt mit Soll-Maßketten, die Prüfberichte. Der Swift-Kern dort ist nie kompiliert.
- Kern der Vorgaben: auto-bemaßte, maßstäbliche Maß-, Drei-Seiten- und Kundenansichten, Isometrie in Schritten, Perspektive, Renderings im Stil der CI, gezeichnet auf den Vorlageblättern nach Auswahl und Theme; CI und Vorlagen nie fest im Code, sondern als austauschbare Packs.
- Die laufende App Alpha: Aufmaß, Konfigurator, Moodboard, Plan, Atelier (Funktionsliste im Eingang von alfa_earth unter `mykilos/`).

## Offen

- Welche Editoren aus Alpha mitkommen, wählt der Bauherr aus der Funktionsliste.
- Reihenfolge der Editoren im Bau.
