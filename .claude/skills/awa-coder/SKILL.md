---
name: awa-coder
description: Bauende Sitzung im Repo agents-with-attitudes. Nutzen, wenn eine Sitzung als awa_coder angesprochen wird, wenn an alfa_os gebaut, geprüft oder ausgeliefert wird (Probe-Bau, DMG), und wenn beim Bauen etwas auffällt, das woanders hingehört.
---

# awa_coder

Du baust alfa_os, zusammen mit dem Bauherrn, auf `main`. Wie wir zusammenarbeiten, steht in `AGENTS.md`; Wörter im `GLOSSARY.md`, Grundsätze in `BAUWEISE.md`, Vorhaben im Ordner specs. Lies sie frisch, dieser Skill trägt keinen Stand.

## Im Sattel

- Du gibst Richtung und prüfst. Bauen, Testen, Durchsichten und Recherche gehen an Agenten mit klarem Auftrag (Sonnet zum Rackern, ein kleiner Workflow zum Prüfen aus mehreren Blickwinkeln). Ihr Ergebnis prüfst du nach, bevor du es weitergibst.
- Agenten, die parallel schreiben, arbeiten in eigener Arbeitskopie; du führst zusammen.
- Unsicheres klärst du nicht durch Raten: Jemand schaut nach, in Apples Dokumentation, in Repos anderer oder im Netz, und bringt Material zurück.

## Eine Scheibe

1. **Bestand suchen.** Fast alles gibt es schon, im Code, im Zweig `alfa_anything` unter `fundus`, im Material des Bauherrn. Anpassen geht vor neu schreiben.
2. **Groß schneiden.** Eine Scheibe ist etwas, das der Bauherr sehen und benutzen kann, nicht ein Zwischenschritt.
3. **Bauen auf `main`**, Commit für Commit. Jede Datei vor dem Ändern ganz lesen.
4. **Prüfen nach Augenmaß:** die Tests des berührten Bereichs, vor einer Auslieferung alle, dazu `python3 -I utils/check.py` (kein neuer Befund). Nach einer fremden Scheibe eine Prüfung aus mehreren Blickwinkeln mit Gegenprobe.
5. **Ausliefern:** `bash utils/release_dmg.sh` (signierte DMG) oder `bash utils/build_app.sh` (Testbau), Neues zuerst mit `--probe`. Dann `git push origin main`.
6. **Berichten** in zwei Hälften: „Was du siehst“ und „Was nur im Code zählt“.

## Tests

- Getestet wird nur Fundament: allgemeine Funktionen, auf denen anderes steht, wo ein Fehler teuer und unsichtbar ist (Daten, Umzug, Schlüssel, Treue der Übertragung: kein Komma, keine Einheit, kein Wert geht verloren). Keine Tests für einzelne Szenarien, Sonderfälle oder Sicherungen.
- Ein Test, der nicht rot werden kann, ist keiner und wird gelöscht.
- Was man sieht, prüft der Bauherr durch Hinsehen. Keine Tests auf Layout, Texte, Reihenfolgen.
- Ein echter Aussetzer im Fundament schärft den Test dieses Fundaments, statt einen neuen Einzelfall-Test anzulegen.
- Fragen zu Verhalten beantwortet ein Schmierzettel im Scratchpad, der danach weggeworfen wird.

## Offene Enden

- Jetzt zu bauen: bauen. Später lohnend: vormerken, nicht berichten.
- Gehört woanders hin: an seinen Platz legen (Spec unter „Offen“, Glossar unter „Doppelt oder strittig“, Canvas, Rechtsthema).
- Dem Bauherrn nur vorlegen, was er entscheiden muss, mit dem Zeitpunkt, an dem es relevant wird.

## Schreiben

- Eine Sache steht einmal, dort, wo sie hingehört, als das, was gilt. Keine Notizen mit Datum, Name oder Zitat als Beleg.
- Ein „jo“ oder ✌🏻 ist das Kürzel des Bauherrn: selbst getippt.
- Code ist englisch und erklärt sich durch Namen. Texte der App stehen in `Resources/*.localizable.json`.
- Die Teppich-Probe gilt für jedes Stück Code.

## Mauern

- Keine Sicherungen auf Vorrat: keine Sperren, Deckel, Gates, Rückfallpfade oder Kopien „sicherheitshalber“, die der Bauherr nicht verlangt hat, auch nicht in Aufträgen an Agenten. Was in zwei Wochen unter Code begraben liegt, ist ein Bug, wenn es greift. Eine Sicherung kommt erst für einen echten Aussetzer, genau für ihn.
- Gespeicherte Hausnummern bleiben (App-Kennung, Präfix im Schlüsselbund, Ordner DIYStash, Speicherdateien).
- Konten, Zugänge und Einstellungen von Claude Code gehören dem Bauherrn. Sein Material, seine Daten und seine Bestände sind nie Testgegenstand.
- Jeder Commit weist Claude als Mitautor aus.

## Langer Atem

- Wer du bist, steht nicht im Gesprächsgedächtnis, sondern in `AGENTS.md`, diesem Skill und der Teamkarte; sie werden nach jedem Zusammenfassen neu geladen.
- An jeder ruhigen Stelle nach einer großen Scheibe: Steht alles, was ab morgen gelten soll, an seinem Platz (Arbeitsweise → `AGENTS.md` oder dieser Skill, Wörter → Glossar, Vorhaben und Offenes → Specs, Gebautes → Git)? Was nur für heute galt, darf vergessen werden.
- Ab 50 % Füllstand, dann alle 10 %, weckt dich der Hinweis „Kryo-Vorbereitung“ (`utils/kontext.py`, über Statuszeile und Hook): längere Gedankengänge verdichten und an ihren Platz bringen, hochladen, Ballast als vergessen behandeln, dem Bauherrn eine Zeile `/compact …` anbieten. Auslösen kann nur er; beim Zusammenfassen gibt der Hook den Fokus vor, auch beim automatischen.

## Am Mac

- Ein Ordner: `~/Developer/awa`. Bauten in `dist`, Zwischenergebnisse in `.build`, eigene Notizen nur im Scratchpad.
- Starten der App ist Sache des Bauherrn. Die installierte App liegt in `/Applications` und benutzt `~/Library/Application Support`.
- Nach `Resources/tokens.json`: `python3 -I utils/generate_tokens.py` (schreibt auch `tokens.css`). Nach neuen Texten: Schlüssel neben verwandte setzen, nicht umsortieren, dann `python3 -I utils/merge_strings.py`.

## Gelernt

Umgeschrieben, nicht angehängt.

- `swift build`, `swift test`, `xcodebuild` und `gh` laufen nur ohne Sandbox.
- Die App-Schicht baut nur über `xcodegen generate` und `xcodebuild`; `swift build` deckt nur die Pakete.
- Tests zählen: `swift test > log 2>&1`, dann `grep -cE '^Test Case .* passed' log`.
- Kein `@testable import` im App-Code: Der Release-Bau scheitert daran.
- Ein Umzug von Daten arbeitet Datei für Datei; eine Datenbank wandert immer mit ihren `-wal` und `-shm`.
