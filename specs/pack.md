# Pack und Kassette

Bedeutung und Daten für die Stashes: was noch kommt. Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut sind Packs mit `pack.json`, je Datensatz eingeschaltet, die Regeln für „Prüfen“, die Anleitung für fremde KIs mit Auftragskennung und das Einlesen von Kassetten mit und ohne Beipackzettel.

## Pack

Bedeutung ist ein austauschbarer Baustein: Die Maschine bleibt für alle Firmen gleich, das Pack bringt Felder, Regeln und Wissen.

- Drei Klassen bleiben getrennt. Daten: Aussagen über Teile, sie gehören in den Datensatz und die Kassette. Pack: Regeln, die für jedes Werkzeug gelten. Vehikel: wie sich ein bestimmtes Werkzeug verhält, als eigene Datei im Pack. Aus einem Vehikel gehen nur Anforderungen an die Umgebung ins Pack über, nicht die Eigenheiten des Werkzeugs. Für ein neues Werkzeug kommt ein neues Vehikel dazu, das Pack bleibt. Was ein Export verloren hat, ist ein Vehikel-Befund, kein Datenfehler.
- Wissen aus einem Pack ist Quelldatum, nicht Wahrheit. Sagen Herstellerdaten, eigene Liste und Web Verschiedenes, zeigt die App die Abweichung und sperrt nichts.
- Mitgelieferte Packs liegen in der App, eigenes Wissen des Nutzers unter alfa_earth › Wissen. Küchenwissen kommt in drei Schichten: Sortiment eines Herstellers (etwa IKEA), Machbarkeit, Studio.
- Kundensetup: Planvorlagen, CI, Briefpapier, Bilder und Moodboard-Vorlagen einer Firma sind Packs, die [alfa_draws](alfa_draws.md) benutzt. Aus dem Material einer Firma macht der Assistent diese Packs und gibt sie als Kassette weiter.
- Beispiele: „Elektrik“ mit Spannung, Strom, Rastermaß; „kitchenpack“, mit der App geliefert, mit Wissen zu Küchen und Beschlägen (Blum, Häfele und andere) und wo man es findet; „Einlesen aus Fotos“ mit `alfa_can_inventory`: Foto eines Containers, Teile erkennen, auf Millimeterpapier zuschneiden, Felder füllen (Menge gezählt oder geschätzt, Konfidenz), Einträge anlegen. Das Material dafür kommt aus einer Gemini-Sitzung.

Noch offen:

- Felder eines Packs erscheinen in Datensätzen mit diesem Pack; bisher wirken nur die Regeln für „Prüfen“. Der Assistent folgt `wissen.md` in solchen Datensätzen.
- Wie Versionen eines Packs in einem Datensatz fortgeschrieben werden.
- Ein Pack aus einer Kassette anlegen braucht einen eigenen Bestätigungsschritt; bis dahin schaltet ein Import nur schon installierte Packs ein.
- Das Pack „einlesen-aus-fotos“ schreibt den Ziel-Datensatz in seiner Anleitung besser als `{{ziel_datensatz}}`. Das ist Inhalt des Packs, nicht Code.

Nicht: Code in einem Pack; vorerst ein eigener Bau von Sehen, Texterkennung oder Modellen, das leisten die Werkzeuge dahinter.

## Kassette

Daten, Bilder und Dokumente wandern als ein Paket zwischen Menschen, KIs und alfa_os, ohne dass jemand Spalten neu zuordnen muss. Eine Kassette ist ein ZIP aus Daten (CSV oder JSON), Bildern, Dokumenten und dem Beipackzettel `kassette.json` mit Quellprofil, Packs und Version. Sie bringt Daten, keinen Code; Regeln stehen als kleine Ausdrücke, die die App auswertet. Die Schnittstelle ist das Dateiformat.

Noch offen:

- Der Zuordnungs-Assistent schreibt am Ende den Beipackzettel; dieselbe Kassette liest beim zweiten Mal ohne Fragen ein.
- Der Export packt Daten, Bilder und Beipackzettel wieder als Kassette; Export und erneutes Einlesen ergeben dieselben Zeilen.
- Auftrag und Lieferung: Die gelieferte Kassette nennt die Auftragskennung ihrer Anleitung. Beim Einlesen vergleicht die App Lieferung und Auftrag und zeigt „passt“ oder „passt nicht, weil …“ (fehlende Spalte, Regel nicht eingehalten, Bilder fehlen). Das ist eine Rückmeldung, kein Fehler. Wiederholt es sich, zeigt die App die Stelle, und wer das Pack pflegt, macht `wissen.md` deutlicher. Die Herkunft eines Werts nennt dann auch den Auftrag.

## Fragebogen für neue Quellen

Bei einem neuen Stecker oder Pack kann man zuerst den fragen, der das System am besten kennt: die Haus-KI des Anbieters (Airtable Omni, ClickUp Brain, Gemini in Workspace, Slack AI, Supabase AI und ähnliche), mit einer Vorlage, die für jeden Anbieter gleich ist und mit den Fällen wächst.

- Fragen: Datenbau (Tabellen, Felder, Typen, Verknüpfungen), Zugang (Anmeldung, Rechte, Schnittstelle, Export), Änderungen (Abgleich, Webhooks, Takt, Grenzen), Zuordnung ihrer Felder zu unseren Rollen, Stolpersteine, ob sie als Kassette ausgeben kann (das Format liegt bei). Keine Frage nach Zugangsdaten.
- Antworten sind Material, kein Beleg: gegen die Dokumentation des Anbieters gegengelesen und beim Bauen an der echten Verbindung ausprobiert. Aus ihnen entsteht ein Quellprofil oder ein Pack.
- Offen: wer die Fragen stellt, wo die Antworten liegen, ob Airtable der erste Fall ist.
