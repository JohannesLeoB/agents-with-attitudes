# Kassette

Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut ist das Einlesen mit und ohne Beipackzettel („Neuer Datensatz aus Quelle“, „Neuer Bereich aus Kassette“). Es fehlen das Schreiben des Beipackzettels, das Ausgeben als Kassette und der Abgleich von Lieferung und Auftrag.

## Ziel

Daten, Bilder und Dokumente wandern als ein Paket zwischen Menschen, KIs und alfa_os, ohne dass jemand Spalten neu zuordnen muss.

## Was gilt

- Eine Kassette ist ein ZIP aus Daten (CSV oder JSON), Bildern, Dokumenten und einem Beipackzettel.
- Der Beipackzettel heißt `kassette.json`. Er enthält das Quellprofil (welche Spalte welche Rolle hat), die Packs und die Version.
- Ein fremdes ZIP ist eine Kassette ohne Beipackzettel.
- Kassetten bringen nur Daten, nie Code. Regeln stehen als kleine Ausdrücke wie `menge < mindest`; die App wertet sie aus.

## Einlesen

- Ohne Beipackzettel führt der Zuordnungs-Assistent: Quelle lesen, Spalten den Rollen zuordnen, Vorschau, Einlesen in einen neuen Datensatz. Die Rollen stehen im Menü in Gruppen: Bezeichnung, Bestand, Hersteller, Bild und Links, Elektrik, Maße, Sonstiges.
- Jede Zuordnung trägt einen Sicherheitspunkt: sicher, wahrscheinlich oder geraten.
- Der Zuordnungs-Assistent schreibt am Ende den Beipackzettel; das Quellprofil wird gespeichert.
- Mit Beipackzettel liest die App ohne Fragen ein.
- Ein eingelesener Datensatz bekommt einen Ordner unter alfa_earth › Datensätze als Quelle; der Stash hält nur den Cache.

## Ausgeben

- Der Export packt Daten, Bilder und Beipackzettel wieder als Kassette.

## Schnittstelle

- Die Schnittstelle ist das Dateiformat. Fremde KIs (Gemini, Haus-KIs von Anbietern) erzeugen Kassetten nach einer Anleitung, die alfa_os ausgibt (siehe [pack.md](pack.md)).

## Auftrag und Lieferung

- Gibt der Assistent eine Anleitung für eine fremde KI aus, trägt sie eine Auftragskennung: Pack, Version, Format des Beipackzettels, Ziel-Datensatz.
- Die gelieferte Kassette nennt diese Kennung im Beipackzettel.
- Beim Einlesen vergleicht die App Lieferung und Auftrag und zeigt „passt“ oder „passt nicht, weil …“ (fehlende Spalte, Regel nicht eingehalten, Bilder fehlen). Das ist eine Rückmeldung, kein Fehler.
- Wiederholt sich ein „passt nicht“, zeigt die App die Stelle. Wer das Pack pflegt, macht die `wissen.md` dort deutlicher.
- Herkunft eines Werts nennt damit auch den Auftrag, auf den er geliefert wurde.

## Fertig wenn

- Ein ZIP ohne Beipackzettel wird über den Zuordnungs-Assistenten eingelesen und hinterlässt einen Beipackzettel.
- Dieselbe Kassette liest beim zweiten Mal ohne Fragen ein.
- Eine Kassette aus Export und erneutem Einlesen ergibt dieselben Zeilen (siehe [herkunft.md](herkunft.md)).
- Ein Ausdruck in einer Kassette wird nur als Ausdruck ausgewertet; ausführbarer Inhalt wird nicht gestartet.

## Nicht

- Kein Code in Kassetten.
- Kein stilles Raten: Geratene Zuordnungen sind sichtbar.
