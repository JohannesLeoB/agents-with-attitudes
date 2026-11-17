# alfa_assists

Der Assistent in der App. Wörter: [GLOSSARY.md](../GLOSSARY.md). Stand im Glossar: Assistent läuft, Formular ausfüllen fehlt noch, siehe Offen.

## Ziel

Der Assistent erledigt, wofür der Nutzer sonst im Browser nachschlagen und herüberkopieren würde: Er holt die Angaben selbst und trägt sie in die Formulare der App ein. Der Nutzer sieht jeden Wert mit seiner Herkunft und schickt selbst ab.

## Formular ausfüllen

### Was gilt

- Gilt für jedes Feld und jedes Formular von alfa_os: Konten, Kontakte, Lieferanten, Datensätze, Einstellungen.
- Der Assistent liest das offene Formular: welche Felder es gibt, welche schon gefüllt sind und was die App selbst schon versucht hat (etwa die Serversuche bei Mail-Konten).
- Er sucht in dieser Reihenfolge: in der App (eingebaute Listen, Kontakte, Datensätze), dann in dem, was der Mac weiß, dann im Netz (DNS-Einträge, Seiten und Hilfen von Anbietern, Websuche).
- Ins Netz geht nur, was die Suche braucht: bei einer Mail-Adresse die Domain, nicht die ganze Adresse und keine anderen Felder. Eine Anfrage braucht keine Freigabe vorher; der Nutzer sieht danach, was gefragt wurde.
- Was er einträgt, ist ein Vorschlag mit Herkunft: woher (Liste der App, DNS, Seite des Anbieters, Mac) und wie sicher. Es gilt [Herkunft](herkunft.md): Was er nicht findet, lässt er leer.
- Felder, die der Nutzer schon gefüllt hat, überschreibt er nicht. Weicht sein Fund davon ab, sagt er es.
- Abschicken, Anmelden, Speichern drückt der Nutzer. Der Assistent füllt nur.
- Ein Rückgängig stellt das Formular wieder her, wie es vor dem Ausfüllen war.
- Ist in der [Gangart](gangart.md) „Vorschläge des Assistenten“ an, bietet er das Ausfüllen an, wenn ein Formular hängen bleibt (etwa „Keine Server gefunden“). Sonst füllt er auf Bitte.

### Was der Mac weiß

- Was der Nutzer auf dem Mac mit automatischem Ausfüllen bekommt, darf die App auch nutzen: die eigene Karte in Kontakte (Name, Adresse, Telefon, Mail), Passwörter und Zugangscodes aus der App „Passwörter“ und dem Schlüsselbund, Einträge in [alfa_alcatraz](alfa_alcatraz.md).
- Geheimnisse (Passwörter, App-Passwörter, Zugangscodes, Schlüssel) kommen über den Weg von macOS ins Feld: Das System fragt wie beim automatischen Ausfüllen nach Touch ID oder Passwort und setzt den Wert ein. Der Assistent sieht den Wert nicht, gibt ihn an kein Sprachmodell und schickt ihn nicht ins Netz.
- Gibt es auf dem Mac kein passendes Geheimnis, sagt der Assistent, wo der Nutzer es bekommt, etwa im Kundenbereich des Anbieters.

### Erstes Formular: Mail-Konto

- Aus der Adresse die Domain, aus ihren MX-Einträgen der Anbieter, aus der Hilfe des Anbieters Server, Port und Sicherheit für Ein- und Ausgang. Benutzername ist meist die ganze Adresse.
- Das Passwort kommt über das automatische Ausfüllen von macOS, wenn der Mac eines für den Anbieter kennt.
- Gibt es zwei gängige Wege (etwa Ausgang über 465 mit SSL/TLS oder 587 mit STARTTLS), trägt er einen ein und nennt den anderen.

## Fertig wenn

- Im Formular Mail-Konten füllt der Assistent auf Bitte Server, Port, Sicherheit und Benutzername für eine Adresse, deren Anbieter die Serversuche nicht findet.
- Jedes so gefüllte Feld zeigt auf Wunsch seine Herkunft.
- Kennt der Mac ein Passwort für den Anbieter, landet es nach der Rückfrage von macOS im Feld; Verlauf und Anfragen des Assistenten enthalten den Wert nicht.
- Kennt der Mac keines, bleibt das Feld leer, und der Assistent sagt, woher das Passwort kommt.
- Ein vom Nutzer gefülltes Feld bleibt unverändert.
- Ein Rückgängig stellt den Stand vor dem Ausfüllen her.
- Nichts wird abgeschickt, ohne dass der Nutzer drückt.
- Die Anfragen ins Netz enthalten die Domain, nicht die ganze Adresse, und lassen sich danach ansehen.

## Nicht

- Kein Geheimnis im Klartext beim Assistenten, im Verlauf, bei einem Sprachmodell oder im Netz.
- Kein Abschicken, kein Konto anlegen, keine Bedingungen bestätigen.
- Nichts erfinden, nichts still überschreiben.
- Keine Formulare fremder Apps oder Webseiten, nur Formulare von alfa_os.

## Offen

- Wort und Code-Name: Zeile im Glossar und Name des Werkzeugs im Assistenten.
- Wie macOS einer App Passwörter aus „Passwörter“ und Schlüsselbund herausgibt (automatisches Ausfüllen in eigenen Feldern, Anbieter für Anmeldedaten, Bindung an die Domain), muss der Bau in Apples aktueller Dokumentation nachlesen. Möglich ist, dass macOS ein Passwort nur für eine Domain herausgibt, die mit der App verknüpft ist.
