# Bau-Canvas

## Aufbau

- Ein Canvas vom Artifact-Typ „Design“. Seiten: Schablonenkasten, dann je Bereich eine Seite.
- `project/kasten/werte.css`: alle Werte aus `Resources/tokens.json` als CSS-Variablen, Erscheinungen hell, hellgrau, dunkel. Erzeugt, nie von Hand geändert.
- `project/kasten/bauteile.css`: die Formen. Jede Regel nennt ihre Quelle im Code. Werte nur über Variablen. Werte aus dem Code, die nicht in der Token-Datei stehen, heißen `--sv-*` und stehen auf der Übersicht als Vorschlag.
- `project/K..-Name.dc.html`: ein Bauteil. Allein geöffnet ist es sein Bogen mit allen Zuständen. Eingesetzt (`<dc-import … drin="{{ja}}">`) ist es eine einzelne Instanz.
- `project/E-*.dc.html`: Etagen. Sie setzen nur Bauteile ein. Container wie Fenster, Bahn und Karte tragen ihre Kurznummer von Hand.

## Gelernt

- Eigenschaften an `dc-import` mit Bindestrich schreiben (`count-ton`). HTML schreibt Attributnamen klein, aus `countTon` würde `countton`.
- Keine Eigenschaft `name` an `dc-import` und keine Eigenschaft `from` an `x-import`. Beide wählen das Bauteil.
- Keine Liste (`sc-for`, `sc-if`) in `<table>`, `<tr>` oder `<tbody>`. Der Parser schiebt sie aus der Tabelle. Tabellen aus `div` mit `display: table`, Listen darin mit `display: contents`.
- Reset-Regeln mit `:where(.alfa)` schreiben, sonst schlagen sie Bauteil-Klassen.
- Ein eingesetztes Bauteil setzt kein eigenes `.alfa`, damit es Erscheinung und Werte der Etage erbt.
- Tracking steht in der Token-Datei als Anteil der Schriftgröße, im CSS also in `em`.
- SwiftUI-Schatten: Unschärfe der Token-Datei ist die CSS-Unschärfe; Kontur-Schichten (Unschärfe 0, Ausdehnung ≠ 0) sind `0 0 0 <spread>`.
- Das Maßblatt aus „Abzug sichern …“ enthält bisher nur das Fenster. Nachmessen geht erst, wenn benannte Elemente darin stehen.

## Werkzeuge

- `tools/tokens2css.py <tokens.json> <commit> > kasten/werte.css`: Werte übertragen.
- `tools/bau.py` mit `teile2.py`, `teile3.py`, `etagen.py` und `stash.py`: schreibt alle `.dc.html` und `canvas.json` nach `$CANVAS_ROOT` (Vorgabe `./canvas/project`). `tools/kasten/bauteile.css` dorthin unter `kasten/` legen. Bodies und Varianten stehen von Hand im Skript; das Skript wiederholt nur das Gerüst.
- `tools/atlas_auszug.py <staende.json> <atlas.json>`: liest Werte und Token-Namen aus mehreren Ständen (JSON, CSS, `.dc.html`), legt Farben nach ΔE zusammen, zählt nach Ständen und baut die Matrix der Kernrollen. `tools/atlas.py` macht daraus die Seite „Atlas“, wenn `ATLAS_JSON` gesetzt ist. Nur technische Dateien einlesen, keine Berichte.
- Hochgeladene Dateien (Schrift, Logos) stehen im Canvas als `/_blob/<id>`; die IDs stehen in `bau.py`.
- `tools/vorschau/`: `server.py <projekt>` liefert die Dateien mit Bildtypen aus, `vorschau.html?f=<datei>&p=<props>` rendert eine Datei, `shot.js` fotografiert mit Playwright. Für den lokalen Blick die hochgeladenen Dateien unter `_blob/<id>` ins Projekt legen.
- Ältere Canvases im Format „omelette“ laufen lokal mit ihrer eigenen `support.js`: Dateien lesen, mit `python3 -m http.server` ausliefern, mit Playwright öffnen. Zustände über die Vorgaben in `data-props` setzen.

## Prüfen

- Der Canvas selbst ist nur im Browser des Bauherrn zu sehen. Für den eigenen Blick die Vorschau unter Werkzeuge.
- Ein Blick je Runde, dann korrigieren, dann hochladen. Den Unterschied zwischen Nachbau und echter Laufzeit beim Bericht nennen.
