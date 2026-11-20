# Bauweise

Grundsätze und Namen. Wörter: [GLOSSARY.md](GLOSSARY.md). Prüfregeln für Code: `utils/check.py`.

## Grundsätze

- Eine App für viele Firmen. Das Studio ist der erste Anwender, nicht der einzige.
- Drei Schichten: Maschine (Code, für alle gleich) · Einstellungen (der Firma und des Nutzers) · Pack (Branchenwissen, austauschbar). Die Schalttafel zeigt sie als Ebenen Maschine, Firma, Pack, Nutzer ([specs/schalttafel.md](specs/schalttafel.md)); Werte können darin feiner geschichtet sein, etwa die Setup-Ebenen in Draws (Glossar).
- Der Code beschreibt Mechanik, nicht Haltung. Er lebt keine Nutzerwelt vor: Ton, Sprache, Vorlieben und Geschäftsregeln des Assistenten kommen aus den Einstellungen des Nutzers, der Firma, einem Pack, dem Gedächtnis oder vom Modell selbst. Im Code steht nur, was ein Werkzeug technisch tut und welche Bestätigung die App erzwingt.
- Tabellen rein, Tabellenarbeiten, Tabellen raus: Die App arbeitet an angeschlossenen Tabellen, den Datensätzen.
- Daten gehören ihren Quellen. Die App darf ihren kleinen eigenen Speicher haben, etwa Cache je Quelle (wegwerfbar, neu aufbaubar, Änderungen gehen an die Quelle zurück), Sachen des Assistenten wie Notizen und Tagebuch, Einstellungen, das Lernbuch des Schätzers und Ähnliches. Er liegt in Application Support. Was der Nutzer anfasst, liegt in seinem Ordner alfa_earth, auch Gespräche, Skills und Gedächtnis des Assistenten; Geheimnisse liegen im Schlüsselbund. Eigene Kennungen (Projekt, Warenkorb, Auftrag) verbinden Einträge und Dateien draußen. Vorerst keine Cloud von uns.
- Eine Bedeutung braucht nur der Bereich, der mit einer Spalte rechnet oder handelt.
- Bedeutung entsteht aus Verbindung: Ein Einzelteil (Stunde, Aufgabe, Artikel, Datei, Mail) ist für sich wenig. Erst verknüpft über Was, Wo, Wer, Wann und Wofür ergibt sich eine neue Ebene: Projekt, Angebot, Moodboard, Auskunft. Solche Ebenen sind Zustände eines Verbunds, keine Fächer mit eigenen Daten (Teil, Fact, Verbund im Glossar).
- Herkunft: Die App verfälscht nicht, was sie bekommt; kein Komma, keine Einheit geht verloren, nichts wird still gerundet oder überschrieben. Sie trägt mit, woher ein Wert kommt, wie sicher er ist und mit welchem Spielraum, und zeigt Unsicherheit (Sicherheitspunkt, ≈). Wer erfasst, lässt möglichst leer, was er nicht weiß. Was ein Nutzer mitbringt (Links, Werte, Altdaten), ist eine Angabe mit Herkunft, kein Verstoß; ob ein Link heute noch geht, ist eine Auskunft, kein Urteil. Prüfregeln eines Packs urteilen nicht über die Herkunft einer Angabe. Einlesen legt Neues an, ein Abgleich zeigt vorher, was er ändert, und lässt sich zurücknehmen. Gelöschtes kommt zur Seite. Die App verspricht keine Wahrheit; widerspricht die Welt, wird korrigiert und gelernt.
- Was andere viel besser können, etwa Aufgaben und Zahlen bis auf den Cent, macht alfa_os nicht selbst. Es verbindet, zeigt und liefert hinüber.
- Die Vorgänger (mykilOS Alpha und die älteren Repos) sind Funktionsvorlage, nicht Code-Quelle. Für die Funktion ist alfa_os ein Umbau: Was dort läuft und bleiben soll, wird schöner, nicht neu erfunden. Im Code wird es hier neu geschrieben: englischer Code, Chrome-Bauteile und Tokens, die Bedienlogik von Mail und Einstellungen. Was es hier schon gibt, wird angepasst.
- Was aus den Vorgängern mitkommt, bekommt seinen Bereich. Was dort an mehreren Stellen halb da ist, wird möglichst an einer Stelle zusammengeführt, mit weniger Schritten und weniger Ballast. Was nicht mitkommt, bleibt bis auf Weiteres in Alpha.
- Probe: Ergäbe dieses Stück Code für eine Firma mit Teppichen und Seifen Sinn? Wenn nein, gehört es eher in ein Pack oder in die Einstellungen.
- Maß sind Mail und Einstellungen, womit alfa_os angefangen hat: Prinzipiell sollte sich jeder Bereich auf ihre Bausteine zurückformen lassen und sie ergänzen. Erst der Kuchen, Krümel werden nachgeliefert.
- Mitten in einer Geste kommt möglichst keine Rückfrage; Rückgängig danach reicht meist.
- Gestaltet wird möglichst über gemeinsame Bauteile (`Sources/Chrome`) und Werte (`Resources/tokens.json`), damit es überall gleich aussieht und mitwächst. Braucht ein Bereich etwas Neues, kommt es am liebsten als einzelnes Bauteil mit seinen Zuständen dazu und wird von dort benutzt.
- Farbe bleibt erstmal neutral und bewusst zurückhaltend. Gefeilt wird an Layout, Mechanik und Effekten. Eine Farbwelt kommt später, damit sie nicht vor dem Fertigsein verblüht; Farben aus Entwürfen warten bis dahin, außer der Bauherr will eine.
- Bildschirme: Die App läuft im Fenster und im Vollbild, auf Displays mit und ohne Kerbe, in jeder Skalierung, auf einem oder mehreren Bildschirmen. Geprüft wird auf einem MacBook Pro 14 Zoll mit Kerbe unter macOS 27, bei 1512 × 982 und bei 1800 × 1169, und an zwei externen 27-Zoll-Displays.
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
- Diese Namen sind Etiketten für Bereiche, Akteure, Issues und Labels. Im Code heißen Module und Typen englisch, ohne Vorsilbe, nach Typ und Aufgabe; die Wörter des Bauherrn werden dort nicht übersetzt. Die Spalte „im Code“ im Glossar führt vom Wort zum Code.
- Gespeicherte Namen (Hausnummern, Liste im Glossar) bleiben, auch wenn sie von heutigen Namen abweichen; alte Namen werden beim Lesen übersetzt.
- Was die App nach außen gibt, ist englisch. Werkzeuge des Assistenten heißen Verb und Gegenstand (`list_events`, `read_drive_file`), Parameter und feste Werte ebenso, in snake_case. Ein Werkzeug, das nur eine Karte zum Bestätigen vorlegt, beginnt mit `propose_`. Was der Nutzer liest, bleibt deutsch.
