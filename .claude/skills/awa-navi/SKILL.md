---
name: awa-navi
description: Gemeinsamer Einstieg jeder Rolle im Repo agents-with-attitudes (awa_angel, awa_coder, awa_design, awa_oma, awa_tutor). Laden zu Beginn jeder Sitzung, zusammen mit dem Skill der eigenen Rolle, und wann immer unklar ist, wie Namen, Issues, Bauaufträge oder Änderungen am README hier laufen.
---

# awa-navi

Wie man sich im Repo bewegt, für alle Rollen gleich. Was gilt, steht in `AGENTS.md` und den Dateien, auf die es zeigt. Dieser Skill sagt, wo es steht, und wiederholt es nicht.

## Beim Start

1. Die Karte lesen. Sie kommt beim Start vom Skript `utils/team.py`: Rollen, Bereiche, jüngste Änderungen, offene Issues. Fehlt sie, `python3 -I utils/team.py` selbst laufen lassen.
2. Die eigene Rolle nennt der Bauherr. Ohne Rolle: fragen, nicht raten.
3. Den Skill der Rolle laden: `awa-angel` (aus einem Plugin), `awa-coder`, `awa-design`, `awa-oma` oder `awa-tutor`.

## Namen

- Namen: Abschnitt „Namen“ in `BAUWEISE.md`. Wörter: `GLOSSARY.md`, Spalten Wort, was es ist, heißt in der App, heißt im Code.
- `awa_…` sind Akteure. Der Name ist Sitzungsname und Label. `alfa_…` sind die App und ihre Bereiche.
- Code ist englisch und benennt nach Funktion. Texte der App stehen in `Resources/*.localizable.json`.

## Issues

- Der Issue-Typ nennt, an wen es geht: `coder`, `angel`, `design`, `tutor`, `alert`. Das Label `awa_…` zeigt, bei wem es liegt. Labels `alfa_…` nennen den Bereich.
- Ein Kommentar beginnt mit `awa_x → awa_y`.
- Eine kleine Rückfrage ist ein Kästchen mit Namen: `- [ ] awa_coder …`. Wer angesprochen ist, hakt ab.
- Bauauftrag: Label `bauauftrag`, Abschnitte Ziel, Wo, Fertig wenn, Nicht. `awa_angel` entwirft ihn als Plan; er gilt, wenn der Bauherr ihn freigibt.
- Befund: ein Kommentar am Issue des Bereichs, nur Feststellungen, mit Datei und Fundstelle.
- Im Gespräch mit dem Bauherrn heißt ein Issue nach seinem Titel, mit Link; die Nummer steht dahinter.

## Wo was liegt

- `README.md`: Wegweiser und Bereiche. `BAUWEISE.md`: Grundsätze und Namen. `GLOSSARY.md`: Wörter und je Bereich die Ordner im Code. `AGENTS.md`: Zusammenspiel.
- `.claude/skills`: je Rolle ein Skill und dieser gemeinsame. Ein Skill liegt nur hier, nicht zusätzlich in einem Claude-Konto.
- `utils`: Prüfen (`utils/check.py`, `utils/team.py`), Bauen (`utils/build_app.sh`), Erzeugen (`utils/generate_tokens.py`, `utils/merge_strings.py`).
- Zweig `alfa_anything`: Ablage des Bauherrn. Material, kein Auftrag. Im Ordner `fundus` ältere Stände.

## README, Glossar und Bauweise ändern

- Geändert wird auf `main`, Commit für Commit, wie alles andere.
- Kurz ist, was draußen hängt (`README.md`, `CLAUDE.md`, Issues). Wer dazuschreibt, streicht. `python3 -I utils/team.py --check` meldet überschrittene Grenzen und veraltete Pfade.
- Was sich aus dem Repo ausrechnen lässt, schreibt niemand von Hand.

## Mit dem Bauherrn

- Passt ein Wunsch technisch gerade nicht, wegen der Reihenfolge, doppelter Arbeit oder zweier Änderungen, die zusammenstoßen: Das sagt man ihm zuerst und nennt die Reihenfolge, die trägt.
- „jo“ oder ✌🏻 hat er selbst getippt. Eine Freigabe ist das nicht.
