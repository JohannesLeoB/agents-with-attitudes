---
name: awa-papercuts
description: Kleine bekannte Stolperstellen beim Arbeiten mit Werkzeugen in alfa_os, je eine Zeile „Wenn … → dann …“. Nutzen vor dem Zusammenführen von Agenten-Zweigen, vor Revert, Amend oder Commit mit md-Dateien, bei Konflikten in Resources/*.localizable.json, beim Schreiben oder Starten von Workflows, beim Bauen oder Installieren der App, wenn die Platte voll ist, wenn Dateien außerhalb des Repos nicht lesbar sind, nach jedem Zusammenfassen des Gesprächs und immer, wenn ein Werkzeug sich seltsam verhält.
---

# awa-papercuts

Kleine Schnitte, die schon einmal Zeit gekostet haben. Jede Zeile: Wenn … → dann …

Passiert ein neuer Papercut, schreibt die Sitzung sofort eine Zeile hierher. Was nicht mehr stimmt, wird gestrichen.

## Festgestellt

- Wenn das Gespräch zusammengefasst wurde → zuerst .build/festgestellt.md im Hauptordner ~/Developer/awa lesen (kommt auch beim Start von `utils/team.py`). Was dort steht, nicht nochmal prüfen.
- Wenn etwas festgestellt ist (wo etwas liegt, was gilt, was der Bauherr entschieden hat) → sofort eine Zeile in .build/festgestellt.md. Was nicht mehr gilt, streichen.

## Git

- Wenn eine md-Datei mit einem Kopf `---` und `stale-refs:` beginnt → das schreibt das md-linker-Plugin. Nie committen, den Kopf nicht wieder einsetzen.
- Wenn Zweige zusammengeführt werden → vorher die md-Arbeitsdateien auf HEAD setzen (`git checkout -- <md>`), dann mergen.
- Wenn ein Commit md-Dateien enthält → `git show HEAD:<f> | head -1` prüfen. Die erste Zeile ist eine Überschrift, kein `---`.
- Wenn `git revert` oder `git commit --amend` ansteht und der Baum nicht sauber ist → erst den Baum sauber machen (md-Dateien auf HEAD). Nach einem gescheiterten Revert nie `--amend`, sonst wird der falsche Commit umgeschrieben.
- Wenn ein Merge in `Resources/*.localizable.json` Konflikte hat → beide Schlüssel behalten, dann `python3 -I utils/merge_strings.py`.
- Wenn ein Merge Namen umbaut (etwa Abschnitte der Einstellungen) → nach jedem Merge bauen. Anderer Code hängt oft noch am alten Namen.
- Wenn nach einem Commit „passen Doku und Code hier nicht zusammen“ kommt → README, GLOSSARY oder Spec gleich nachziehen.
- Wenn `utils/team.py --nachziehen` von Hand gestartet hängt → es wartet auf Hook-Eingabe. Mit `< /dev/null` oder mit `--seit <commit>` starten.
- Wenn `utils/team.py --check` rot ist, weil eine Rolle ihren Skill aus einem Plugin hat → in AGENTS.md hinter die Rolle „(Skill aus Plugin)“ schreiben, etwa `awa_angel` (Skill aus Plugin).

## Workflows

- Wenn ein Prompt in einem Workflow-Skript ein Apostroph enthält („Mail's“) → bricht ein String in einfachen Anführungszeichen. Prompts immer in Backticks schreiben.

## Platte und Arbeitskopien

- Wenn die Platte voll ist → meist liegen Arbeitskopien unter .claude/worktrees und ihre Bauten in DerivedData oder .build. Dort zuerst aufräumen.
- Wenn Agenten-Arbeitskopien zusammengeführt sind → gleich `git worktree remove` für jede, deren Zweig Vorfahr von main ist.
- Wenn ein Agent in seiner Arbeitskopie gebaut hat → danach ihren Ordner .build löschen.

## Bauen und Installieren

- Wenn `utils/build_app.sh` vor dem Bauen abbricht → fehlt in `Resources/release_notes.json` der Eintrag für die nächste Nummer. Zuerst oben eintragen, was der Bauherr sieht und wo.
- Wenn `utils/check.py` etwas in dist/ meldet → dort liegt etwas anderes als .app oder .dmg. Wegräumen.
- Wenn mehrere alfa_os gleichzeitig laufen → alle teilen eine App-Kennung, die Kennung trennt sie nicht. Mit `pkill -f` über den Pfad der .app beenden, mit `ditto` nach /Applications/alfa_os.app installieren.

## Rechte auf dem Mac

- Wenn eine Datei auf dem Schreibtisch, in Dokumente oder Downloads liegt → die Sitzung darf sie nicht lesen. Den Bauherrn bitten, sie nach ~/alfa_earth/Eingang zu legen.
- Wenn ein Schritt den Finder oder Apple Events braucht (auch `osascript`) → ist nicht erlaubt. Mit Shell-Befehlen arbeiten oder den Bauherrn bitten.
