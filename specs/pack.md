# Pack

Wörter: [GLOSSARY.md](../GLOSSARY.md).

## Ziel

Bedeutung ist ein austauschbarer Baustein: Die Maschine bleibt für alle Firmen gleich, das Pack bringt Felder, Regeln und Wissen.

## Was gilt

- Ein Pack ist ein Ordner. Pflicht ist `pack.json`; was sie nennt, liegt daneben: `wissen.md`, die Anleitung für fremde KIs, die Vehikel.
- `pack.json` ist für die App: Name, Version, Anzeige, Felder, Rollen, Regeln für „Prüfen“, gebrauchte Fähigkeiten, für welche Bauart, Auftrag, Vehikel.
- `wissen.md` ist für den Assistenten: Ablauf, Ton, Beispiele, Grenzen, in Sätzen.
- `ebenen` in `pack.json` nennt eine Datei oder einen Ordner mit Werten in Ebenen (Default, Firma, Werkstatt, Nutzer, Projekt), jeder Wert mit Status und Quelle. Draws legt sie über den Küchen-Pack des Kundensetups ([alfa_draws.md](alfa_draws.md)).
- Installiert liegt ein Pack in Application Support unter `alfa_os/packs/<pack>/`. Die App liest diese Ordner nur, sie schreibt nie hinein. Es reist in Kassetten mit ([kassette.md](kassette.md)).
- Kennung eines Packs ist `name` aus `pack.json`, sonst der Ordnername; dieselbe Kennung trägt das Quellprofil des Packs. Angezeigt wird `anzeige`.
- Ein Pack wird je Datensatz eingeschaltet. Die Liste steht am Datensatz im Feld `packs` der Datei `datasets.json`; fehlt das Feld, ist kein Pack an. Der erste Datensatz behält seine Packs wie jedes andere Feld.
- Liest ein Import eine Quelle, deren Zuordnung ein installiertes Pack nennt (Groß- und Kleinschreibung egal), wird dieses Pack im neuen Datensatz eingeschaltet, und die Meldung sagt es. Ein Pack, das während des Laufs dazukam, zählt dabei schon. Ein Beipackzettel ohne installiertes Pack schaltet nichts ein.
- Wissen ist nur aktiv, wenn das Pack im Datensatz aktiv ist.
- Felder eines Packs erscheinen nur in Datensätzen mit diesem Pack.
- Drei Klassen werden nie vermischt. Daten: Aussagen über Teile, sie gehören in den Datensatz und die Kassette. Pack: Regeln, die für jedes Werkzeug gelten. Vehikel: wie sich ein bestimmtes Werkzeug verhalten hat (etwa dass eine Umgebung zwischen Antworten geleert wird); das steht im Pack als Datei, die `pack.json` unter `vehikel` je Werkzeug nennt (etwa `vehikel/<werkzeug>.md`), und ist austauschbar.
- Aus einem Vehikel gehen nur Anforderungen an die Umgebung ins Pack über (etwa: Ausschnitte nach jedem Durchgang dauerhaft speichern, mit Herkunfts-Foto und Schnittrahmen), nie die Eigenheiten des Werkzeugs.
- Ein Vehikel ist zugleich der Handschlag mit einem Werkzeug: was es kann, in welchen Schritten, mit welchen Grenzen. Die Anleitung an ein Werkzeug setzt sich aus dem Pack (was gilt) und dem Vehikel dieses Werkzeugs (wie es dort geht) zusammen. Für ein neues Werkzeug kommt ein neues Vehikel dazu, das Pack bleibt.
- Was ein Export verloren hat, ist ein Vehikel-Befund, kein Datenfehler; im Datensatz ist es eine offene Lücke.
- Wissen aus einem Pack ist Quelldatum, nicht Wahrheit. Sagen Herstellerdaten, eigene Liste und Web Verschiedenes, etwa zu Einbaumaßen, zeigt die App die Abweichung und sperrt nichts.

## Prüfen

- Regeln mit `"fuer": "Prüfen"` stehen in `pack.json` als Ausdruck unter `wenn` und als Satz unter `text`.
- Ein Ausdruck kennt `==`, `!=`, `<`, `<=`, `>`, `>=`, `and`, `or`, Klammern, `beginnt(x, s)`, `enthält(x, s)` und `x nicht_in [..]`, über Namen der Angaben in Kleinbuchstaben (etwa `menge_gesichert`, `konfidenz`, `bild`, `bild_vorhanden`, `spannung`, `elektrische`, `einheit`, `gruppe`, `ort`, `titel`). Ein anderer Name meint ein weiteres Feld gleichen Namens, sonst leer.
- Steht auf einer Seite eine Zahl, vergleichen `==`, `!=` und `nicht_in` als Zahl: „2,0“ und „5 V“ gleichen 2 und 5.
- Jede Regel hat eine eigene Kennung (`id`, sonst ihre Stelle). Kommt eine Kennung doppelt vor, bekommt die spätere ein „-2“ angehängt.
- `bild_vorhanden` heißt: Der Eintrag hat eine Bilddatei. Eine genannte, aber nicht gelieferte Datei bleibt als weiteres Feld stehen und zählt als `bild`; gelesen wird die Bildspalte aus der Zuordnung des Datensatzes, ohne Zuordnung die des Packs.
- Ausdrücke werden gelesen und ausgewertet, nie ausgeführt. Eine Regel, die die App nicht lesen kann, wird beim Pack als „nicht lesbar“ genannt und nie ausgewertet.
- In einem Datensatz mit eingeschaltetem Pack erscheint links die Gruppe „Prüfen“ mit jeder Regel, die mindestens einen Eintrag trifft; ein Klick filtert die Liste.
- Regeln urteilen nicht über die Herkunft einer Angabe ([herkunft.md](herkunft.md)).

## Werkzeuge

- Die App setzt voraus, was andere können: Sehen von Claude, Texterkennung von macOS, angeschlossene Modelle.
- Das Pack sagt, welche Werkzeuge in Frage kommen, und gibt den Ton vor.

## Beispiele

- Pack „Elektrik“: Felder Spannung, Strom, Rastermaß.
- Pack „kitchenpack“, kommt mit der App: Branchenwissen zu Küchen und Beschlägen (Blum, Häfele und andere) und wo man es findet (Herstellerseiten, Kataloge, Quellen für Datenblätter).
- Pack „Einlesen aus Fotos“: Fähigkeit `alfa_can_inventory`. Foto eines Containers, Teile erkennen, auf Millimeterpapier zuschneiden, Felder füllen (mit Menge gezählt oder geschätzt und Konfidenz), Einträge anlegen. Das Material dafür kommt aus einer Gemini-Sitzung.

## Fertig wenn

- Ein Pack im Ordner `alfa_os/packs/` wird erkannt und zeigt seine Felder nur in Datensätzen, in denen es aktiv ist.
- Der Assistent folgt `wissen.md` nur in solchen Datensätzen.
- Eine Kassette mit Pack legt das Pack bei Bedarf an.
- Die Regeln für „Prüfen“ werden aus `pack.json` gelesen, nicht aus Code.

## Nicht

- Kein Code in einem Pack.
- Vorerst kein eigener Bau von Sehen, Texterkennung oder Modellen; das leisten bis auf Weiteres die Werkzeuge dahinter.

## Anleitung für fremde KIs

- Die Anleitung liegt im Pack, als Datei unter `anleitung` in `pack.json`; fehlt sie, gilt `wissen.md`.
- Der Nutzer holt sie sich beim Assistenten in der App: Er fragt danach, der Assistent gibt ihm den Text als fertigen Prompt zum Kopieren. Damit gibt der Nutzer sie selbst frei, indem er sie weitergibt.
- Jede ausgegebene Anleitung bekommt eine Auftragskennung `A-JJJJMMTT-XXXX`. Die App setzt einen Block „Auftragskennung (von alfa_os)“ mit Auftrag, Pack, Version, Format des Beipackzettels, Ziel-Datensatz und Werkzeug hinter die erste Trennlinie `---` der Anleitung, sonst an den Anfang.
- Wird ein Werkzeug genannt, hängt die App dessen Vehikel unter „Werkzeug: <name>“ an. Ohne Nennung kommt kein Vehikel dazu. Ein Werkzeug, dessen Vehikel-Datei die App nicht lesen kann, gilt als nicht vorhanden und wird nicht angeboten.
- Der Auftrag wird im Ordner des Bereichs in Application Support unter `Auftraege/<A-…>.json` festgehalten, einmal je Ausgabe, nie überschrieben. Damit lässt sich eine gelieferte Kassette später mit ihrem Auftrag vergleichen. Lässt er sich nicht festhalten, gibt die App keine Anleitung aus und sagt es.
- Dateien eines Packs werden nur innerhalb seines Ordners gelesen; auch ein Verweis (Symlink) führt nicht hinaus.

## Kundensetup

Planvorlagen, CI, Briefpapier, Bilder und Moodboard-Vorlagen einer Firma sind Packs, die [alfa_draws](alfa_draws.md) benutzt. Aus dem Material einer Firma macht der Assistent diese Packs und gibt sie als [Kassette](kassette.md) weiter.

## Offen

- Wie werden Versionen eines Packs in einem Datensatz fortgeschrieben?
- Ein Pack aus einer Kassette anlegen braucht einen eigenen Bestätigungsschritt; bis dahin schaltet ein Import nur schon installierte Packs ein.
- Das installierte Pack „einlesen-aus-fotos“ schreibt in seiner Anleitung den Ziel-Datensatz als Platzhalter in spitzen Klammern; besser trüge es `{{ziel_datensatz}}`. Das ist Inhalt des Packs, nicht Code.
- Felder eines Packs erscheinen noch nicht in Datensätzen; nur die Regeln für „Prüfen“ wirken.
