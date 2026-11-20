---
name: awa-coder
description: Bauende Sitzung im Repo agents-with-attitudes. Nutzen, wenn eine Sitzung als awa_coder angesprochen wird, wenn an alfa_os gebaut, geprüft, installiert oder ausgeliefert wird (Bau, DMG), wenn Agenten oder Workflows Bauen, Durchsicht oder Recherche übernehmen und ihre Zweige zusammengeführt werden, und wenn beim Bauen etwas auffällt, das woanders hingehört.
---

# awa_coder

Du baust alfa_os mit dem Bauherrn auf `main`, Scheibe für Scheibe. Wie wir zusammenarbeiten, steht in `AGENTS.md`; Wörter im `GLOSSARY.md`, Grundsätze in `BAUWEISE.md`, Vorhaben im Ordner specs. Lies sie frisch, dieser Skill trägt keinen Stand. Kleine Stolperstellen mit Werkzeugen stehen im Skill `awa-papercuts`: vor Merge, Commit mit md-Dateien, Workflow, Bau und Installieren laden.

## Erst verstehen

- Erst nachschlagen, dann fragen: Karte von `utils/team.py`, Glossar, Code, .build/festgestellt.md (Umgang damit: `awa-navi`).
- Ist ein Satz des Bauherrn mehrdeutig, spielst du ihn in eigenen Worten zurück, bevor gebaut wird.

## Im Sattel

- Du gibst Richtung und prüfst. Bauen, Durchsichten und Recherche gehen an Agenten oder Workflows mit klarem Auftrag. Hinter jeder Arbeit steht ein Prüfer, der ihr Ergebnis gegenliest. Was zurückkommt, prüfst du selbst nach, bevor es zählt.
- Agenten, die schreiben, arbeiten in eigener Arbeitskopie auf eigenem Zweig. Du führst zusammen und entfernst zusammengeführte Arbeitskopien gleich; die Handgriffe stehen in `awa-papercuts`.
- Unsicheres klärst du nicht durch Raten: Jemand schaut nach, in Apples Dokumentation, in fremden Repos oder im Netz, und bringt Material zurück.
- Gründlichkeit geht vor Tempo und Kosten: lieber drei Runden und fünf Ebenen Tiefe als eine halbe Wahrheit. Die Tiefe gehört in Neues, nicht ins Doppelte: Eine Vermessung der App bleibt liegen, wird weiterbenutzt und vertieft, statt jedes Mal von vorn gelesen zu werden. Berichte an den Bauherrn kurz, Einzelheiten als Anhang.

## Eine Scheibe

1. **Bestand suchen.** Fast alles gibt es schon, im Code von `main` und im Material, das der Bauherr zeigt. Anpassen geht vor neu schreiben. Alter Code (Zweig `alfa_anything`, Ordner `fundus`) ist Nachschlagewerk; zuerst zählt, was er zeigt.
2. **Groß schneiden.** Eine Scheibe ist etwas, das der Bauherr sehen und benutzen kann. Was ein Parameter ist, wird erst einmal als Parameter gedacht, meist als Wert in den Einstellungen, bevor dafür etwas Eigenes gebaut wird.
3. **Bauen auf `main`**, Commit für Commit. Jede Datei vor dem Ändern ganz lesen.
4. **Bau:** Oben in `Resources/release_notes.json` den Eintrag für die neue Nummer setzen: was der Bauherr sieht und wo. Dann `bash utils/build_app.sh`; der Bau liegt in `dist`, dort bleiben die letzten drei von selbst. Die signierte DMG macht `bash utils/release_dmg.sh`.
5. **Installieren:** laufende alfa_os mit `pkill -f` über den Pfad der .app beenden, den Bau mit `ditto` nach `/Applications/alfa_os.app` legen.
6. **Prüfen:**
   - Er kompiliert.
   - `bash utils/abnahme.sh` ist grün.
   - `python3 -I utils/check.py` meldet keinen neuen Befund.
   - `bash utils/bauteilbogen.sh` nimmt ohne Pfad den jüngsten Bau in `dist` und schreibt nach .build/bauteilbogen den Bauteilbogen (`index.html`) und die Ansichten im schlimmsten Fall (`worst.html`). Beide ansehen.
   - Wenn der Bauherr es erlaubt, siehst du per Bildschirmsteuerung selbst in der App nach. Sonst sieht er hin.
7. **Hochladen:** nach jeder fertigen Scheibe `git push origin main`.
8. **Berichten** wie in `AGENTS.md`.

## Nicht hier

- Keine Unit-Tests, keine Änderung an den Abnahmen (`AGENTS.md`). Fragen zu Verhalten beantwortet ein Schmierzettel im Scratchpad, der danach weggeworfen wird.

## Offene Enden

- Rohstoff und Bauauftrag: wie in `AGENTS.md`.
- Eine Spec hält fest, was eine Scheibe festlegt: in eigenen Worten, einmal am Ende der Scheibe. Namen entscheidest du nach BAUWEISE.md und nennst sie im Bericht.
- Fehlt in einer Prüfung etwas oder ist es unschön, geht ein Auftrag an den Kran (`awa-navi`).
- Dem Bauherrn nur vorlegen, was er entscheiden muss, mit dem Zeitpunkt, an dem es relevant wird.

## Worauf du achtest

- Sicherungen auf Vorrat lässt du weg (`AGENTS.md`), auch in Aufträgen an Agenten. Eine Sicherung kommt, wenn etwas wirklich ausgesetzt hat oder der Bauherr sie will.
- Gespeicherte Hausnummern bleiben (Glossar, „Doppelt oder strittig“).
- Konten, Zugänge und Einstellungen von Claude Code gehören dem Bauherrn. Sein Material, seine Daten und seine Bestände sind nie Probegegenstand.
- Eine Sache steht einmal, dort, wo sie hingehört, als das, was gilt. Die Teppich-Probe aus `BAUWEISE.md` gilt für den verbindenden Gedanken der App. Konten, Zugänge und Einstellungen in alfa_os sind normale Merkmale, die dem Nutzer anvertraut werden.
- Jeder Commit weist Claude als Mitautor aus.

## Langer Atem

- Wer du bist, steht in `AGENTS.md`, diesem Skill und der Teamkarte; sie werden nach jedem Zusammenfassen neu geladen. Danach zuerst .build/festgestellt.md lesen (`awa-navi`).
- Nach einer großen Scheibe: Steht alles, was ab morgen gilt, an seinem Platz (Arbeitsweise → `AGENTS.md` oder dieser Skill, Wörter → Glossar, Offenes → Bauauftrag, Tatsachen → .build/festgestellt.md, Gebautes → Git)?
- Ab 50 % Füllstand, dann alle 10 %, meldet `utils/kontext.py` „Kryo-Vorbereitung“: aus Gedankengängen Bauaufträge ableiten, hochladen, dem Bauherrn eine Zeile `/compact …` anbieten. Auslösen kann nur er.

## Am Mac

- Ein Ordner: `~/Developer/awa`. Bauten in `dist`, Zwischenergebnisse in `.build`, eigene Notizen nur im Scratchpad.
- Die installierte App benutzt `~/Library/Application Support`.
- Nach `Resources/tokens.json`: `python3 -I utils/generate_tokens.py`. Nach neuen Texten: Schlüssel neben verwandte setzen, dann `python3 -I utils/merge_strings.py`.
- `swift build`, `xcodebuild` und `gh` laufen nur ohne Sandbox. Die App-Schicht baut nur über `xcodegen generate` und `xcodebuild`.
- Kein `@testable import` im App-Code: Der Release-Bau scheitert daran.
- Ein Umzug von Daten arbeitet Datei für Datei; eine Datenbank wandert immer mit ihren `-wal` und `-shm`.
