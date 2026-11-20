# alfa_stash

Stashes, ihre Packs und Kassetten: was noch kommt. Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut sind Packs mit `pack.json`, je Datensatz eingeschaltet, die Regeln für „Prüfen“, die Anleitung für fremde KIs mit Auftragskennung und das Einlesen von Kassetten mit und ohne Beipackzettel.

## Ansicht

- Fotos größer, im Detail ein großes Bild mit Quick Look. Die gewählte Zeile bleibt lesbar, leere Platzhalterstreifen fallen weg, leere oder packfremde Gruppen (etwa „Parameter N/A“) blendet die Ansicht aus.
- Farbcode-Suche im Farbfächer-Datensatz.

## Pack

Bedeutung ist ein austauschbarer Baustein: Die Maschine bleibt für alle Firmen gleich, das Pack bringt Felder, Regeln und Wissen.

- Drei Klassen bleiben getrennt. Daten: Aussagen über Teile, sie gehören in den Datensatz und die Kassette. Pack: Regeln, die für jedes Werkzeug gelten. Vehikel: wie sich ein bestimmtes Werkzeug verhält, als eigene Datei im Pack. Aus einem Vehikel gehen nur Anforderungen an die Umgebung ins Pack über, nicht die Eigenheiten des Werkzeugs. Für ein neues Werkzeug kommt ein neues Vehikel dazu, das Pack bleibt. Was ein Export verloren hat, ist ein Vehikel-Befund, kein Datenfehler.
- Wissen aus einem Pack ist Quelldatum, nicht Wahrheit. Sagen Herstellerdaten, eigene Liste und Web Verschiedenes, zeigt die App die Abweichung und sperrt nichts.
- Mitgelieferte Packs liegen in der App, eigenes Wissen des Nutzers unter alfa_earth › Wissen. Küchenwissen kommt in drei Schichten: Sortiment eines Herstellers (etwa IKEA), Machbarkeit, Studio.
- Kundensetup (Glossar): Aus dem Material einer Firma macht der Assistent die Packs, die [alfa_draws](alfa_draws.md) benutzt, und gibt sie als Kassette weiter.
- Beispiele: „Elektrik“ mit Spannung, Strom, Rastermaß; „kitchenpack“, mit der App geliefert, mit Wissen zu Küchen und Beschlägen (Blum, Häfele und andere) und wo man es findet; „Einlesen aus Fotos“ mit `alfa_can_inventory`: Foto eines Containers, Teile erkennen, auf Millimeterpapier zuschneiden, Felder füllen (Menge gezählt oder geschätzt, Konfidenz), Einträge anlegen.

Dazu kommt:

- Felder eines Packs erscheinen in Datensätzen mit diesem Pack; bisher wirken nur die Regeln für „Prüfen“. Der Assistent folgt `wissen.md` in solchen Datensätzen.
- Neue Versionen eines Packs werden in einem Datensatz fortgeschrieben.
- Ein Pack aus einer Kassette anlegen braucht einen eigenen Bestätigungsschritt; bis dahin schaltet ein Import nur schon installierte Packs ein.
- Das Pack „einlesen-aus-fotos“ schreibt den Ziel-Datensatz in seiner Anleitung besser als `{{ziel_datensatz}}`. Das ist Inhalt des Packs, nicht Code.

Nicht: Code in einem Pack; vorerst ein eigener Bau von Sehen, Texterkennung oder Modellen, das leisten die Werkzeuge dahinter.

## Dateiformat

Für alle, die ein Pack schreiben, auch fremde KIs.

- Ein Pack ist ein Ordner. Pflicht ist `pack.json`; was sie nennt, liegt daneben.
- `pack.json` ist für die App: `name` (sonst gilt der Ordnername), `anzeige`, `version`, `felder`, `regeln`, `quellprofil`, `auftrag`. Dazu nennt sie Dateien: `wissen` für den Assistenten (Ablauf, Ton, Beispiele, Grenzen, in Sätzen), `anleitung` für fremde KIs (fehlt sie, gilt `wissen`), `vehikel` je Werkzeug eine Datei, wie es sich verhält, und `ebenen` eine Datei oder einen Ordner mit Werten in Ebenen, jeder Wert mit Status und Quelle.
- Eine Regel für „Prüfen“ trägt `"fuer": "Prüfen"`, den Ausdruck unter `wenn`, einen Satz unter `text` und auf Wunsch eine Kennung `id`.
- Ein Ausdruck kennt `==`, `!=`, `<`, `<=`, `>`, `>=`, `and`, `or`, Klammern, `beginnt(x, s)`, `enthält(x, s)` und `x nicht_in [..]`, über Namen der Angaben in Kleinbuchstaben, etwa `titel`, `menge`, `menge_gesichert`, `konfidenz`, `einheit`, `gruppe`, `ort`, `spannung`, `elektrische`, `bild`, `bild_vorhanden`. Ein anderer Name meint ein weiteres Feld gleichen Namens. Steht auf einer Seite eine Zahl, vergleichen `==`, `!=` und `nicht_in` als Zahl.
- Ausdrücke werden gelesen und ausgewertet, nicht ausgeführt; eine unlesbare Regel wird beim Pack genannt.

## Kassette

Daten, Bilder und Dokumente wandern als ein Paket zwischen Menschen, KIs und alfa_os, ohne dass jemand Spalten neu zuordnen muss. Eine Kassette ist ein ZIP aus Daten (CSV oder JSON), Bildern, Dokumenten und dem Beipackzettel `kassette.json` mit Quellprofil, Packs und Version. Sie bringt Daten, keinen Code; Regeln stehen als kleine Ausdrücke, die die App auswertet. Die Schnittstelle ist das Dateiformat.

Dazu kommt:

- Der Zuordnungs-Assistent schreibt am Ende den Beipackzettel; dieselbe Kassette liest beim zweiten Mal ohne Fragen ein.
- Der Export packt Daten, Bilder und Beipackzettel wieder als Kassette; Export und erneutes Einlesen ergeben dieselben Zeilen.
- Auftrag und Lieferung: Die gelieferte Kassette nennt die Auftragskennung ihrer Anleitung. Beim Einlesen vergleicht die App Lieferung und Auftrag und zeigt „passt“ oder „passt nicht, weil …“ (fehlende Spalte, Regel nicht eingehalten, Bilder fehlen). Das ist eine Rückmeldung, kein Fehler. Wiederholt es sich, zeigt die App die Stelle, und wer das Pack pflegt, macht `wissen.md` deutlicher. Die Herkunft eines Werts nennt dann auch den Auftrag.

## Fragebogen für neue Quellen

Bei einem neuen Stecker oder Pack kann man zuerst den fragen, der das System am besten kennt: die Haus-KI des Anbieters (Airtable Omni, ClickUp Brain, Gemini in Workspace, Slack AI, Supabase AI und ähnliche), mit einer Vorlage, die für jeden Anbieter gleich ist und mit den Fällen wächst.

- Fragen: Datenbau (Tabellen, Felder, Typen, Verknüpfungen), Zugang (Anmeldung, Rechte, Schnittstelle, Export), Änderungen (Abgleich, Webhooks, Takt, Grenzen), Zuordnung ihrer Felder zu unseren Rollen, Stolpersteine, ob sie als Kassette ausgeben kann (das Format liegt bei). Keine Frage nach Zugangsdaten.
- Antworten sind Material, kein Beleg: gegen die Dokumentation des Anbieters gegengelesen und beim Bauen an der echten Verbindung ausprobiert. Aus ihnen entsteht ein Quellprofil oder ein Pack.
- Erster Fall könnte Airtable sein; wer die Fragen stellt und wo die Antworten liegen, legt dieser Fall fest.
