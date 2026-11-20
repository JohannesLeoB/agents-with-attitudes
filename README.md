![agents with attitudes – tiny agents. big opinions.](.github/header_agents@2x.png)

# awa – agents with attitudes

alfa_os ist eine Mac-App für Firmen, die mit Mails, Tabellen, Projekten und Entwürfen arbeiten. Gebaut wird sie von Agenten mit festen Rollen, freigegeben vom Bauherrn.

## Wo steht was

| Was | Wo |
|---|---|
| Was alfa_os ist, woher es kommt | [awa_kern.md](awa_kern.md) |
| Wörter: sein Wort, was er meint, Name im Code | [GLOSSARY.md](GLOSSARY.md) |
| Grundsätze und Namen | [BAUWEISE.md](BAUWEISE.md) |
| Wie die Sitzungen zusammenarbeiten | [AGENTS.md](AGENTS.md) (`CLAUDE.md` zeigt darauf) |
| Was je Bereich geplant und noch nicht gebaut ist | [specs/](specs/), je Bereich unten verlinkt; was gebaut ist, zeigt der Code |
| Welcher Entwurf gilt | [specs/entwuerfe.md](specs/entwuerfe.md) |
| Wie eine Rolle arbeitet | Skills in `.claude/skills`: `awa-navi` für alle, der Skill der Rolle, `awa-papercuts` für Stolperstellen |
| Wie der Bauherr entscheidet | Skill `bauherr` |
| Was festgestellt und entschieden ist | `.build/festgestellt.md` im Hauptordner, nicht im Git |
| Was der Bauherr entscheiden muss | `.build/ansagen.md` im Hauptordner, nicht im Git |
| Material von außen, Lieferungen des Krans | `~/alfa_earth/Eingang/`, je Thema ein Ordner |
| Übergaben an Arbeit außerhalb des Repos | `~/alfa_earth/Ausgang/` |
| Material der Vorgänger | Zweig `alfa_anything` (Ordner `fundus` mit `alfa-os-stash`, `DIYStash`, `stash-design`, `stash-db`), `~/alfa_earth/Eingang/ahnen/landkarte.md`, Funktionsliste `~/alfa_earth/Eingang/mykilos/FUNKTIONEN_rest.md`; wer etwas sucht, fragt den Bauherrn |
| Code | `Sources` (Module), `App` (Ansichten), `Resources` (Tokens, Texte, Vorgaben); je Bereich im Glossar |
| Welche Regeln der Code prüft | `utils/check.py` |
| Welche Abnahmen laufen | [abnahmen/](abnahmen/), `utils/abnahme.sh` |

## Bauen und prüfen

```
swift build                                       Pakete
xcodegen generate && xcodebuild -scheme alfa_os   App
python3 -I utils/check.py                         Prüfregeln
python3 -I utils/team.py [--check]                Karte beim Start; --check: Grenzen, tote Pfade, Issues
bash utils/build_app.sh                           App nach dist/, Nummer = höchste + 1
bash utils/abnahme.sh [app]                       Abnahmen in der echten App, Fotos nach .build/abnahme
bash utils/bauteilbogen.sh [app]                  Bauteilbogen aus dem jüngsten Bau nach .build/bauteilbogen (index.html, worst.html)
bash utils/release_dmg.sh                         signierte DMG
python3 -I utils/generate_tokens.py               nach Änderungen an Resources/tokens.json
python3 -I utils/merge_strings.py                 nach neuen Texten in Resources/*.localizable.json
```

## Bereiche

| Bereich | Spec | Vorschau | Haustür |
|---|---|---|---|
| alfa_os | [Schalttafel](specs/schalttafel.md) | [Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) · [Nachplanung](https://claude.ai/artifact/DjF3CgtP9FBvGUu4ZjhnCG) · [Bauteilbogen](https://claude.ai/artifact/FNX3jdkMzPoRgmma5pndVj) · [Blob](https://claude.ai/artifact/XYJUbjKdm6VyPXmhTy9Cz3) · [alfa_os live](https://claude.ai/artifact/DaYYzxuZNtddT3kNB3cti9) | [#16](https://github.com/JohannesLeoB/agents-with-attitudes/issues/16) |
| alfa_mails | [alfa_mails](specs/alfa_mails.md) | [Bau-Canvas](https://claude.ai/artifact/SAQmSJkEtr4E1EcNEChavt) · [Mail Richtungen](https://claude.ai/artifact/4yYi9Db2DnHCiDd4cmLcku) | [#17](https://github.com/JohannesLeoB/agents-with-attitudes/issues/17) |
| alfa_works | [alfa_works](specs/alfa_works.md) | [Projekte, im Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#25](https://github.com/JohannesLeoB/agents-with-attitudes/issues/25) |
| alfa_draws | [alfa_draws](specs/alfa_draws.md) | [alfa_draws · Bereich](https://claude.ai/artifact/UiMqrpA8yr6tcENkM1j9m5) | [#11](https://github.com/JohannesLeoB/agents-with-attitudes/issues/11) |
| alfa_stash | [alfa_stash](specs/pack.md) | [DIY Stash · Ansichtsbereich 1:1](https://claude.ai/artifact/F2XGd2kghfbMrRTsv6FdPc) · [DIY Stash 1:1](https://claude.ai/artifact/YXPU6H68QHSL3TEiV1JkEL) | [#18](https://github.com/JohannesLeoB/agents-with-attitudes/issues/18) |
| alfa_assists | [alfa_assists](specs/alfa_assists.md) | [ALFA Assistent](https://claude.ai/artifact/NwyMBkyVo2irHn61X21HoG) · [Assistent v2, im Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) | [#19](https://github.com/JohannesLeoB/agents-with-attitudes/issues/19) · [#22](https://github.com/JohannesLeoB/agents-with-attitudes/issues/22) |
| alfa_alcatraz | [alfa_alcatraz](specs/alfa_alcatraz.md) | – | – |
| alfa_earth, alfa_data, alfa_sells, alfa_team | – | – | – |

Was ein Bereich ist und wo er im Code liegt, steht im [Glossar](GLOSSARY.md#app-und-bereiche); welche Entwürfe gelten, in [specs/entwuerfe.md](specs/entwuerfe.md).
