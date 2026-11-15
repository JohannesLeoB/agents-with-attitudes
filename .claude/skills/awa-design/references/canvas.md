# Bau-Canvas

## Aufbau

- Ein Canvas vom Artifact-Typ „Design“. Seiten: Schablonenkasten, dann je Bereich eine Seite.
- `project/kasten/werte.css`: alle Werte aus `Resources/tokens.json` als CSS-Variablen, Erscheinungen hell, hellgrau, dunkel. Erzeugt, nie von Hand geändert.
- `project/kasten/bauteile.css`: die Formen. Jede Regel nennt ihre Quelle im Code. Werte nur über Variablen. Werte aus dem Code, die nicht in der Token-Datei stehen, heißen `--sv-*` und stehen auf der Übersicht als Vorschlag.
- `project/K..-Name.dc.html`: ein Bauteil. Allein geöffnet ist es sein Bogen mit allen Zuständen. Eingesetzt (`<dc-import … drin="{{ja}}">`) ist es eine einzelne Instanz.
- `project/E-*.dc.html`: Etagen. Sie setzen nur Bauteile ein. Container wie Fenster, Bahn und Karte tragen ihre Kurznummer von Hand.

## Gelernt

- Eigenschaften an `dc-import` mit Bindestrich schreiben (`count-ton`). HTML schreibt Attributnamen klein, aus `countTon` würde `countton`.
- Keine Eigenschaft `name` an `dc-import`. Sie wählt das Bauteil.
- Reset-Regeln mit `:where(.alfa)` schreiben, sonst schlagen sie Bauteil-Klassen.
- Ein eingesetztes Bauteil setzt kein eigenes `.alfa`, damit es Erscheinung und Werte der Etage erbt.
- Tracking steht in der Token-Datei als Anteil der Schriftgröße, im CSS also in `em`.
- SwiftUI-Schatten: Unschärfe der Token-Datei ist die CSS-Unschärfe; Kontur-Schichten (Unschärfe 0, Ausdehnung ≠ 0) sind `0 0 0 <spread>`.
- Das Maßblatt aus „Abzug sichern …“ enthält bisher nur das Fenster. Nachmessen geht erst, wenn benannte Elemente darin stehen.

## Prüfen

- Der Canvas selbst ist nur im Browser des Bauherrn zu sehen. Für den eigenen Blick: die Dateien lokal mit einem kleinen Nachbau der Laufzeit rendern (Löcher, `sc-if`, `sc-for`, `dc-import`) und mit Playwright fotografieren. Hochgeladene Dateien unter `_blob/` lokal ablegen.
- Ein Blick je Runde, dann korrigieren, dann hochladen. Den Unterschied zwischen Nachbau und echter Laufzeit beim Bericht nennen.
