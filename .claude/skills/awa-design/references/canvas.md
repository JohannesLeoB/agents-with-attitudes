# Bögen und Canvases

## Bauteilbogen

- https://claude.ai/artifact/FNX3jdkMzPoRgmma5pndVj
- Alle Bauteile aus `Sources/Chrome` in jedem Zustand, hell und dunkel, mit Code-Name, Datei und Parametern. Dazu das Raster und `tokens.css`.
- Seite „Echte Ansichten“: Mail und Einstellungen aus dem Bau, mit Daten im schlimmsten Fall, je Zustand, Breite, Erscheinung und Sprache.
- Er ist der gültige Stand. Was nicht auf ihm steht, gibt es nicht.
- Neu erzeugen: Debug bauen (`utils/build_app.sh`), dann `utils/bauteilbogen.sh <app>`. Es schreibt nach .build/bauteilbogen. Veröffentlicht wird eine Kopie im Scratchpad ohne Doctype, in zwei Durchgängen, an denselben Link.

## Nachplanung

- https://claude.ai/artifact/DjF3CgtP9FBvGUu4ZjhnCG
- Jede Ansicht von alfa_os, aus dem Code erfasst: wozu, Daten, Eingaben, Aktionen, Zustände, was technisch fest ist. Oben je Ansicht die Fragen ans Design.
- Sie sagt, was eine Ansicht braucht. Wie sie aussieht, sagt der Entwurf.

## Ältere Canvases

- Leit-Canvas („CHEF 2910“) und Bau-Canvas sind Material. Links im README unter alfa_os, Übersicht in specs/entwuerfe.md.
- Ihre Werte sind alte Kopien von `tokens.css`.
- Formen und Ideen daraus werden am Bauteilbogen gemessen, nicht übernommen.

## Ein Entwurf

- Ein neuer Canvas vom Artifact-Typ „Design“, eine Seite je Gruppe von Ansichten.
- Er lädt `Resources/tokens.css` und setzt nur Bauteile aus dem Bauteilbogen ein.
- Ein neues Bauteil steht einzeln, mit allen Zuständen, Token-Namen und fehlenden Tokens.
- Je Ansicht: leer, lädt und Fehler mit, nicht nur voll. Dazu kurz die Antworten auf die Fragen der Nachplanung.

## Kran

- Chrome-Sitzungen des Bauherrn können Artifacts öffnen und neue anlegen. Aufträge gehen per Issue, Lieferung nach `~/alfa_earth/Eingang/design/`.
- Was in einer Prüfung fehlt oder schief ist und vorbereitet werden kann, geht als Issue an den Kran.
- Was der Kran liefert, ist Material. Es wird am Bauteilbogen geprüft.

## Design-Canvas bauen

- Eigenschaften an `dc-import` mit Bindestrich schreiben (`count-ton`). HTML schreibt Attributnamen klein.
- Keine Eigenschaft `name` an `dc-import` und keine Eigenschaft `from` an `x-import`. Beide wählen das Bauteil.
- Keine Liste (`sc-for`, `sc-if`) in `<table>`, `<tr>` oder `<tbody>`. Tabellen aus `div` mit `display: table`, Listen darin mit `display: contents`.
- Reset-Regeln mit `:where(.alfa)` schreiben, sonst schlagen sie Bauteil-Klassen.
- Der Canvas ist nur im Browser des Bauherrn zu sehen. Für den eigenen Blick lokal rendern; den Unterschied zur echten Laufzeit im Bericht nennen.
