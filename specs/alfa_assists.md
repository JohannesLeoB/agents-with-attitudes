# alfa_assists

Der Assistent in der App: was noch kommt. Wörter: [GLOSSARY.md](../GLOSSARY.md). Was er heute kann, zeigt der Code in `Sources/Assistant`.

## Formular ausfüllen

Der Assistent nimmt dem Nutzer ab, was er sonst im Browser nachschlagen und herüberkopieren würde, und trägt es in der App ein. PDF-Formulare füllt er schon, ein Mail-Konto noch nicht.

### Beispiel

Ein Mail-Konto soll in die App. Das Formular ist offen, die Adresse steht drin, die Serversuche der App meldet „Keine Server gefunden“. Alles andere ist leer. Der Nutzer bittet den Assistenten, es auszufüllen. Der Assistent:

1. nimmt aus der Adresse die Domain und fragt deren MX-Einträge ab. Sie zeigen auf IONOS. Dass die Webseite der Domain woanders liegt, spielt für die Mail keine Rolle.
2. trägt die Werte des Anbieters ein: IMAP-Server `imap.ionos.de`, Port 993, SSL/TLS; SMTP-Server `smtp.ionos.de`, Port 465, SSL/TLS; Benutzername die ganze Adresse.
3. nennt den zweiten gängigen Weg für den Ausgang: Port 587 mit STARTTLS.
4. sagt zum Passwort, dass IONOS keine App-Passwörter kennt und das Passwort des Postfachs gemeint ist. Kennt der Mac es, kommt es über das automatische Ausfüllen ins Feld.
5. lässt den Nutzer auf „Anmelden“ drücken.

### Was gilt

- Der Assistent ist für solche Besorgungen grundsätzlich offen, nicht nur für Mail-Konten.
- Er schaut zuerst, was das Formular schon hat und was die App schon versucht hat, dann sucht er in der App, auf dem Mac und im Netz.
- Was der Mac dem Nutzer per automatischem Ausfüllen anbietet, darf die App auch nutzen: die eigene Karte in Kontakte, Passwörter aus „Passwörter“ und Schlüsselbund, Einträge in [alfa_alcatraz](alfa_alcatraz.md). Wie macOS einer App Passwörter herausgibt, steht in Apples aktueller Dokumentation; möglich ist, dass es das nur für eine Domain tut, die mit der App verknüpft ist.
- Was er findet, zeigt er mit Herkunft. Was er nicht findet, lässt er leer.
- Ein Passwort kommt über das automatische Ausfüllen von macOS ins Feld. Abschicken drückt der Nutzer selbst.

Fertig wenn das Beispiel in der App läuft, der Nutzer nur noch das Passwort bestätigt und „Anmelden“ drückt und jedes so gefüllte Feld auf Wunsch zeigt, woher der Wert kommt.

## Modell-Texte

Systemtext und Werkzeugbeschreibungen liegen getrennt von den Texten der Oberfläche, je Bereich eine Datei. Darin bleibt Mechanik: Werkzeugvertrag, Parameter, erzwungene Bestätigung. Haltung (Ton, Persona, Geschäftsregeln, Vorlieben) kommt aus Einstellungen, Pack oder Gedächtnis ([BAUWEISE.md](../BAUWEISE.md)). Jede Regel darin wird gegen die Entscheidungen des Bauherrn geprüft; erfundene Regeln fallen weg.

## Versandetikett

Ein DHL-Etikett bereitet der Assistent als Karte vor; gekauft wird es auf den Klick des Nutzers über seine DHL-Integration. Die Etiketten-Kette kommt dafür zurück und wird angeschlossen, dazu ein Sendungen-Widget. Plan und Entwürfe: `~/alfa_earth/Eingang/widgets/`.

## Schätzen

Der Assistent schätzt Kosten auf Zuruf und wird mit jedem Projekt genauer ([alfa_can_estimate](../GLOSSARY.md#app-und-bereiche)). Draws benutzt ihn für den Schätzpreis.

- Gelernt wird zuerst aus dem alten Schätzwissen der Vorgänger (`~/alfa_earth/Eingang/ahnen/wissen_befund.md`), danach aus Kalibrier-Paaren: Anfrage mit Zeichnung und das fertige Angebot. Der Schätzer rechnet das eine aus dem anderen und gleicht sich ab.
- Positionen aus Angeboten kommen über das Herauslösen mit Seitenbeleg ins Lernbuch.
- Herstellerwissen kommt aus dem kitchenpack ([pack.md](pack.md)).
- Ein geschätzter Wert trägt „≈“ und seinen Sicherheitspunkt.

Fertig wenn ein Kalibrier-Paar sich hochladen lässt, die nächste Schätzung näher am Angebot liegt und das Lernbuch zeigt, woraus.

## Herauslösen

Etwas aus einem Dokument herausnehmen und anderswo weiterverwenden, ohne dass jemand abtippt: ausschneiden, auslesen, zusammenfassen, kopieren und einsetzen. Es wirkt überall, wo Dokumente liegen.

- **Positionen aus eingehenden Angeboten:** Liegt ein Angebot als PDF im Projektordner, lassen sich ganze Positionen herauslösen: Bezeichnung, Text, Menge, Einheit, Preis, Seite. Sie gehen als Artikel in die eigenen Angebote, wo die Firma als Weiterverkäufer auftritt, in den Warenkorb oder mit Seitenbeleg ins Lernbuch des Schätzers.
- **Textbausteine in beide Richtungen:** Standardbriefe, Phrasen und Blöcke lassen sich aus Dokumenten herauslösen und in Dokumente einsetzen. Textbausteine sind ein eigener Datensatz; neue legt man mit Hilfe des Assistenten an.
- Jedes Herausgelöste trägt seine Herkunft: Dokument, Seite, Stelle, Originaltext. Menge und Einheit bleiben getrennte Angaben; ein Wert wird nicht zum Preis, weil er neben einer Zahl steht.
- Wohin etwas geht, ist ein Fluss zwischen Teilen: vom Dokument zum Artikel, zum Warenkorb, zum Angebot, zum Brief.

Bild, kein Vorbild: „Positionen aus PDF herauslösen“ in mykilOS Alpha (`~/alfa_earth/Eingang/mykilos/PDF-POSITIONEN.md`) und die Airtable-Basis „Zuliefererpreise Schätzung“ mit Belegen je Seite, Positions-Kandidaten, Preisankern und Kalibrierfaktoren.

## Kontakt aus Mailsignatur

Steht in [alfa_mails.md](alfa_mails.md).
