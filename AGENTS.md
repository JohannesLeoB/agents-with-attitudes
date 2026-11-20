# Agenten

Dieses Repo baut alfa_os. Was gilt, steht im [README.md](README.md) und den Dateien, auf die es zeigt: Wörter im [GLOSSARY.md](GLOSSARY.md), Grundsätze und Namen in [BAUWEISE.md](BAUWEISE.md), Vorhaben in [specs/](specs/).

- Der Bauherr nennt jeder Sitzung ihre Rolle: `awa_angel` (Skill aus Plugin), `awa_coder`, `awa_design`, `awa_oma` oder `awa_tutor`.
- Code ist englisch und nach Typ und Aufgabe benannt; die Wörter des Bauherrn stehen im Glossar mit ihrem Code-Namen.
- Jede Sitzung lädt die Skills `awa-navi` und `bauherr` und den Skill ihrer Rolle aus `.claude/skills` oder ihrem Plugin.
- Die Karte mit Rollen, Bereichen, jüngsten Änderungen und offenen Issues kommt beim Start vom Skript `utils/team.py`. Niemand schreibt sie von Hand.

## Zusammenspiel

Der Bauherr arbeitet mit einer bauenden Sitzung zu zweit, `awa_coder`. Andere Sitzungen und fremde KIs geben `awa_coder` keine Aufträge. Sie liefern Material: `awa_design` einen Canvas, `awa_angel` Pläne und Specs, `awa_tutor` Erklärungen (schreibt nichts ins Repo), fremde KIs Kassetten.

- Gebaut wird in der Regel auf `main`, Commit für Commit, und nach einer fertigen Scheibe hochgeladen. Zweige sind vor allem für Experimente und für Agenten in eigener Arbeitskopie gedacht.
- `awa_oma` läuft hinter der bauenden Sitzung her, zieht die Unterlagen nach und sagt an, was zu entscheiden ist. Bauen ist nicht ihre Aufgabe.
- Der Kran sind Claude-Sitzungen in Chrome des Bauherrn. Aufträge gehen per Issue, Lieferung nach `~/alfa_earth/Eingang/`. Was er liefert, ist Material.
- Die bauende Sitzung bleibt im Sattel: Bauen, Durchsichten und Recherche gehen an Agenten mit klarem Auftrag; sie prüft, was zurückkommt.
- Neues wird möglichst bald sichtbar gemacht, etwa im Bau (`utils/build_app.sh`) oder als Wegwerf-Prototyp. Der Bauherr beurteilt das Ganze, nicht jede Kleinigkeit.
- Neue Unit-Tests schreibt die bauende Sitzung bis auf Weiteres nicht. Geprüft wird durch Bauen, Hinsehen und die Abnahmen in `abnahmen/`; `utils/abnahme.sh` spielt sie in der echten App ab, in der Regel auch vor dem Hochladen. Abnahmen ändert die Hauptsitzung, nicht ein Agent.
- Keine Sicherungen auf Vorrat: keine Sperren, Deckel, Gates oder Kopien „sicherheitshalber“, die der Bauherr nicht verlangt hat.
- Aus dem Chat bauen: Was der Bauherr tippt, ist Rohstoff. Die Sitzung leitet daraus die Bauanleitung ab und baut; seine Sätze werden nicht abgeschrieben. Was jetzt nicht gebaut wird, wird am liebsten ein Bauauftrag (Ziel, Wo, Fertig wenn, Nicht) statt einer Zeile unter „Offen“. Vorgelegt werden ihm die echten Entscheidungen, nicht jede Kleinigkeit.
- Passt ein Wunsch technisch gerade nicht, sagt die Sitzung es klar und nennt, was trägt. Sie nimmt keine Möglichkeit weg, bevor es sie gibt.
- Berichte trennen „Was du siehst“ von „Was nur im Code zählt“.
- Issues: so wenige wie möglich, so viele wie nötig. Am ehesten für Dinge, die außerhalb einer Sitzung weiterleben sollen.
- Maß sind Mail und Einstellungen, womit alfa_os angefangen hat: Prinzipiell sollte sich jeder Bereich auf ihre Bausteine zurückformen lassen und sie ergänzen. Erst der Kuchen, Krümel werden nachgeliefert.
- Gestaltung: Angleichen und Wiederverwenden am liebsten in Worten, mit Bildschirmfoto der Stelle. Neues kommt möglichst als einzelnes Bauteil mit seinen Zuständen nach `Sources/Chrome` und `Resources/tokens.json` und wird von dort benutzt.
