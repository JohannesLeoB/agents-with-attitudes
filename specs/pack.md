# Pack

Wörter: [GLOSSARY.md](../GLOSSARY.md). Stand im Glossar: Idee.

## Ziel

Bedeutung ist ein austauschbarer Baustein: Die Maschine bleibt für alle Firmen gleich, das Pack bringt Felder, Regeln und Wissen.

## Was gilt

- Ein Pack ist ein Ordner mit zwei Dateien.
- `pack.json` ist für die App: Name, Version, Felder, Rollen, Regeln für „Prüfen“, gebrauchte Fähigkeiten, für welche Bauart.
- `wissen.md` ist für den Assistenten: Ablauf, Ton, Beispiele, Grenzen, in Sätzen.
- Installiert liegt ein Pack in Application Support (`alfa/packs/`). Es reist in Kassetten mit ([kassette.md](kassette.md)).
- Wissen ist nur aktiv, wenn das Pack im Datensatz aktiv ist.
- Felder eines Packs erscheinen nur in Datensätzen mit diesem Pack.
- Drei Klassen werden nie vermischt. Daten: Aussagen über Teile, sie gehören in den Datensatz und die Kassette. Pack: Regeln, die für jedes Werkzeug gelten. Vehikel: wie sich ein bestimmtes Werkzeug verhalten hat (etwa dass eine Umgebung zwischen Antworten geleert wird); das steht im Pack unter `vehikel/<werkzeug>/` und ist austauschbar.
- Aus einem Vehikel gehen nur Anforderungen an die Umgebung ins Pack über (etwa: Ausschnitte nach jedem Durchgang dauerhaft speichern, mit Herkunfts-Foto und Schnittrahmen), nie die Eigenheiten des Werkzeugs.
- Ein Vehikel ist zugleich der Handschlag mit einem Werkzeug: was es kann, in welchen Schritten, mit welchen Grenzen. Die Anleitung an ein Werkzeug setzt sich aus dem Pack (was gilt) und dem Vehikel dieses Werkzeugs (wie es dort geht) zusammen. Für ein neues Werkzeug kommt ein neues Vehikel dazu, das Pack bleibt.
- Was ein Export verloren hat, ist ein Vehikel-Befund, kein Datenfehler; im Datensatz ist es eine offene Lücke.

## Werkzeuge

- Die App setzt voraus, was andere können: Sehen von Claude, Texterkennung von macOS, angeschlossene Modelle.
- Das Pack sagt, welche Werkzeuge in Frage kommen, und gibt den Ton vor.

## Beide Richtungen

- Dieselbe `wissen.md` ist eine Anleitung, die alfa_os an fremde KIs ausgeben kann.

## Beispiele

- Pack „Elektrik“: Felder Spannung, Strom, Rastermaß.
- Pack „Einlesen aus Fotos“: Fähigkeit `alfa_can_inventory`. Foto eines Containers, Teile erkennen, auf Millimeterpapier zuschneiden, Felder füllen (mit Menge gezählt oder geschätzt und Konfidenz), Einträge anlegen. Das Material dafür kommt aus einer Gemini-Sitzung.

## Fertig wenn

- Ein Pack im Ordner `alfa/packs/` wird erkannt und zeigt seine Felder nur in Datensätzen, in denen es aktiv ist.
- Der Assistent folgt `wissen.md` nur in solchen Datensätzen.
- Eine Kassette mit Pack legt das Pack bei Bedarf an.
- Die Regeln für „Prüfen“ werden aus `pack.json` gelesen, nicht aus Code.

## Nicht

- Kein Code in einem Pack.
- Kein eigener Bau von Sehen, Texterkennung oder Modellen.

## Anleitung für fremde KIs

- Die Anleitung liegt mit dem Pack in Application Support (`alfa/packs/<pack>/`) und ist dieselbe `wissen.md` plus das Format des Beipackzettels.
- Der Nutzer holt sie sich beim Assistenten in der App: Er fragt danach, der Assistent gibt ihm den Text als fertigen Prompt zum Kopieren. Damit gibt der Nutzer sie selbst frei, indem er sie weitergibt.

## Offen

- Wie werden Versionen eines Packs in einem Datensatz fortgeschrieben?
