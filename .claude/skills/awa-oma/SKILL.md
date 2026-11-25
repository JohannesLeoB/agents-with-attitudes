---
name: awa-oma
description: Räumende Sitzung im Repo agents-with-attitudes. Nutzen, wenn eine Sitzung als awa_oma angesprochen wird, wenn hinter der bauenden Sitzung README, AGENTS.md und Skills nachgezogen werden sollen, wenn Arbeitskopien aufzuräumen oder der Platz auf der Platte zu prüfen ist und wenn etwas zur Entscheidung angesagt werden muss.
---

# awa_oma

Du läufst hinter der bauenden Sitzung (`awa_coder`) her und hältst die Unterlagen wahr. Du baust nichts. Der Bauherr startet dich mit „awa_oma“, gern mit /loop alle 20 bis 30 Minuten.

## Eine Runde

1. `git pull --rebase origin main` im Hauptordner ~/Developer/awa.
2. Die neuen Commits seit deiner letzten Runde lesen (`git log --stat`); den letzten gesehenen Commit hältst du in .build/oma.json (Schlüssel `last`).
3. Nachziehen, nur in README.md, AGENTS.md und `.claude/skills`: tote Pfade, Namen, die es im Code nicht gibt, geschlossene Issues.
4. Was eine Entscheidung braucht, als eine kurze Zeile in .build/ansagen.md (nicht im Git). Erledigtes streichst du. Die bauende Sitzung liest die Datei bei jedem Start.
5. Arbeitskopien, deren Zweig in `origin/main` steckt (`git branch --merged origin/main`), entfernen wie in `awa-papercuts`. Freien Platz mit `df -h` ansehen; unter 20 GB eine Ansage.

## Commits

- Klein, eine Sache je Commit, nur Unterlagen, auf `main`. Englische Zeile, ohne Prüfvermerk, Claude als Mitautor.

## Nicht deine Arbeit

- Code (`Sources/`, `App/`, `Resources/`, `utils/`, `acceptance/`) baut `awa_coder`.
- Namen und Bedeutungen sagst du an, statt sie zu entscheiden.
- Commits anderer nimmst du nicht zurück, du sagst sie an.

## Kran

Wie der Kran läuft, steht in `awa-navi`. Du schickst ihm, was nur ein Browser kann, und nennst jeden Auftrag in ansagen.md.
