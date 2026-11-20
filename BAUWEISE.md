# Bauweise

Wie hier gebaut wird. Wörter: [GLOSSARY.md](GLOSSARY.md). Prüfregeln für Code: `utils/check.py`.

## Grundsätze

- Eine App für viele Firmen. Das Studio ist der erste Anwender, nicht der einzige.
- Drei Schichten: Maschine (Code, für alle gleich) · Einstellungen (je Firma) · Pack (Branchenwissen, austauschbar).
- Der Code beschreibt Mechanik, nicht Haltung. Er lebt keine Nutzerwelt vor: Ton, Sprache, Vorlieben und Geschäftsregeln des Assistenten kommen aus den Einstellungen des Nutzers, der Firma, einem Pack, dem Gedächtnis oder vom Modell selbst. Im Code steht nur, was ein Werkzeug technisch tut und welche Bestätigung die App erzwingt.
- Tabellen rein, Tabellenarbeiten, Tabellen raus: Die App arbeitet an angeschlossenen Tabellen, den Datensätzen.
- Daten gehören ihren Quellen. Die App darf ihren kleinen eigenen Speicher haben, etwa Cache je Quelle (wegwerfbar, neu aufbaubar, Änderungen gehen an die Quelle zurück), Sachen des Assistenten, Einstellungen, das Lernbuch des Schätzers und Ähnliches.
- Eine Bedeutung braucht nur der Bereich, der mit einer Spalte rechnet oder handelt.
- Bedeutung entsteht aus Verbindung: Ein Einzelteil (Stunde, Aufgabe, Artikel, Datei, Mail) ist für sich wenig. Erst verknüpft über Was, Wo, Wer, Wann und Wofür ergibt sich eine neue Ebene: Projekt, Angebot, Moodboard, Auskunft. Solche Ebenen sind Zustände eines Verbunds, keine Fächer mit eigenen Daten. Im Code: Teil (`Part`), Fact (`Fact`, Zusammentreffen von mindestens zwei Teilen mit Rollen), Verbund (`Compound`, Sammlung von Facts um einen Anker mit einer Sorte).
- Probe: Ergäbe dieses Stück Code für eine Firma mit Teppichen und Seifen Sinn? Wenn nein, gehört es eher in ein Pack oder in die Einstellungen.
- Bildschirme: Die App läuft im Fenster und im Vollbild, auf Displays mit und ohne Kerbe, in jeder Skalierung, auf einem oder mehreren Bildschirmen. Geprüft wird auf einem MacBook Pro 14 Zoll mit Kerbe unter macOS 27, bei 1512 × 982 und bei 1800 × 1169, und an zwei externen 27-Zoll-Displays.
- Gestaltet wird möglichst über gemeinsame Bauteile (`Sources/Chrome`) und Werte (`Resources/tokens.json`), damit es überall gleich aussieht und mitwächst. Braucht ein Bereich etwas Neues, kommt es am liebsten als Bauteil dazu.
- Farbe bleibt erstmal neutral und bewusst zurückhaltend. Gefeilt wird an Layout, Mechanik und Effekten. Eine Farbwelt kommt später, damit sie nicht vor dem Fertigsein verblüht; Farben aus Entwürfen warten bis dahin.
- Maße des Systems (Menüleiste, Titelleiste, Kerbe, sichere Bereiche) liest die App zur Laufzeit vom System. Sie stehen nicht als feste Zahl in Tokens oder Code.
- Vor Arbeiten an Fenstern, Eingabefeldern und Funktionen des Systems wird Apples Dokumentation zur Zielversion gelesen.

## Namen

Die Vorsilbe sagt, wovon die Rede ist: `alfa_` ist die App, `awa_` sind die Akteure. Bei `alfa_` entscheidet das zweite Wort, was ein Name ist; bisher sind `can` und `knows` dafür vergeben, weitere können bei Bedarf dazukommen.

| Name | Was es ist | Beispiel |
|---|---|---|
| `alfa_can_…` | Fähigkeit, die mehr als ein Bereich braucht oder deren Wissen aus einem Pack kommt | `alfa_can_estimate` |
| `alfa_knows_…` | Wissen eines Packs. Vorgesehen, noch nicht vergeben. | |
| `alfa_…` mit jedem anderen zweiten Wort | Bereich der App | `alfa_mails`, `alfa_draws` |
| `awa_…` | Akteur: eine Claude-Sitzung mit fester Rolle | `awa_coder`, `awa_angel` |

- Ein drittes Wort engt ein und bleibt in der Sorte: `alfa_draws_cad` ist der Teil CAD im Bereich `alfa_draws`.
- Möglichst nicht mehr als drei Wörter.
- Eine Tätigkeit, die kein Bereich ist, heißt bis auf Weiteres `alfa_can_…`, bisher auch Finden.
- Ein Name gilt, wenn er im [Glossar](GLOSSARY.md) steht.
- Diese Namen sind Etiketten für Bereiche, Akteure, Issues und Labels. Im Code heißen Module und Typen englisch, ohne Vorsilbe, nach dem, was sie tun; die Etiketten haben dort eigentlich wenig verloren. Die Spalte „im Code“ im Glossar führt vom Etikett zum Ordner.
- Was die App nach außen gibt, ist englisch. Werkzeuge des Assistenten heißen Verb und Gegenstand (`list_events`, `read_drive_file`), Parameter und feste Werte ebenso, in snake_case. Ein Werkzeug, das nur eine Karte zum Bestätigen vorlegt, beginnt mit `propose_`. Was der Nutzer liest, bleibt deutsch.

Wer an welcher Stelle baut und was er liest: [AGENTS.md](AGENTS.md).
