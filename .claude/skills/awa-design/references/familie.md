# Familie

Mail und Einstellungen sind am weitesten gefilzt. Sie sind die Referenz. Jeder weitere Bereich zieht an ihnen nach.

## Was die Familie heute trägt

| Rolle | Teil im Code | Form |
|---|---|---|
| Zeile in der Bahn | `LaneRow` | 36 hoch, Radius `row`, gewählt `inverse`, Hover Ring `lineStrong` |
| Kopf der Bahn | `LaneHead`, `HeaderTitle` | 44 hoch, Titel 13/500, Symbolknöpfe rund mit Ring |
| Befehlskopf | `CommandHead` | Knöpfe mit Hover `.fill`, Trenner, Rest in „Mehr“ |
| Textknopf | `TextButton` | Kapsel, Arten `accent`, `neutral`, `signal`, `plain`, `quiet`, `sheet`, `inverse` |
| Symbolknopf | `SymbolButton` | 28 rund, Ring `lineStrong` |
| Einstellzeile | `SettingsRow` | Feld links, Wert/Steuerung rechts (höchstens 0.6), Haarlinie innen 16 |
| Abschnittstitel | `BlockHead` | small, `inkTertiary`, ohne Symbol |
| Kachel | `SettingsTile` | 112 hoch, `well`, gewählt `inverse` |
| Karte, Kartenstapel | `CardFace`, `CardStack` | Lack, Tiefe in Graustufen `stack.*` |
| Stapel unten links | `AccountDeck` (zieht nach `Sources/Chrome`) | Kopf mit Hauptaktion, Karten darunter |
| Hinweis | `Notice` | `well`, Symbol im Ring, Ton nach Art |
| Segmente | `SegmentedControl` | Ring außen, gewählt `inverse` |

Die Kurznummern im Bau-Canvas (`K..`) zeigen auf diese Teile.

## Abweichungen, die bekannt sind

- Stash zeichnet mit eigener Token-Abschrift und eigenen Teilen (Befund an #18). Sichtbar: Auswahl in vier Formen, Knöpfe ohne Ring, eckige Knöpfe, Abschnittstitel in Großbuchstaben mit Symbol, Werte in gefüllten Blöcken, Fenster über allem beim Scannen, leerer Streifen beim Falten.
- Offen im Gespräch: Feld und Wert als Zeile, als Block oder als Formular. Neigung: eine Form, die Detailansicht ist selbst das Formular.

## Farbe

- Entwickelt wird in neutralen Entwicklerfarben. Bunt kommt später als Austausch der Werte, nicht der Formen.
- Gruppen unterscheiden sich vorerst an Marke und Symbol. Gruppenplätze dürfen als Token-Namen vorgesehen sein, mit neutralen Werten.
- Glas (`surface.*.glass`), Akzentfarbe des Systems und Stimmungsfarben (`color.mood.*`) sind Stoff für später.

## Zweite Familie

Die Kreativbereiche (Draws, Aufmaß, Skizze, Moodboard, Konfigurator, Planvergleich, ELT) teilen sich eine Arbeitsfläche mit Werkzeugpalette, Ebenen, Unterlage, Lineal und Raster, Zoom, Fassungen, Ausgabe über Vorlagen und Herkunft je Zahl. Ihre Teile werden von Anfang an gemeinsam gezeichnet. Die Schale bleibt dieselbe.

## Im Bau-Canvas

- Seite „Familie“: sechs Bereiche als Gerüst mit ihren Teilen und Abweichungen, das Fenster aus den Nennern und die Ahnentafel der Teile über alle Stände. Seite „Atlas“: Werte und Namen der Stände nebeneinander. Erzeugt von `tools/familie.py` und `tools/atlas.py`.
