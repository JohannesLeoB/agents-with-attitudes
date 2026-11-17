# alfa_works

Der Bereich Projekte. Wörter: [GLOSSARY.md](../GLOSSARY.md). mykilOS Alpha ist Anschauungsmaterial, keine Vorlage; Vorgehen nach [umbau.md](umbau.md).

## Was ein Projekt ist

Ein Projekt ist ein Bündel aus verschiedenen Daten, die zu ihm gehören: Mails, Dateien, Kontakte, Warenkorb, Entwürfe aus [alfa_draws](alfa_draws.md), Angebote, Aufgaben. Die Daten liegen in ihren Quellen; das Projekt bündelt sie.

Jede Quelle hängt über einen Stecker am Projekt. Der Projektordner ist eine davon: ein ein- und ausgehendes Verzeichnis, angeschlossen über den Ordner-Stecker. Ordnerschema und Anschlüsse sind Einstellungen dieses Steckers; mit ihnen bildet er neue Projektordner, liest sie zurück und legt Dateien nach ihrer Rolle hinein.

## Woher die Angaben kommen

- Phase, Art, Kontakte und ähnliche Angaben sind Parameter. Sie kommen aus einer Quelle: einem Team-Bereich mit Kalender, einem eigenen Tracker zu Projekten, einem Stash oder einem Werkzeug wie ClickUp, Asana, Slack oder Google Kontakte.
- Ein Warenkorb ist nichts weiter als eine gehashte Zusammenschlüsselung außen liegender Einträge und Dateien: ein zeitweiliger Zusammenhang, kein eigener Datenbestand. In alfa_os ist er nur ein Knoten mit eigener Kennung, siehe [umbau.md](umbau.md).

## Ordner-Stecker

- Ordnerschema: Muster für neue Projektordner, Name `<JJJJ_NNN_Kunde_STR-Nr>`, darunter der Ordnerbaum. Eine Änderung gilt nur für neue Projekte; bestehende Ordner liest der Stecker an Jahr und Nummer am Anfang des Namens.
- Anschlüsse: je Rolle ein Ordner, etwa Eingang, Infos, Angebote raus und rein, Fragebogen, Präsentation-PDF, CAD, Gewerke, Fotos Mängel.
- Neues Projekt: nächste freie Nummer im Jahr, Ordner samt Baum wird angelegt.

## Offen

- Projekte sind fast wie ein Stash, nur leicht andersrum: Ein Datensatz holt über seinen Stecker Zeilen herein; ein Projekt bündelt, was draußen liegt, und bildet es dort, etwa seinen Ordner. Fest ist die Richtung bei keinem: Alles fließt im Kreis und hin und her, wie in einer großen Matrix. Ob Projekte eine Bauart aus denselben Bausteinen werden (Stapel, Bahnen, Karten, Stecker wie beim Datensatz), klärt der Umbau nach der ersten Fassung.

- Welche weiteren Daten zum Bündel gehören und woher sie kommen; Auswahl des Bauherrn aus der Funktionsliste.
- Was „Auf Standard zurücksetzen“ zurückholt, solange kein Standard-Schema feststeht; heute leert es den Entwurf.
- „Zuletzt geändert“ durchläuft den ganzen Projektordner; ob das bei großen Ordnern in Google Drive trägt, zeigt der Gebrauch.
- Zwei Wurzeln für Projekte: der Ordner-Stecker liest einen lokalen Ordner, Mail und Assistent arbeiten mit der Drive-Wurzel unter Einstellungen › Ordner. Welche führt und ob die andere ihr folgt.
