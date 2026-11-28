---
name: awa-kneten
description: Swift-Code von alfa_os zusammenkneten – Splitterdateien zu Themendateien, Ports und Zwischenschichten mit nur einer Ausführung auflösen, Doppeltes zusammenlegen, Verhalten unverändert. Nutzen, wenn awa_coder einen Bereich aufräumt, wenn der Bauherr über zu viele Dateien, Zersplitterung, Hefeteig, Blumenkohl, Zeremonie oder doppelt Gebautes klagt, und bevor in einem zersplitterten Bereich neu gebaut wird.
---

# Kneten

Der Code ist aufgegangen: aus 337 Swift-Dateien wurden in zwei Wochen fast 1.500, über die Hälfte unter 50 Zeilen. Ursache war ein Prüfskript, das jeden Typ in eine eigene Datei und einen Ordner nach seiner Art (Model, Logic, Port, Adapter, State, Store, Tool) zwang – und ein Agent, der jeden Befund mechanisch grün machte. Das Skript ist gelöscht. Kneten heißt: zurück zu Dateien, die ein Thema ganz erzählen, so dass ein Mensch eine Fähigkeit an einer Stelle findet.

Die App verhält sich danach genau wie vorher. Kneten ist Umbau in der Werkstatt, nicht am Möbel des Kunden.

## Ablauf je Bereich

Ein Bereich ist ein Modul (`Sources/<Modul>`) oder eine Ansicht (`App/<Bereich>`). Einer nach dem anderen, beginnend mit dem größten.

1. **Messen.** `bash .claude/skills/awa-kneten/scripts/measure.sh Sources/<Modul>` – Dateien, Zeilen, Splitter notieren.
2. **Ganz lesen.** Jede Datei des Bereichs, dazu wer von außen auf ihn zugreift (`git grep` nach den öffentlichen Typen). Erst lesen, dann schneiden – sonst entsteht wieder Sortieren nach Art statt nach Sinn.
3. **Themen finden.** Ein Thema ist, was der Nutzer als eine Sache kennt: „Kontakt speichern“, „Kasse“, „Unterlage im Plan“. Schreib dir die Themenliste mit den Dateien, die dazugehören. Gehören Dateien zu keinem Thema, sind sie oft tot – prüfen, ob jemand sie ruft.
4. **Zusammenlegen.**
   - Was zu einem Thema gehört, kommt in eine Datei, benannt nach dem Haupttyp oder dem Thema. Werte, Fehler, Hilfsfunktionen und kleine Erweiterungen wohnen bei dem, der sie braucht.
   - Ordner nach Art (Model/Logic/Port/…) auflösen, wo sie nur sortieren. Unterordner nach Thema sind erlaubt, wenn ein Modul sonst unübersichtlich wird.
   - Eine Datei wächst so weit, wie ihr Thema reicht. Wird sie zu lang zum Lesen, nach Thema teilen, nie nach Art.
5. **Zeremonie abbauen.**
   - Ein Protokoll (Port) mit genau einer Ausführung: Protokoll weg, Aufrufer sprechen die Ausführung direkt an. Bleibt, wenn es zwei echte Ausführungen gibt – auch ein Test-Ersatz, den ein bestehender Test wirklich benutzt, zählt.
   - Schichten, die nur durchreichen (Store ruft Engine ruft Client mit denselben Argumenten): auf die Stelle zusammenziehen, die etwas tut.
   - Registrierungen und Fabriken für Dinge, die es nur einmal gibt: direkt anlegen.
6. **Doppeltes zusammenlegen.** Typen mit denselben Feldern, zweimal gebaute Netzabfragen, zweimal gebaute Anmeldewege: eine Fassung behalten, die vollständigere, alle Aufrufer darauf umstellen.
7. **Bauen.** `xcodegen -q`, App mit `xcodebuild`, Paket mit `swift build --build-tests`. Rot heißt: Fehler beheben, nicht zurückspalten.
8. **Einchecken.** Ein Commit je Bereich, englisch, kurz („Assistant: kneaded into topic files, single-use ports removed“). Push über das Prüftor.

## Was gleich bleibt

- Verhalten, Texte, Einstellungen, gespeicherte Namen und Dateiformate. Gespeicherte Namen (Codable-Schlüssel, Dateinamen in alfa_earth, Tool-Namen des Assistenten) nie umbenennen.
- Öffentliche Namen, die andere Module benutzen – außer der Typ fällt beim Kneten ganz weg.
- Bestehende Testziele kompilieren weiter; Tests passt du an, wenn ein Port wegfällt.

## Was nicht dazukommt

Kein neues Prüfskript, keine Regel über Dateigrößen oder Ordner, keine neue Abstraktion „für später“. Kneten macht den Code kleiner, nicht anders ordentlich.

## Bericht an den Bauherrn

Kurz, je Bereich:
- **Zahlen:** Dateien, Zeilen, Splitter vorher → nachher.
- **Was du siehst:** nichts – die App bleibt gleich. Falls doch etwas anders aussehen könnte, genau nennen.
- **Was nur im Code zählt:** welche Themen jetzt wo liegen, welche Ports und Doppelungen weg sind, was tot war.
- **Nicht geprüft:** was nur am Fenster oder mit echten Konten zu prüfen wäre.
