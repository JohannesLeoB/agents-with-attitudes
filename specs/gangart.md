# Gangart

Wörter: [GLOSSARY.md](../GLOSSARY.md). Stand im Glossar: im Bau.

## Ziel

Jeder Bereich und jeder Datensatz arbeitet so verspielt oder nüchtern, wie es zu den Menschen davor passt.

## Was gilt

- Eine Gangart reicht von verspielt (Kacheln und Galerie zuerst, Federn, Covers) bis nüchtern (Tabelle zuerst, Tastatur, Mehrfachauswahl, Bewegung knapp).
- Sie ändert Vorgaben und Bewegung, nie welche Gesten es gibt. Ziehen geht in jeder Gangart.
- Was ankommt, ist das Ergebnis einer Handlung, egal ob gezogen, geklickt oder dem Assistenten gesagt.
- Mitten in einer Geste gibt es keine Rückfrage; Rückgängig danach genügt.
- Die Systemeinstellung „Bewegung reduzieren“ wirkt immer.

## Bedienung

- Je Bereich gibt es in den Einstellungen den Abschnitt „Bedienung“ mit Schaltern:
  - Ziehen
  - Bewegung: voll, knapp, aus
  - Bahn automatisch aufklappen
  - Doppelklick einen Schritt nach rechts
  - Blob schütteln
  - Galerie und Covers
  - Vorschläge des Assistenten
- Eine Gangart setzt die Schalter als Vorlage. Wird einer einzeln geändert, heißt die Gangart „Eigene“.
- Das Tempo hat einen Regler mit ruhig, natürlich, flink. Er steht als Token in `Resources/tokens.json`.
- Vorlagen:
  - Verspielt: Tempo natürlich, Bewegung voll, alle Schalter an.
  - Nüchtern: Tempo flink, Bewegung knapp; Ziehen und Vorschläge des Assistenten an; Bahn automatisch aufklappen, Doppelklick einen Schritt nach rechts, Blob schütteln, Galerie und Covers aus.
- Die Gangart gilt je Bereich. Sie wird in den Einstellungen gespeichert, steht auf der Karte des Bereichs im Abschnitt „Bedienung“ und wird beim Start auf den Bereich angewandt.
- Ohne gespeicherte Wahl gilt Verspielt. Fehlt einer gespeicherten Gangart ein Schalter, gilt dafür der Wert aus Verspielt.
- Heute wirkt das Tempo auf das Ziehen im Stash; die übrigen Schalter werden gespeichert und gezeigt, bevor sie wirken.

## Fertig wenn

- Je Bereich lässt sich eine Gangart wählen und ihre Schalter erscheinen im Abschnitt „Bedienung“.
- Ein geänderter Schalter nennt die Gangart „Eigene“.
- In jeder Gangart lässt sich ziehen.
- Mit „Bewegung reduzieren“ im System bewegt sich nichts mehr als nötig, gleich welche Gangart gilt.
- Der Tempo-Regler wirkt auf alle Bewegungen.

## Nicht

- Keine Gangart streicht eine Geste.
- Keine Rückfrage mitten in einer Geste.

## Offen

- Der Schalter „Ziehen“ steht in der Liste, aber keine Gangart streicht eine Geste. Bis der Bauherr entscheidet, ist er in jeder Vorlage an und lässt sich nicht ausschalten.
- Die Werte beider Vorlagen sind ein Vorschlag; der Bauherr entscheidet sie, besonders, ob „Vorschläge des Assistenten“ in Nüchtern an bleiben.
- Braucht ein Datensatz eine eigene Gangart neben der seines Bereichs?
