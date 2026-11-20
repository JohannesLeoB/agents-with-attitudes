# alfa_alcatraz

Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut ist der Bereich der App im Schlüsselbund. Es fehlen die Karte „alfa_alcatraz“ und die Lizenz.

## Ziel

Alle Geheimnisse der App liegen an einem Ort, den macOS schützt, und der Nutzer sieht an einer Stelle, was dort liegt.

## Was gilt

- Geheimnisse sind API-Schlüssel, Zugänge zu Konten (Tokens) und Firmenschlüssel. Sie liegen im Schlüsselbund von macOS, nicht in Dateien, nicht in alfa_earth und nicht in Application Support.
- alfa_alcatraz ist kein eigener Tresor, sondern der Bereich der App im Schlüsselbund und die Karte, die ihn zeigt.
- Die Karte steht in den Einstellungen unter „Verbindungen“ und heißt „alfa_alcatraz“. Sie zeigt je Eintrag: wofür (Verbindung, Firma, Lizenz), seit wann, zuletzt geprüft. Aktionen: prüfen, erneuern, entfernen. Werte zeigt sie nicht.
- Auf Wunsch fragt die App vor dem Lesen eines Eintrags nach Touch ID.

## Lizenz

- Eine Lizenz ist kein Geheimnis, sondern ein signierter Ausweis: wer, welche Firma, welche Bereiche, wie lange. Sie ist eine .lic-Datei und darf offen in alfa_earth liegen; ohne gültige Unterschrift gilt sie nicht.
- Signiert wird beim Verkauf mit einem privaten Schlüssel, der nicht in der App liegt. Die App trägt den öffentlichen Schlüssel und prüft die Unterschrift (CryptoKit).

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
