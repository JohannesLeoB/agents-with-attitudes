# alfa_alcatraz

Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut ist der Bereich der App im Schlüsselbund. Die Karte „alfa_alcatraz“ und die Lizenz fehlen noch.

## Ziel

Alle Geheimnisse der App liegen an einem Ort, den macOS schützt, und der Nutzer sieht an einer Stelle, was dort liegt.

## Was gilt

- Geheimnisse sind API-Schlüssel, Zugänge zu Konten (Tokens), Firmenschlüssel. Sie liegen nur im Schlüsselbund von macOS, nie in einer Datei, nie in alfa_earth, nie in Application Support.
- alfa_alcatraz ist kein eigener Tresor. Es ist der Bereich der App im Schlüsselbund (`KeychainStore`, Präfix aus `AppIdentity.keychainPrefix`) und die Karte, die ihn zeigt.
- Die Karte steht in den Einstellungen unter „Verbindungen“ und heißt „alfa_alcatraz“, als eigene Karte oder als Block je Dienstkarte (siehe Offen). Sie zeigt je Eintrag: wofür (Verbindung, Firma, Lizenz), seit wann, zuletzt geprüft. Aktionen: prüfen, erneuern, entfernen. Werte zeigt sie nie.
- Auf Wunsch fragt die App vor dem Lesen eines Eintrags nach Touch ID.

## Lizenz

- Eine Lizenz ist kein Geheimnis, sondern ein signierter Ausweis: wer, welche Firma, welche Bereiche, wie lange.
- Signiert wird beim Verkauf mit einem privaten Schlüssel, der nie in der App liegt. Die App trägt nur den öffentlichen Schlüssel und prüft die Unterschrift (CryptoKit).
- Die Lizenzdatei darf offen in alfa_earth liegen. Ohne gültige Unterschrift gilt sie nicht.

## Firmenschlüssel

- Arbeitet eine Firma auf einem Mac: Schlüsselbund.
- Teilen sich mehrere Menschen Zugänge: ein Team-Tresor (etwa 1Password für Firmen oder ein eigener Server). Die App liest dort per Verweis (`op://…`) und kopiert nicht.

## Fertig wenn

- Die Karte „alfa_alcatraz“ listet jeden Eintrag der App im Schlüsselbund mit Zweck und Zustand, ohne Werte.
- Prüfen, Erneuern und Entfernen wirken auf genau einen Eintrag.
- Eine Lizenz mit gültiger Unterschrift wird erkannt, eine veränderte abgelehnt.

## Nicht

- Kein eigener verschlüsselter Speicher neben dem Schlüsselbund.
- Kein privater Signierschlüssel im Repo oder in der App.
- Keine Anzeige von Geheimnissen im Klartext.

## Offen

- Das Schlüssel-Inventar ist entfallen; Zustand und letzter Fehler stehen heute an jeder Zeile unter Verbindungen. Ob alfa_alcatraz eine eigene Karte wird oder ein Block „Schlüssel“ in jeder Dienstkarte (wofür, seit wann, zuletzt geprüft).
