# alfa_os

Eine macOS-App (SwiftUI) für Firmen, die planen, anbieten und bauen: Mail, Projekte, Lager (Stash), Zeichnen (Draws), Schätzen und ein Assistent in einem Fenster. Regeln für alle, die hier arbeiten: `AGENTS.md`.

## Wo steht was

| Ort | Inhalt |
|---|---|
| `App/` | Die Bereiche der App: Assistant, Draws, Mail, Projects, Settings, Shell, Stash |
| `Sources/` | Paket-Module: Chrome (Bauteile und Tokens), Core, Storage, Connectors, Estimate und die Logik der Bereiche |
| `Resources/` | Tokens, Texte (`*.localizable.json`), Packs (`estimate_pack.json`, `stash_groups.json`), Versionshinweise |
| `Tests/` | Test-Ziele des Pakets |
| `acceptance/` | Rundgänge durch die App mit Beispielwelt |
| `utils/` | Bauen (`build_app.sh`), Tokens und Texte erzeugen, Bauteilbogen |
| `.claude/skills/` | Die Rollen: awa-coder, awa-design, awa-oma, awa-tutor, awa-navi, bauherr, awa-papercuts |
| `dist/` | Gebaute Apps (nicht im Repo) |

## Bauen

`xcodegen`, dann `xcodebuild` oder `bash utils/build_app.sh`. Die genauen Schritte stehen im Skill `awa-coder`.

## Offenes

Steht in den Issues, nicht hier.
