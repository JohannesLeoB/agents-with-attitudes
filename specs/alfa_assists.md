# alfa_assists

Der Assistent in der App. Wörter: [GLOSSARY.md](../GLOSSARY.md). Stand im Glossar: Assistent läuft, Formular ausfüllen fehlt noch, siehe Offen.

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

## Fertig wenn

- Das Beispiel oben läuft in der App: Der Assistent füllt das Mail-Konto aus, und der Nutzer muss nur noch das Passwort bestätigen und „Anmelden“ drücken.
- Jedes so gefüllte Feld zeigt auf Wunsch, woher der Wert kommt.

## Kontakt aus Mailsignatur

Steht in einer Mail eine Signatur mit Name, Firma, Adresse, Telefon oder Webseite und gibt es den Absender in keiner Kontaktquelle, legt der Assistent ihn als Kontakt an: aus den Angaben der Signatur, in der Kontaktquelle über ihren Stecker (etwa Google Kontakte). Gibt es ihn schon, ergänzt er nur, was fehlt. Jede Angabe trägt ihre [Herkunft](herkunft.md): aus der Signatur der Mail vom Datum.

Auslösen auf drei Wegen:
- Rechtsklick auf eine Mail: „Kontakt aus Signatur“.
- Im Chat: „Such mir aus dieser Mail oder den letzten fünf Mails die Kontakte raus.“
- Der Assistent gleicht dabei mit den Kontaktquellen ab und zeigt, was neu ist und was er ergänzen würde, bevor er schreibt.

## Offen

- Wort und Code-Name: Zeile im Glossar und Name des Werkzeugs im Assistenten.
- Wie macOS einer App Passwörter aus „Passwörter“ und Schlüsselbund herausgibt, muss der Bau in Apples aktueller Dokumentation nachlesen. Möglich ist, dass macOS ein Passwort nur für eine Domain herausgibt, die mit der App verknüpft ist.
- Vorschläge, noch nicht entschieden:
  - Ein Passwort kommt über macOS ins Feld, ohne dass das Sprachmodell den Wert sieht.
  - Ins Netz geht nur, was die Suche braucht, bei Mail etwa die Domain statt der ganzen Adresse.
  - Abschicken drückt der Nutzer selbst; ein Rückgängig stellt das Formular wieder her.
  - Schon gefüllte Felder überschreibt der Assistent nicht ungefragt.
  - Bleibt ein Formular hängen und sind „Vorschläge des Assistenten“ in der [Gangart](gangart.md) an, bietet er das Ausfüllen von sich aus an.
