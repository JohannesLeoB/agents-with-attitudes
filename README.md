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
| Was laden Sitzungen? | Skills in `.claude/skills`: `awa-navi`, `bauherr`, der Skill der Rolle |
| Was ist festgestellt und entschieden? | `.build/festgestellt.md` im Hauptordner (nicht im Git), Skill `bauherr` |
| Was soll ein Vorhaben können? | [specs/](specs/) |
| Welcher Entwurf gilt? | [specs/entwuerfe.md](specs/entwuerfe.md) |
| Welche Regeln prüft der Code? | `utils/check.py` |
| Welche Abnahmen laufen? | [abnahmen/](abnahmen/), `utils/abnahme.sh` |

## Bauen und prüfen

```
swift build                                       Pakete
xcodegen generate && xcodebuild -scheme alfa_os   App
python3 -I utils/check.py                         Prüfregeln
python3 -I utils/team.py [--check]                Karte beim Start; --check: Grenzen, tote Pfade, Issues
bash utils/bauteilbogen.sh                        Bauteilbogen aus dem jüngsten Bau
bash utils/abnahme.sh [app]                       Abnahmen in der echten App, Fotos nach .build/abnahme
bash utils/build_app.sh                           App nach dist/, Nummer = höchste + 1
bash utils/release_dmg.sh                         signierte DMG
python3 -I utils/generate_tokens.py               nach Änderungen an Resources/tokens.json
python3 -I utils/merge_strings.py                 nach neuen Texten in Resources/*.localizable.json
```

## Bereiche

| Bereich | worum es geht | Vorschau | Haustür |
|---|---|---|---|
| alfa_os | Hülle, Hub, Einstellungen, gemeinsame Bauteile | [Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) · [Nachplanung](https://claude.ai/artifact/DjF3CgtP9FBvGUu4ZjhnCG) · [Bauteilbogen](https://claude.ai/artifact/FNX3jdkMzPoRgmma5pndVj) · [Blob](https://claude.ai/artifact/XYJUbjKdm6VyPXmhTy9Cz3) · [alfa_os live](https://claude.ai/artifact/DaYYzxuZNtddT3kNB3cti9) | [#16](https://github.com/JohannesLeoB/agents-with-attitudes/issues/16) |
| alfa_mails | full onboard multi account mail client, built in ai alfa_assists | [Bau-Canvas](https://claude.ai/artifact/SAQmSJkEtr4E1EcNEChavt) · [Mail Richtungen](https://claude.ai/artifact/4yYi9Db2DnHCiDd4cmLcku) | [#17](https://github.com/JohannesLeoB/agents-with-attitudes/issues/17) |
| alfa_works | Projekte, Aufgaben, Projektordner. Ein Projekt ist ein Bündel; Stecker tragen bei, was zu ihm gehört. Stecker gibt es für ClickUp und Ordner; Slack, Asana, Monday.com sind Idee. | [Projekte, im Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#25](https://github.com/JohannesLeoB/agents-with-attitudes/issues/25) |
| alfa_draws | kreativbereich, design-tools in ansichtsbereichen mit verschiedenen funktionsbereichen: editoren, configuratoren, moodboard, skizzen, aufmaß in fotos, pläne zeichnen, pdf ausgaben, renderings | [alfa_draws · Bereich](https://claude.ai/artifact/UiMqrpA8yr6tcENkM1j9m5) | [#11](https://github.com/JohannesLeoB/agents-with-attitudes/issues/11) |
| alfa_stash | angeschlossene Tabellen, erstes Beispiel DIY Stash | [DIY Stash · Ansichtsbereich 1:1](https://claude.ai/artifact/F2XGd2kghfbMrRTsv6FdPc) · [DIY Stash 1:1](https://claude.ai/artifact/YXPU6H68QHSL3TEiV1JkEL) | [#18](https://github.com/JohannesLeoB/agents-with-attitudes/issues/18) |
| alfa_assists | Assistent in der App; `alfa_can_estimate` | [ALFA Assistent](https://claude.ai/artifact/NwyMBkyVo2irHn61X21HoG) · [Assistent v2, im Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#19](https://github.com/JohannesLeoB/agents-with-attitudes/issues/19) · [#22](https://github.com/JohannesLeoB/agents-with-attitudes/issues/22) |
| alfa_data, alfa_sells, alfa_team | noch offen | – | – |

Wo ein Bereich im Code liegt, steht im [Glossar](GLOSSARY.md#app-und-bereiche). Weitere Bereiche und Fähigkeiten stehen nur dort.

## alfa_anything

Zweig `alfa_anything`: Ablage des Bauherrn zum Herantragen von eigenem Material. Was dort liegt, ist Material, kein Auftrag. Im Ordner `fundus` liegen ältere Stände: `alfa-os-stash`, `DIYStash`, `stash-design`, `stash-db`. Gelesen wird dort nur, wenn der Bauherr darauf zeigt.
