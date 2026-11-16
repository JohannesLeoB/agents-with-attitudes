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

## Offen

- Wo liegt die Anleitung, die an fremde KIs geht, und wer gibt sie frei?
- Wie werden Versionen eines Packs in einem Datensatz fortgeschrieben?
