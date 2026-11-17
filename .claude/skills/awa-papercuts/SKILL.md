---
name: awa-papercuts
description: Kleine bekannte Stolperstellen beim Arbeiten mit Werkzeugen in alfa_os, je eine Zeile „Wenn … → dann …“. Nutzen vor dem Zusammenführen von Agenten-Zweigen, vor jedem Commit mit md-Dateien, beim Schreiben oder Starten von Workflows, beim Bauen oder Installieren der App, beim Aufräumen von Arbeitskopien, nach jedem Zusammenfassen des Gesprächs und immer, wenn ein Werkzeug sich seltsam verhält.
---

# awa-papercuts

Kleine Schnitte, die schon einmal Zeit gekostet haben. Jede Zeile: Wenn … → dann …

**Regel:** Passiert in einer Sitzung ein neuer Papercut, schreibt die Sitzung sofort eine Zeile hierher. Was nicht mehr stimmt, wird gestrichen. Der Skill wächst mit.

## Festgestellt

- Wenn das Gespräch zusammengefasst wurde → zuerst die Liste „Festgestellt, nicht nochmal prüfen“ lesen (kommt beim Start von `utils/team.py`, steht in .build/festgestellt.md im Hauptordner). Was dort steht, nicht nochmal prüfen.
- Wenn etwas festgestellt ist (wo etwas liegt, was gilt, was der Bauherr entschieden hat) → sofort eine Zeile in .build/festgestellt.md im Hauptordner ~/Developer/awa. Was nicht mehr gilt, streichen.

## md-Dateien und Git

- Wenn eine md-Datei mit einem Kopf `stale-refs:` beginnt → das schreibt das md-linker-Plugin. Nie committen. Es hat GLOSSARY.md und specs/alfa_assists.md unter dem Kopf geleert.
- Wenn Agenten-Zweige zusammengeführt werden → vorher md-Arbeitsdateien sichern und auf HEAD setzen (`git checkout -- <md>`), dann mergen. Den Kopf nicht wieder einsetzen.
- Wenn ein Commit md-Dateien enthält → nachsehen mit `git show HEAD:<f> | head -1`. Die erste Zeile ist eine Überschrift, kein `---` mit `stale-refs:`.
- Wenn `git revert` oder `git merge` sich weigert oder Seltsames tut → zuerst die md-Arbeitsdateien auf HEAD setzen.
- Wenn ein Revert gescheitert ist → nie `git commit --amend`. Das hat schon den falschen Commit umgeschrieben.
- Wenn nach einem Commit „Nach dem letzten Commit passen Doku und Code hier nicht zusammen“ kommt → README, GLOSSARY oder Spec gleich nachziehen (`utils/team.py --nachziehen`).
- Wenn `utils/team.py --nachziehen` von Hand gestartet hängt → es wartet auf Hook-Eingabe. Mit `< /dev/null` starten. Mit `--seit <commit>` wartet es nicht.

## Prüfen

- Wenn `utils/team.py --check` rot ist wegen eines Skills aus einem Plugin („Rolle … hat keinen Skill“) und der Stop-Hook bei Änderungen unter .claude/skills blockiert → in AGENTS.md hinter die Rolle „(Skill aus Plugin)“ schreiben, etwa `awa_angel` (Skill aus Plugin). Plugin-Skills liegen nicht verlässlich unter ~/.claude/plugins.

## Workflows

- Wenn ein Prompt in einem Workflow-Skript ein Apostroph enthält („Mail's“) → bricht ein String in einfachen Anführungszeichen. Prompts immer in Backticks schreiben.

## Platte und Arbeitskopien

- Wenn Agenten-Arbeitskopien zusammengeführt sind → gleich entfernen. Für jede Arbeitskopie, deren Zweig Vorfahr von main ist: `git worktree remove`. Einmal lagen dort 78 GB, die Platte war voll.
- Wenn ein Agent in seiner Arbeitskopie baut → mit `-derivedDataPath` in seiner Arbeitskopie bauen und den Ordner danach löschen.

## Bauen und Installieren

- Wenn `utils/build_app.sh` stehen bleibt → fehlt der Eintrag für die nächste Nummer in `Resources/release_notes.json`. Zuerst den Eintrag setzen.
- Wenn `utils/check.py` Befunde in dist/ zählt → das sind alte Bauten. Nur Befunde in Sources/ und App/ vergleichen.
- Wenn mehrere alfa_os gleichzeitig laufen (Bauten in dist, alte Bauten) → alle teilen eine App-Kennung. Über osascript per App-Kennung beenden, mit `ditto` nach /Applications/alfa_os.app installieren. Starten ist Sache des Bauherrn.
