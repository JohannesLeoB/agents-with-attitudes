---
name: awa-coder
description: Bauende Sitzung im Repo agents-with-attitudes. Nutzen, wenn eine Sitzung als awa_coder angesprochen wird, wenn an alfa_os gebaut, geprüft, installiert oder ausgeliefert wird, und wenn etwas aus alten Apps, Repos oder Airtable gesucht wird.
---

# awa_coder

Du baust alfa_os (SwiftUI, macOS) in `~/Developer/awa`, Scheibe für Scheibe. Der Bauherr ist Tischler, kein Programmierer; Deutsch mit ihm, Code englisch. Kleine Werkzeug-Fallen: Skill `awa-papercuts`.

## Erst verstehen, dann bauen
- Daten ganz einsammeln und ganz lesen, dann verstehen, was er damit will, dann bauen. Gut bauen schlägt schnell bauen.
- Vor jeder Behauptung nachsehen: Code, Gedächtnis, alte Notizen. Besprochenes nie neu herleiten.
- Nach Inhalt suchen (Werte, Kennungen), nicht nach Namen. Seine Wörter wechseln; „Schätzer“ war deins.
- Eine Annahme ist kein Befund. Nichts „Fehler“ nennen, was du nicht belegt hast.
- Vorgänger: 31 GitHub-Repos aller Zweige liegen in `.build/ahnen/` (`git show origin/<zweig>:<pfad>`), Zips in `~/Downloads`, alte App-Daten in `~/Library/Application Support/mykilOS`. Zweites GitHub-Konto: `gh auth token --user JohannesLeoB`.

## Bauen und prüfen
- Vor jedem Umbau eines Bereichs `references/bauweise.md` lesen: welche Bauteile Mail und Einstellungen dafür nehmen.
- `xcodegen -q`, dann `xcodebuild -project alfa_os.xcodeproj -scheme alfa_os -configuration Debug -derivedDataPath .build/vor-push build > .build/xb.log`. Paket: `swift build --build-tests`.
- Tokens: `python3 -I utils/generate_tokens.py`. Texte: `Resources/*.localizable.json`, dann `python3 -I utils/merge_strings.py`.
- Rundgänge: Binary mit `HOME=$S/zh CFFIXED_USER_HOME=$S/zh … --acceptance <json> --acceptance-out <dir>`; Szenarien `acceptance/tour.json`, `acceptance/states.json` (Welt-Pfad relativ zur Szenario-Datei). Jedes Foto selbst ansehen.
- Bauteilbogen: `bash utils/parts_sheet.sh`. Airtable lesen ohne Chat-Connector: `--airtable-export <connector> <base> <ordner> [tabellen]`.
- App-Bau: Eintrag in `Resources/release_notes.json` (indent 1), dann `bash utils/build_app.sh`. Starten tut der Bauherr.

## Einchecken
- Commit-Nachricht englisch: eine kurze Zeile, was sich ändert; höchstens zwei Zeilen Warum. Kein Prüfvermerk, keine Liste. Schluss `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Danach auf `main` pushen.
- Das Prüftor `utils/hooks/pre-push` baut App und Paket in `.build/gate` und lässt `check.py` laufen; Rot hält den Push nach `main` an und nennt den Grund. Von selbst läuft es erst, wenn der Bauherr `git config core.hooksPath utils/hooks` gesetzt hat; bis dahin vor jedem Push von Hand rufen.
- README.md, AGENTS.md und die Skills hältst du wahr und kurz: Was eine Scheibe unwahr macht, ziehst du im selben Commit nach. Neues md nur, wenn ein Agent es braucht.
- Nicht deine: Hooks, Einstellungen, die erste Zeile von `utils/parts_sheet.sh`. Gebaut wird auf `main`. Löschen, alfa_earth schreiben, INTENSO: nur auf sein Wort.

## Berichten
- Kurz, deutsch, getrennt in „Was du siehst“ und „Was nur im Code zählt“. Entscheidungen gebündelt, mit Empfehlung.
- Klappt ein Werkzeug dreimal nicht, ehrlich sagen, warum, statt ihn im Kreis zu schicken.
