# Bauweise

Wie hier gebaut wird. Wörter: [GLOSSARY.md](GLOSSARY.md). Prüfregeln für Code: `utils/check.py`.

## Grundsätze

- Eine App für viele Firmen. Das Studio ist der erste Anwender, nicht der einzige.
- Drei Schichten: Maschine (Code, für alle gleich) · Einstellungen (je Firma) · Pack (Branchenwissen, austauschbar).
- Stash (im Code: `StashDataset`) = angeschlossene Tabelle. Tabellen rein, Tabellenarbeiten, Tabellen raus.
- Vorgesehen: Im Hub bekommt jeder Stecker einen Schaltkasten, in beide Richtungen: herein umformen, zuordnen, absichern, verteilen; hinaus in das Schema des Ziels übersetzen. Vorbelegungen machen den Anfang. Gebaut ist davon in Stash die Zuordnung der Spalten einer Quelle zu Rollen (`SourceMapping`).
- Eine Bedeutung braucht nur der Bereich, der mit einer Spalte rechnet oder handelt.
- Gruppe = benannte Menge von Zeilen, von Hand oder nach Regel. Box, Kategorie, Korb, Projekt sind Gruppen.
- Vorlage = Struktur, die die App nach außen anlegt (Ordnerbaum, Aufgabenliste, Dokument). Sie ist Einstellung und lässt sich in der App bauen oder aus einem bestehenden Beispiel einlesen.
- Der Wert entsteht darüber: Assistent und Bereiche verbinden mehrere Tabellen zu Angebot, Projekt, Auskunft.
- Probe: Ergäbe dieses Stück Code für eine Firma mit Teppichen und Seifen Sinn? Wenn nein: Pack oder Einstellungen.
- Bildschirme: Die App läuft im Fenster und im Vollbild, auf Displays mit und ohne Kerbe, in jeder Skalierung, auf einem oder mehreren Bildschirmen. Abgenommen wird auf einem MacBook Pro 14 Zoll mit Kerbe unter macOS 27, bei 1512 × 982 und bei 1800 × 1169, und an zwei externen 27-Zoll-Displays.
- Die Zügel der Gestaltung liegen in einer Hand: `Resources/tokens.json` und `Sources/Chrome`. Bereiche gestalten nicht selbst, sie setzen Bauteile zusammen; ein eigenes Farbsystem, eigene Bedienteile oder eigene Maße in einem Bereich gibt es nicht.
- Mail ist die Messlatte für jede Spalte. Bedienteile sitzen im Kopf der Spalte, nie darunter im Inhalt, und immer an derselben Stelle: links der Titel mit Zähler, rechts Suchen, Filter, Ansicht (Liste oder Karten), Ausklappen, Einklappen. Was ein Ding tut (Antworten, Archivieren, Löschen), sitzt links im Kopf der Spalte, die es zeigt. Titel, erste Zeilen und Zeilenabstand liegen in allen Spalten auf denselben Linien. Eine eingeklappte Spalte bleibt als Leiste mit ihren Symbolen stehen. Unten links sitzt der Kopf zum Ausklappen, mit dem man wechselt, was die linke Spalte zeigt (in Mail das Konto).
- Farbe bleibt vorerst neutral: Graustufen, ein Signal. Gefeilt wird an Layout, Mechanik und Effekten. Eine Farbwelt kommt erst zum Schluss, damit sie nicht vor dem Fertigsein verblüht. Farben aus Entwürfen werden bis dahin nicht übernommen.
- Maße des Systems (Menüleiste, Titelleiste, Kerbe, sichere Bereiche) liest die App zur Laufzeit vom System. Sie stehen nicht als feste Zahl in Tokens oder Code.
- Vor Arbeiten an Fenstern, Eingabefeldern und Funktionen des Systems wird Apples Dokumentation zur Zielversion gelesen.

## Namen

Die Vorsilbe sagt, wovon die Rede ist: `alfa_` ist die App, `awa_` sind die Akteure. Bei `alfa_` entscheidet das zweite Wort, was ein Name ist; nur `can` und `knows` sind dafür reserviert.

| Name | Was es ist | Beispiel |
|---|---|---|
| `alfa_can_…` | Fähigkeit, die mehr als ein Bereich braucht oder deren Wissen aus einem Pack kommt | `alfa_can_estimate` |
| `alfa_knows_…` | Wissen eines Packs. Vorgesehen, noch nicht vergeben. | |
| `alfa_…` mit jedem anderen zweiten Wort | Bereich der App | `alfa_mails`, `alfa_draws` |
| `awa_…` | Akteur: eine Claude-Sitzung mit fester Rolle | `awa_coder`, `awa_angel` |

- Ein drittes Wort engt ein und wechselt nie die Sorte: `alfa_draws_cad` ist der Teil CAD im Bereich `alfa_draws`.
- Höchstens drei Wörter.
- Eine Tätigkeit, die kein Bereich ist, ist immer ein `alfa_can_…`, auch Finden.
- Ein Name gilt, wenn er im [Glossar](GLOSSARY.md) steht.
- Diese Namen sind Etiketten für Bereiche, Akteure, Issues und Labels. Im Code kommen sie nicht vor. Dort heißen Module und Typen englisch, ohne Vorsilbe, nach dem, was sie tun; die Spalte „heißt im Code“ im Glossar unter „App und Bereiche“ führt vom Etikett zum Ordner.

Wer an welcher Stelle baut und was er liest: [AGENTS.md](AGENTS.md).
