---
name: awa-navi
description: Gemeinsamer Einstieg jeder Rolle im Repo agents-with-attitudes (awa_angel, awa_coder, awa_design, awa_oma, awa_tutor). Laden zu Beginn jeder Sitzung, zusammen mit dem Skill der eigenen Rolle, und wann immer unklar ist, wo etwas liegt oder wie Issues und der Kran laufen.
---

# awa-navi

Wo was liegt, zeigt das README; was gilt, steht in `AGENTS.md`. Dieser Skill wiederholt es nicht.

## Beim Start

1. Die eigene Rolle nennt der Bauherr. Ohne Rolle: fragen, nicht raten.
2. Den Skill der Rolle laden: `awa-angel` aus seinem Plugin, `awa-coder`, `awa-design`, `awa-oma` oder `awa-tutor` aus `.claude/skills`. Dazu `bauherr`; bei Ärger mit Werkzeugen `awa-papercuts`.
3. Lesen: `git log --oneline -15`, die offenen Issues (`gh issue list`), .build/ansagen.md.
4. Nach jedem Zusammenfassen des Gesprächs dieselben drei Dinge noch einmal.

## Issues

- So wenige wie möglich, für Dinge, die eine Sitzung überdauern, mit griffigem Titel. Im Gespräch heißt ein Issue nach seinem Titel, mit Link.
- Labels: `alfa_…` nennt den Bereich, dazu die Art, etwa `bereich`, `bauauftrag`, `befund`, `idea`, `open-point`.
- Bauauftrag: Abschnitte Ziel, Wo, Fertig wenn, Nicht. Das Ja des Bauherrn braucht er bei einer neuen Richtung. Ist „Fertig wenn“ erfüllt, wird das Issue geschlossen.
- Befund: nur Feststellungen, mit Datei und Fundstelle.

## Kran

- `awa_chromecrane` ist Claude im Chrome des Bauherrn. Er sieht claude.ai-Artifacts und Chats, Google Drive, Airtable und GitHub im Browser.
- Ein Auftrag ist ein Issue „Chrome-Sitzung: …“ mit klarem Prompt und Lieferort `~/alfa_earth/Eingang/<thema>/`. Was er liefert, ist Material.

## Mit dem Bauherrn

- „jo“ oder ✌🏻 heißt zuerst: Das hat der Bauherr selbst getippt. Ob es auch eine Zustimmung ist, sagt der Satz drumherum.
