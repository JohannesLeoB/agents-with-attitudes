---
name: awa-papercuts
description: Kleine bekannte Stolperstellen beim Arbeiten mit Werkzeugen in alfa_os, je eine Zeile „Wenn … → dann …“. Nutzen vor dem Zusammenführen von Agenten-Zweigen, vor Revert oder Amend, bei Konflikten in Resources/*.localizable.json, beim Schreiben oder Starten von Workflows, beim Bauen oder Installieren der App, beim Aufräumen von Arbeitskopien, wenn die Platte voll ist, wenn Dateien außerhalb des Repos nicht lesbar sind, nach jedem Zusammenfassen des Gesprächs und immer, wenn ein Werkzeug sich seltsam verhält.
---

# awa-papercuts

Kleine Schnitte, die Zeit kosten. Jede Zeile: Wenn … → dann …

Passiert ein neuer Papercut, schreibt die Sitzung sofort eine Zeile hierher. Was nicht mehr stimmt, wird gestrichen.

## Git

- Wenn `git revert` oder `git commit --amend` ansteht und der Baum nicht sauber ist → erst den Baum sauber machen. Nach einem gescheiterten Revert nie `--amend`, sonst wird der falsche Commit umgeschrieben.
- Wenn ein Merge in `Resources/*.localizable.json` Konflikte hat → beide Schlüssel behalten, dann `python3 -I utils/merge_strings.py`. Es schreibt auch `Resources/Localizable.xcstrings` neu, die nicht von Hand lösen.
- Wenn ein Merge Namen umbaut → danach bauen. Anderer Code hängt oft noch am alten Namen.

## Workflows

- Wenn ein Prompt in einem Workflow-Skript ein Apostroph enthält („Mail's“) → bricht ein String in einfachen Anführungszeichen. Prompts immer in Backticks schreiben.
- Wenn ein Workflow-Agent einen Bericht liefert → vollen Bericht als .txt-Datei in den Ordner berichte unter .build (Agenten dürfen keine neuen md-Dateien anlegen), Rückgabe höchstens 10 Zeilen (Urteil, Befunde als Datei:Zeile, Pfad). Das Skript gibt nur Kurzfassungen zurück; Volltexte gehen höchstens in den Prompt eines Zusammenfassers.

## Platte und Arbeitskopien

- Wenn die Platte voll ist → meist liegen Arbeitskopien unter .claude/worktrees und ihre Bauten in ~/Library/Developer/Xcode/DerivedData oder in .build. Dort zuerst aufräumen.
- Wenn Agenten-Arbeitskopien zusammengeführt sind → gleich mit `git worktree remove` entfernen, nie mit `--force`.
- Wenn ein Agent in seiner Arbeitskopie gebaut hat → danach ihren Ordner .build löschen.

## Bauen und Installieren

- Wenn `swift build`, `xcodebuild` oder `gh` in der Sandbox scheitern → ohne Sandbox laufen lassen.
- Wenn periphery im Paket „index store path does not exist“ meldet → mit `-- --build-system native` aufrufen; das neue Bausystem schreibt keinen Index.
- Wenn ein Probebau ansteht → `-scheme alfa_os` ausdrücklich nennen. Das erste Schema der Liste ist ein einzelnes Modul (Airtable) und prüft die App nicht.
- Wenn eine Funktion im Code liegt, aber nirgends angeschlossen ist → sie ist wahrscheinlich nicht tot. Erst in Ahnen und Entwürfen nachsehen, dann dem Bauherrn zeigen: anschließen oder weglassen.
- Wenn mehrere alfa_os gleichzeitig laufen → alle teilen eine App-Kennung, die Kennung trennt sie nicht. Mit `pkill -f` über den Pfad der .app beenden.

## Rechte auf dem Mac

- Wenn eine Datei auf dem Schreibtisch liegt → die Sitzung darf sie nicht lesen. Den Bauherrn bitten, sie nach ~/alfa_earth/Eingang zu legen.
- Wenn ein Schritt den Finder oder Apple Events braucht (auch `osascript`) → ist nicht erlaubt. Mit Shell-Befehlen arbeiten oder den Bauherrn bitten.
