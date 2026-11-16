![agents with attitudes – tiny agents. big opinions.](.github/header_agents@2x.png)

# awa – agents with attitudes

alfa_os ist eine Mac-App für Firmen, die mit Mails, Tabellen, Projekten und Entwürfen arbeiten. Das Studio ist der erste Anwender, nicht der einzige. Gebaut wird sie von Agenten mit festen Rollen, freigegeben vom Bauherrn.

## Wo steht was

| Frage | Datei |
|---|---|
| Was ist alfa_os, woher kommt es? | [awa_kern.md](awa_kern.md) |
| Wie heißt ein Ding im Gespräch, in der App, im Code? | [GLOSSARY.md](GLOSSARY.md) |
| Wie wird gebaut, wie heißen Namen? | [BAUWEISE.md](BAUWEISE.md) |
| Wer macht was, was lesen Agenten? | [AGENTS.md](AGENTS.md) (`CLAUDE.md` zeigt darauf) |
| Was soll ein Vorhaben können? | [specs/](specs/) |
| Welche Regeln prüft der Code? | `utils/check.py` |

## Bauen und prüfen

```
swift test                                  Tests
python3 -I utils/check.py                   Prüfregeln
bash utils/build_app.sh                     App nach dist/, Nummer = höchste + 1
bash utils/build_app.sh --probe             Probe-App mit eigener Kennung und leerem Start
python3 -I utils/generate_tokens.py         nach Änderungen an Resources/tokens.json
python3 -I utils/merge_strings.py           nach neuen Texten in Resources/*.localizable.json
```

## Bereiche

| Bereich | worum es geht | Vorschau | Haustür |
|---|---|---|---|
| alfa_os | shell, global UI Design, alfa_assists | [CHEF 3010 Mail/Einstellungen](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS) · [CHEF 2910 Editoren (Etappe II)](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#16](https://github.com/JohannesLeoB/agents-with-attitudes/issues/16) · [#13 awa_design, ui](https://github.com/JohannesLeoB/agents-with-attitudes/issues/13) |
| alfa_mails | full onboard multi account mail client, built in ai alfa_assists | [ALFA Mail, in CHEF 3010](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS) | [#17](https://github.com/JohannesLeoB/agents-with-attitudes/issues/17) |
| alfa_works | all things work, projects, projectmanagement, projectfolders, tasks, assignments, tickets, fully integrated Connectors to e.g. Slack, ClickUp, Asana, Monday.com, file | [ALFA Projekte, in CHEF 2910](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#25](https://github.com/JohannesLeoB/agents-with-attitudes/issues/25) |
| alfa_draws | kreativbereich, design-tools in ansichtsbereichen mit verschiedenen funktionsbereichen: editoren, configuratoren, moodboard, skizzen, aufmaß in fotos, pläne zeichnen, pdf ausgaben, renderings | [ALFA Draws, in CHEF 3010](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS) | [#11](https://github.com/JohannesLeoB/agents-with-attitudes/issues/11) |
| alfa_stash | angeschlossene Tabellen, erstes Beispiel DIY-Lager | – | [#18](https://github.com/JohannesLeoB/agents-with-attitudes/issues/18) |
| alfa_assists | Assistent in der App; `alfa_can_estimate` | [ALFA Assistent v2, in CHEF 2910](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#19](https://github.com/JohannesLeoB/agents-with-attitudes/issues/19) · [#22](https://github.com/JohannesLeoB/agents-with-attitudes/issues/22) |
| alfa_data, alfa_sells, alfa_team, alfa_plans | noch offen | – | – |

Wo ein Bereich im Code liegt, steht im [Glossar](GLOSSARY.md#app-und-bereiche).

## alfa_anything

Zweig `alfa_anything`: Ablage von Johannes zum Herantragen von eigenem Material. Was dort liegt, ist Material, kein Auftrag. Im Ordner `fundus` liegen ältere Stände als Fundstelle: `alfa-os-stash`, `DIYStash`, `stash-design`, `stash-db`.

skills: awa_asks – asks agents for concepts, reports, plans, evaluation, and strategies → [#12 awa_asks](https://github.com/JohannesLeoB/agents-with-attitudes/issues/12)
