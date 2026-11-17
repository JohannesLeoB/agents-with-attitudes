# alfa_works

Der Bereich Projekte. Wörter: [GLOSSARY.md](../GLOSSARY.md). mykilOS Alpha ist Anschauungsmaterial, keine Vorlage; Vorgehen nach [umbau.md](umbau.md).

## Was ein Projekt ist

Ein Projekt ist ein Bündel aus verschiedenen Daten, die zu ihm gehören: Mails, Dateien, Kontakte, Warenkorb, Entwürfe aus [alfa_draws](alfa_draws.md), Angebote, Aufgaben. Die Daten liegen in ihren Quellen; das Projekt bündelt sie.

Jede Quelle hängt über einen Stecker am Projekt. Der Projektordner ist eine davon: ein ein- und ausgehendes Verzeichnis, angeschlossen über den Ordner-Stecker. Ordnerschema und Anschlüsse sind Einstellungen dieses Steckers; mit ihnen bildet er neue Projektordner, liest sie zurück und legt Dateien nach ihrer Rolle hinein. Sie stehen unter Einstellungen › Projekte, zusammen mit dem Projektordner, der den lokalen Ordner und die Drive-Wurzel in einer Karte zeigt. Lokaler Ordner und Drive sind beide Quellen hinter Steckern; keine führt.

## Woraus es gebaut ist

Projekte, Kunden und das, was dazugehört, sind kein eigenes Gebäude. Es sind dieselben Bausteine wie im Rest von alfa_os, anders zusammengesetzt: ein Knoten mit eigener Kennung, Stecker zu den Quellen (Ordner, Mail, Kontakte, Werkzeuge), Bahnen, Stapel und Karten wie im Stash, Varianten aus [alfa_draws](alfa_draws.md), Packs und Musterseiten aus dem Kundensetup. Ein Kunde ist ein Kontakt aus einer Quelle, mit Verbindungen zu seinen Projekten.

Die Arbeitskraft kommt genauso dazu: Menschen und Teams, Aufgaben, Termine und Stunden sind weitere Knoten und Stecker (Kalender, ClickUp, Asana, Clockodo, ein Team-Bereich). Ein Mensch hängt an Teams, Aufgaben und Stunden; eine Stunde an Mensch, Projekt und Aufgabe.

Geld und Sales ebenso: Angebot, Auftrag, Rechnung, Warenkorb, Katalogpreis und Budget sind Knoten an denselben Projekten und Kunden; ihre Quellen sind Stecker (sevDesk, Katalog, Preiswissen). Das Rechnen bis auf den Cent bleibt beim Werkzeug vor dem Stecker ([umbau.md](umbau.md)); alfa_os verbindet und zeigt: was angeboten, beauftragt, berechnet und an Stunden verbraucht ist.

Jeder Preis kommt aus seiner Quelle: Stashes, Preise von Tischlern und anderen Gewerken, Fahrt- und Reisekosten, Schätzpreise ([alfa_can_estimate](../GLOSSARY.md)), Stundensätze, Zeichnungen und Angebote in den Dateien der Projekte. Er trägt seine [Herkunft](herkunft.md) mit; ein Preisband zeigt, aus welchen Preisen welcher Quellen es sich zusammensetzt.

## Woher die Angaben kommen

- Phase, Art, Kontakte und ähnliche Angaben sind Parameter. Sie kommen aus einer Quelle: einem Team-Bereich mit Kalender, einem eigenen Tracker zu Projekten, einem Stash oder einem Werkzeug wie ClickUp, Asana, Slack oder Google Kontakte.
- Ein Warenkorb ist eine Liste von Verweisen auf Einträge und Dateien, die anderswo liegen: ein zeitweiliger Zusammenhang mit eigener Kennung, ohne eigenen Datenbestand ([umbau.md](umbau.md)). Ein Verweis auf einen Stash-Eintrag ist Datensatz, Position und Menge; der Warenkorb liegt in den Angaben des Projekts. Die Akte zeigt ihn; ein Klick öffnet den Eintrag im Stash. Der Assistent legt Material nur über den Warenkorb ins Projekt.
- Material aus einem Stash steht im Projekt als Liste von Verweisen auf Artikel. Ein Projekt im Stash verweist auf sein Projekt hier; Name und Nummer, die der Stash noch selbst hält, gelten nur ohne Verweis.

## Aus einer Mail

Leads und Projekte können aus einer Mail entstehen; wie, steht in [alfa_mails.md](alfa_mails.md).

## Ordner-Stecker

- Ordnerschema: Muster für neue Projektordner, Name `<JJJJ_NNN_Kunde_STR-Nr>`, darunter der Ordnerbaum. Eine Änderung gilt nur für neue Projekte; bestehende Ordner liest der Stecker an Jahr und Nummer am Anfang des Namens. „Leeren“ leert Schema und Anschlüsse sofort, Rückgängig holt beides zurück.
- Anschlüsse: je Rolle ein Ordner, etwa Eingang, Infos, Angebote raus und rein, Fragebogen, Präsentation-PDF, CAD, Gewerke, Fotos Mängel.
- Neues Projekt: nächste freie Nummer im Jahr, Ordner samt Baum wird angelegt.
- Angaben: eine kleine JSON-Datei in der Wurzel des Projektordners, Name als Einstellung (anfangs `projekt.json`). Der Stecker schreibt nur die Schlüssel, die sich geändert haben, und lässt fremde stehen. Liegt die Datei nur in der Cloud oder lässt sie sich nicht lesen, lädt die Liste sie nicht herunter: Das Projekt steht unter Aktiv (oder Leads) mit dem Hinweis „Angaben in der Cloud“ bzw. „Angaben nicht lesbar“, und nichts wird geschrieben, bis sie da ist; das Öffnen der Akte stößt den Download an. Die Datei zählt nicht zu „Zuletzt geändert“ und steht nicht im Ordnerbaum.
- Leads: eigener Ordner unter dem Ordner der Projekte, Name als Einstellung (anfangs `_LEADS`); ein Lead heißt nach Kunde und Projektname. „Zum Projekt machen“ verschiebt ihn mit neuer Nummer nach oben und legt den Baum an.

## Angaben und Formular

- Ein Projekt trägt Angaben: Phase, Art, Titel neben dem Kunden, Favorit, Lead, Archiviert, „Nachtrag zu“, Notiz, Warenkorb und Felder des Projektformulars. Sie liegen in der Quelle, nicht in der App; jeder Stecker liest und schreibt sie für sich.
- Phasen, Arten, was angelegt werden kann und das Projektformular sind Firmenvorgabe unter Einstellungen › Projekte, Abschnitt „Projektformular“. Das Formular hat Abschnitte mit Feldern, die an- und ausgeschaltet werden; die Akte zeigt die angeschalteten, leere Felder gesammelt als „Leer · …“. Die Vorbelegung steht in `Resources/project_form.json`.
- Links stehen Aktiv, Favoriten, Leads, Unvollständig (Phase, Art oder Kunde fehlen) und Archiviert. „Ordnen“ in der Mitte sortiert nach Nummer, Name, Datum oder Art, von Hand oder gruppiert nach Art, Phase oder Kunde. Von Hand zieht man Projekte in Liste oder Kacheln an ihre Stelle. Zieht man ein Projekt links auf Favoriten, Archiviert oder eine Phase oder Art, bekommt es diese Angabe; ebenso beim Ziehen in eine andere Gruppe. Die Ordnung ist der eigene Zustand jedes Nutzers, keine Vorgabe der Firma.
- Anlegen: Projekt, Lead oder Nachtrag, in der rechten Bahn. Kunde, Projektname, Straßenkürzel; der Stecker schlägt Nummer, Ordnername und Ordnerbaum vor. Ein Lead bekommt keine Nummer; „Zum Projekt machen“ holt sie nach. Ein Nachtrag ist ein eigenes Projekt mit Verweis auf sein Projekt.
- Kopf der Akte: Favorit, Ordner öffnen, Zum Projekt machen, Nachtrag anlegen, Archivieren mit Rückgängig, Wieder aktiv.

## Offen

- Menschen am Arbeiten: Kontakte sind kein Einstellungsthema, sondern eine eigene Datenbank aus ihren Quellen (Google Kontakte und andere). Jede Quelle hängt über ihren Stecker: Google Kontakte, Kontakte von macOS, Outlook, sevDesk-Kunden, eine Airtable-Tabelle, vCards in einem Ordner, Absender aus Mails als Vorschlag. Derselbe Mensch aus zwei Quellen ist ein Knoten mit zwei Herkünften. Die Ansicht wird aus den Stash-Bausteinen gebaut und mit dem gefüllt, was zu Menschen gehört: Aufgaben (ClickUp, Asana), Zeiten (Clockodo), Team. In den Einstellungen stehen davon nur die Stecker. Bis die Ansicht steht, liegen eigene Kontakte, Vorschläge aus Absendern und die Kontaktquellen als ein Eintrag „Kontakte“ unter Verbindungen.
- Projekte sind fast wie ein Stash, nur leicht andersrum: Ein Datensatz holt über seinen Stecker Zeilen herein; ein Projekt bündelt, was draußen liegt, und bildet es dort, etwa seinen Ordner. Fest ist die Richtung bei keinem: Alles fließt im Kreis und hin und her, wie in einer großen Matrix. Ob Projekte eine Bauart aus denselben Bausteinen werden (Stapel, Bahnen, Karten, Stecker wie beim Datensatz), klärt der Umbau nach der ersten Fassung.

- Welche weiteren Daten zum Bündel gehören und woher sie kommen; Auswahl des Bauherrn aus der Funktionsliste.
- „Zuletzt geändert“ durchläuft den ganzen Projektordner; ob das bei großen Ordnern in Google Drive trägt, zeigt der Gebrauch.
- Werkzeuge an der Akte („Werkzeug öffnen“, etwa Aufmaß oder Moodboard) kommen, sobald es die Werkzeuge gibt.
- Anlegen eines Kontakts aus Projekte wartet auf einen Kontakt-Stecker, der schreiben kann.
- Phase und Art aus anderen Quellen (Tracker, ClickUp, Stash) braucht Stecker, die Angaben liefern; welcher führt, wenn zwei liefern.
- Mail und Assistent haben heute eine eigene Einstellung „Drive-Wurzel“; sie holen ihren Ordner künftig über denselben Ordner-Stecker wie Projekte, eine eigene Wurzel gibt es dann nicht mehr.
