---
name: awa-papercuts
description: Kleine bekannte Stolperstellen beim Arbeiten mit Werkzeugen in alfa_os, je eine Zeile „Wenn … → dann …“. Nutzen vor dem Zusammenführen von Agenten-Zweigen, vor Revert, Amend oder Commit mit md-Dateien, bei Konflikten in Resources/*.localizable.json, beim Schreiben oder Starten von Workflows, beim Bauen oder Installieren der App, beim Aufräumen von Arbeitskopien, wenn die Platte voll ist, wenn Dateien außerhalb des Repos nicht lesbar sind, nach jedem Zusammenfassen des Gesprächs und immer, wenn ein Werkzeug sich seltsam verhält.
---

# awa-papercuts

Kleine Schnitte, die Zeit kosten. Jede Zeile: Wenn … → dann …

Passiert ein neuer Papercut, schreibt die Sitzung sofort eine Zeile hierher. Was nicht mehr stimmt, wird gestrichen.

## Festgestellt

- Wenn das Gespräch zusammengefasst wurde → zuerst .build/festgestellt.md lesen; Umgang damit steht in `awa-navi`.

## Git

- Wenn eine md-Datei mit einem Kopf `---` und `stale-refs:` beginnt → das schreibt das md-linker-Plugin. Nie committen, den Kopf nicht wieder einsetzen.
- Wenn Zweige zusammengeführt werden → vorher die md-Arbeitsdateien auf HEAD setzen (`git checkout -- <md>`), dann mergen.
- Wenn ein Commit md-Dateien enthält → `git show HEAD:<f> | head -1` prüfen. Die erste Zeile ist eine Überschrift, kein `---`.
- Wenn `git revert` oder `git commit --amend` ansteht und der Baum nicht sauber ist → erst den Baum sauber machen (md-Dateien auf HEAD). Nach einem gescheiterten Revert nie `--amend`, sonst wird der falsche Commit umgeschrieben.
- Wenn ein Merge in `Resources/*.localizable.json` Konflikte hat → beide Schlüssel behalten, dann `python3 -I utils/merge_strings.py`. Es schreibt auch `Resources/Localizable.xcstrings` neu, die nicht von Hand lösen.
- Wenn ein Merge Namen umbaut → danach bauen. Anderer Code hängt oft noch am alten Namen.
- Wenn nach einem Commit „passen Doku und Code hier nicht zusammen“ kommt → README, GLOSSARY oder Spec gleich nachziehen.
- Wenn `utils/team.py --nachziehen` von Hand gestartet hängt → es wartet auf Hook-Eingabe. Mit `< /dev/null` oder mit `--seit <commit>` starten.
- Wenn `utils/team.py --check` rot ist, weil eine Rolle ihren Skill aus einem Plugin hat → in AGENTS.md hinter die Rolle „(Skill aus Plugin)“ schreiben, etwa `awa_angel` (Skill aus Plugin).

## Workflows

- Wenn ein Prompt in einem Workflow-Skript ein Apostroph enthält („Mail's“) → bricht ein String in einfachen Anführungszeichen. Prompts immer in Backticks schreiben.
- Wenn ein Workflow-Agent einen Bericht liefert → vollen Bericht als .txt-Datei in den Ordner berichte unter .build (Agenten dürfen keine neuen md-Dateien anlegen), Rückgabe höchstens 10 Zeilen (Urteil, Befunde als Datei:Zeile, Pfad). Das Skript gibt nur Kurzfassungen zurück; Volltexte gehen höchstens in den Prompt eines Zusammenfassers.
- Wenn eine Scheibe fertig und hochgeladen ist und die Kontextanzeige über 75 % zeigt → dem Bauherrn das Zusammenfassen mit Fokus anbieten (Fokustext steht in festgestellt.md). Nach jedem Zusammenfassen zuerst festgestellt.md, `git log --oneline -15` und die Teamkarte lesen.

- Wenn eine Funktion im Code liegt, aber nirgends angeschlossen ist → das ist nicht Totcode, sondern eine Entscheidung des Bauherrn: anschließen oder weglassen. Nie still löschen (Lehre: DHL-Etiketten am 20.11.).

## Platte und Arbeitskopien

- Wenn die Platte voll ist → meist liegen Arbeitskopien unter .claude/worktrees und ihre Bauten in ~/Library/Developer/Xcode/DerivedData oder in .build. Dort zuerst aufräumen.
- Wenn Agenten-Arbeitskopien zusammengeführt sind → gleich mit `git worktree remove` entfernen, nie mit `--force`. Die Arbeitskopie .claude/worktrees/oma bleibt.
- Wenn ein Agent in seiner Arbeitskopie gebaut hat → danach ihren Ordner .build löschen.

## Bauen und Installieren

- Wenn `utils/check.py` etwas in dist/ meldet → dort liegt etwas anderes als .app oder .dmg. Wegräumen.
- Wenn ein Probebau ansteht → `-scheme alfa_os` ausdrücklich nennen. Das erste Schema der Liste ist ein einzelnes Modul (Airtable) und prüft die App nicht.
- Wenn ein Push angehalten wird → der Hook vor `git push` hat alfa_os nicht bauen können oder eine Abnahme ist rot. Die Fehler stehen in vor-push.log oder abnahme.log im Ordner .build.
- Wenn ein Agent eine Abnahme, einen Hook oder eine neue md-Datei nicht anfassen darf → das sind Schranke und Markdown-Schranke. Er meldet es der Hauptsitzung; nur sie ändert solche Dateien, jede Änderung steht im Protokoll unter ~/.claude/hook-protokoll und im Bericht an den Bauherrn.
- Wenn mehrere alfa_os gleichzeitig laufen → alle teilen eine App-Kennung, die Kennung trennt sie nicht. Mit `pkill -f` über den Pfad der .app beenden.

## Rechte auf dem Mac

- Wenn eine Datei auf dem Schreibtisch liegt → die Sitzung darf sie nicht lesen. Den Bauherrn bitten, sie nach ~/alfa_earth/Eingang zu legen.
- Wenn ein Schritt den Finder oder Apple Events braucht (auch `osascript`) → ist nicht erlaubt. Mit Shell-Befehlen arbeiten oder den Bauherrn bitten.
