# Bauweise

Wie hier gebaut wird. Wörter: [GLOSSAR.md](GLOSSAR.md). Prüfregeln für Code: `utils/check.py`.

## Grundsätze

- Eine App für viele Firmen. Das Studio ist der erste Anwender, nicht der einzige.
- Drei Schichten: Maschine (Code, für alle gleich) · Einstellungen (je Firma) · Pack (Branchenwissen, austauschbar).
- Stash (im Code: `Dataset`) = angeschlossene Tabelle. Tabellen rein, Tabellenarbeiten, Tabellen raus.
- Im Hub hat jeder Stecker einen Schaltkasten, in beide Richtungen: herein umformen, zuordnen, absichern, verteilen; hinaus in das Schema des Ziels übersetzen. Vorbelegungen machen den Anfang.
- Eine Bedeutung braucht nur der Bereich, der mit einer Spalte rechnet oder handelt.
- Gruppe = benannte Menge von Zeilen, von Hand oder nach Regel. Box, Kategorie, Korb, Projekt sind Gruppen.
- Vorlage = Struktur, die die App nach außen anlegt (Ordnerbaum, Aufgabenliste, Dokument). Sie ist Einstellung und lässt sich in der App bauen oder aus einem bestehenden Beispiel einlesen.
- Der Wert entsteht darüber: Assistent und Arbeitsbereiche verbinden mehrere Tabellen zu Angebot, Projekt, Auskunft.
- Probe: Ergäbe dieses Stück Code für eine Firma mit Teppichen und Seifen Sinn? Wenn nein: Pack oder Einstellungen.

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
- Ein Name gilt, wenn er im [Glossar](GLOSSAR.md) steht.
- Diese Namen sind Etiketten für Bereiche, Akteure, Issues und Labels. Im Code kommen sie nicht vor. Dort heißen Module und Typen englisch, ohne Vorsilbe, nach dem, was sie tun; die Zeile „Code“ je Bereich führt vom Etikett zum Ordner.

Wer an welcher Stelle baut und was er liest: [AGENTS.md](AGENTS.md).
