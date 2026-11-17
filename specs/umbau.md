# Umbau

alfa_os ist der Umbau von mykilOS Alpha, nicht ein Neubau. Alpha und alles Material daraus sind Anschauungsmaterial, keine Vorlage und kein Zwang; was gilt, entscheidet sich hier und heute. Wörter: [GLOSSARY.md](../GLOSSARY.md).

## Ziel

Was Alpha kann und der Bauherr behalten will, läuft in alfa_os: erwachsen, im neuen Design, in erweiterter Form. Die Ansichtsbereiche werden sauberer, die Wege ordentlicher, Überflüssiges fällt weg. Der [Assistent](alfa_assists.md) ist viel mehr eingebunden als in Alpha.

Die App hält die Daten nicht, sie gehören ihr nicht; sie macht sehr viel mit ihnen. Das gilt überall: Daten liegen in den Quellen, alfa_os liest, verbindet, verarbeitet und liefert hinüber. Selbst hält alfa_os nur eine Datenbank der Flüsse und Knoten: eigene Nummern und Kennungen (Projekt, Warenkorb, Auftrag …), die außen liegende Einträge und Dateien verbinden. Ein Kontakt, ein Artikel, eine Arbeitsstunde, eine Rechnung, ein Moodboard, ein Mensch, ein Team, ein Geschirrspüler, ein Ablauf ist für sich allein gar nichts; Bedeutung bekommt er erst durch seine Verbindungen.

## Vorgehen

- **Triage:** Jede Funktion aus Alpha kommt auf die Auswahlliste; der Bauherr entscheidet, was mitkommt.
- **Zuordnung:** Was mitkommt, bekommt seinen Bereich, etwa [alfa_draws](alfa_draws.md), alfa_stash, alfa_mails.
- **Konzentration:** Was in Alpha an mehreren Stellen halb da ist, wird an einer Stelle ganz gebaut.
- **Über Bord:** Was nicht mitkommt, bleibt in Alpha.
- **Andere machen lassen:** Was andere viel besser können, etwa Aufgaben und Geschäftszahlen bis auf den Cent, definiert alfa_os nicht selbst. alfa_os liefert hinüber, etwa Angebotsentwürfe an sevDesk, aber was dort daraus wird, ist nicht seine Sache: Dort sitzt jemand, der damit umgeht.
- **Straffen und optimieren:** weniger Schritte, weniger Ballast.
- **Gliedern:** Module, Fachbereiche und Powercores.

## Material

Die Funktionsliste der laufenden App und ihr Quellcode liegen im Eingang von [alfa_earth](alfa_earth.md) unter `mykilos/`.

## Offen

- Powercore: was es im Code ist; dann eine Zeile im Glossar.
- Auswahl des Bauherrn aus der Funktionsliste.
- Was das für Datensätze heißt, die heute einen eigenen Stand im Stash haben (Abgleich mit Airtable).
