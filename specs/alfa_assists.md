# alfa_assists

Der Assistent in der App. Wörter: [GLOSSARY.md](../GLOSSARY.md). Der Assistent läuft. Ein Mail-Konto ausfüllen kann er noch nicht; PDF-Formulare füllt er.

## Ziel

Der Assistent nimmt dem Nutzer ab, was er sonst im Browser nachschlagen und herüberkopieren würde. Er holt die Angaben und trägt sie in der App ein.

## Formular ausfüllen

### Beispiel

Ein Mail-Konto soll in die App. Das Formular ist offen, die Adresse steht drin, die Serversuche der App meldet „Keine Server gefunden“. Alles andere ist leer.

Der Nutzer bittet den Assistenten, es auszufüllen. Der Assistent:

1. nimmt aus der Adresse die Domain und fragt deren MX-Einträge ab. Sie zeigen auf IONOS. Dass die Webseite der Domain woanders liegt, spielt für die Mail keine Rolle.
2. trägt die Werte des Anbieters ein: IMAP-Server `imap.ionos.de`, Port 993, SSL/TLS; SMTP-Server `smtp.ionos.de`, Port 465, SSL/TLS; Benutzername die ganze Adresse.
3. nennt den zweiten gängigen Weg für den Ausgang: Port 587 mit STARTTLS.
4. sagt zum Passwort, dass IONOS keine App-Passwörter kennt und das Passwort des Postfachs gemeint ist. Kennt der Mac es, kommt es über das automatische Ausfüllen ins Feld.
5. lässt den Nutzer auf „Anmelden“ drücken.

Ohne Assistent hätte der Nutzer die Werte im Browser gesucht und Feld für Feld herüberkopiert.

### Was gilt

- Der Assistent ist für solche Besorgungen grundsätzlich offen, nicht nur für Mail-Konten: überall, wo der Nutzer sonst etwas nachschlagen und herüberkopieren würde.
- Er schaut zuerst, was das Formular schon hat und was die App schon versucht hat, dann sucht er in der App, auf dem Mac und im Netz.
- Was der Mac dem Nutzer per automatischem Ausfüllen anbietet, darf die App auch nutzen: die eigene Karte in Kontakte, Passwörter aus „Passwörter“ und Schlüsselbund, Einträge in [alfa_alcatraz](alfa_alcatraz.md).
- Was er findet, zeigt er mit Herkunft. Was er nicht findet, lässt er leer ([Herkunft](herkunft.md)).
- Ein Passwort kommt nur über das automatische Ausfüllen von macOS ins Feld.
- Abschicken drückt der Nutzer selbst.

## Fertig wenn

- Das Beispiel oben läuft in der App: Der Assistent füllt das Mail-Konto aus, und der Nutzer muss nur noch das Passwort bestätigen und „Anmelden“ drücken.
- Jedes so gefüllte Feld zeigt auf Wunsch, woher der Wert kommt.

## Kleiner Kollege

Der Assistent arbeitet eine Aufgabe ab wie ein Kollege am Nachbartisch, nach dem Vorbild von Claude Code, nur kleiner.

- Er arbeitet, bis die Aufgabe erledigt ist. Es gibt keine Höchstzahl an Schritten und keine Zeitgrenze. Der Nutzer hält ihn mit dem Knopf im Eingabefeld an; was bis dahin gelesen wurde, bleibt im Gespräch.
- alfa_earth ist der Dateiordner des Nutzers: Dort liest, schreibt und ändert der Assistent Dateien bis auf Weiteres ohne Rückfrage. Außerhalb davon legt er Änderungen in der Regel als Karte vor.
- Aufgaben mit mehreren Schritten plant er sichtbar. Die Schritte gehören zum Gespräch und stehen mit Haken rechts unter Belege. Unter einer Antwort sind die benutzten Werkzeuge zu einer Zeile gefaltet, etwa „3 Schritte erledigt · Mail, Angebot, Anhang“, und lassen sich aufklappen.
- Skills sind Anleitungen in alfa_earth unter Assistent/Skills. Er kennt Name und Beschreibung jedes Skills und lädt den Text, wenn einer passt.
- Was über ein Gespräch hinaus gilt, merkt er sich im Gedächtnis unter Assistent/Gedächtnis, ein Fakt je Datei, mit einem Index. Überholtes vergisst er.
- Lange Gespräche werden zusammengefasst, nicht abgeschnitten. Kann das Modell das selbst, fasst es zusammen und sucht sich seine Werkzeuge bei Bedarf; ältere Modelle bekommen alle Werkzeuge und eine Zusammenfassung der App.
- Werkbank, Schritte, Skills und Gedächtnis hängen an der Freigabe „alfa_earth“ in den Einstellungen, ebenso jedes andere Werkzeug, das Dateien aus alfa_earth liest.
- Werkzeuge eines Dienstes, der nicht verbunden ist, kennt er trotzdem: Er sagt „nach Verbinden von X in Einstellungen › Verbindungen“ statt „kann ich nicht“.
- Eine großartige Hausordnung braucht es nicht. An Ansprechpartner und Firma gewöhnt er sich über sein Gedächtnis.

## Vorschläge

- Was der Assistent außerhalb von alfa_earth ändert, legt er als Karte vor: Projekt (Phase, Felder, Notiz), Warenkorb, Zeit in Clockodo, Angebotsentwurf in sevDesk aus einer Schätzung, Mail-Entwurf im Postfach, ausgefülltes PDF-Formular. Ausgeführt wird erst nach Ja.
- In den Projektordner legt er eine Datei oder einen Anhang direkt, ohne Karte.
- Ein ausgefülltes Formular sieht der Nutzer vor dem Ja an; gesichert wird es im Projektordner oder neben dem Formular in alfa_earth.
- Ein DHL-Etikett bereitet der Assistent als Karte vor; gekauft wird es erst auf den Klick des Nutzers über seine DHL-Integration, nie vom Assistenten allein.
- Ob eine Stromquelle zu einer Last passt, prüft er an Spannung, Strom und der Verknüpfung „braucht Strombegrenzung an“. Fehlt ein Wert, nennt er ihn als fehlend, statt zu raten.
- Dateien, Bilder, Links und HTML lassen sich ins Gespräch ziehen oder einfügen; ein Link geht als Link mit, den der Assistent selbst lesen kann.

## Schätzen

Der Assistent schätzt Kosten auf Zuruf und wird mit jedem Projekt genauer. Werkzeug `estimate_project`, Kern in `Sources/Estimate` ([alfa_can_estimate](../GLOSSARY.md#app-und-bereiche)). Draws benutzt ihn für den Schätzpreis.

- Das Lernbuch des Schätzers liegt im eigenen Speicher der App.
- Gelernt wird zuerst aus dem alten Schätzwissen der Vorgänger (Befund im Eingang von alfa_earth unter `ahnen/wissen_befund.md`), danach aus Kalibrier-Paaren: Anfrage mit Zeichnung und das fertige Angebot. Der Schätzer rechnet das eine aus dem anderen und gleicht sich ab.
- Positionen aus Angeboten kommen über das [Herauslösen](herausloesen.md) mit Seitenbeleg ins Lernbuch.
- Herstellerwissen kommt aus dem kitchenpack ([pack.md](pack.md#beispiele)).
- Ein geschätzter Wert trägt „≈“ und seinen Sicherheitspunkt ([Herkunft](herkunft.md)).

Fertig wenn ein Kalibrier-Paar sich hochladen lässt, die nächste Schätzung näher am Angebot liegt und das Lernbuch zeigt, woraus.

## Gespräche

- Gespräche stehen links bisher nach Zeit: Angeheftet, Heute, Gestern, Früher. Ein neues Gespräch beginnt mit „Neues Gespräch“ (⌘N).
- Worum es geht, zeigt der Nutzer im Eingabefeld: @ schlägt Projekte, Kunden, Kontakte, Artikel, Mails, Dateien und Notizen aus der Suche über alles vor; Projekte und Artikel lassen sich auch hineinziehen. Aus einem Bereich geöffnet liegt dessen Ding schon als erste Erwähnung im Feld und lässt sich entfernen.
- Erwähnungen bleiben am Gespräch. Die Zeile links zeigt sie klein, die Suche findet Gespräche darüber.
- Dateien, die er für eine Antwort liest, schreibt oder ausfüllt, liegen als Chips unter der Antwort. Angetippt zeigt sich die Datei rechts; „Groß ansehen“ stellt Chat und Datei nebeneinander und markiert die gelesenen Zeilen.
- Unter jeder Antwort: Hilfreich oder Nicht hilfreich mit Grund (Zu lang, Ungenau, Falsche Datei); die Rückmeldung geht ins Gedächtnis. Dazu Kopieren und, unter der letzten Antwort, Neu formulieren.

## Kontakt aus Mailsignatur

Wie der Assistent aus einer Mailsignatur einen Kontakt macht, steht in [alfa_mails.md](alfa_mails.md).

## Offen

- Wie macOS einer App Passwörter aus „Passwörter“ und Schlüsselbund herausgibt, muss der Bau in Apples aktueller Dokumentation nachlesen. Möglich ist, dass macOS ein Passwort nur für eine Domain herausgibt, die mit der App verknüpft ist.
