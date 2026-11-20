# Entwürfe

Welcher Entwurf für welchen Bereich gilt, was noch keinen hat und was noch kein Bauteil ist.

## Was gilt

Den Stand der App zeigen Code und [Bauteilbogen](https://claude.ai/artifact/FNX3jdkMzPoRgmma5pndVj), erzeugt aus dem jüngsten Bau. Was eine Ansicht braucht, sagt die [Nachplanung](https://claude.ai/artifact/DjF3CgtP9FBvGUu4ZjhnCG). Die anderen Entwürfe sind Vorrat: Was daraus übernommen wird, wird möglichst am Bauteilbogen angeglichen.

Der [Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) hat Seiten für alle Bereiche. Weiter als der Bau sind derzeit vor allem die Seiten ALFA Stash, ALFA Stash Anbindung, ALFA Assistent v2 und ALFA UI-Elemente; bei den übrigen ist der Bau meist weiter, sie bleiben Vorrat.

Die [Blob-Karte](https://claude.ai/artifact/5MbY62vCtXz3ZpemUxkqoH) listet rund 95 Funktionen der App; sie ist das Prüfraster dafür, was gebaut, halb gebaut, offen oder überholt ist.

## Je Bereich

- **alfa_os:** [alfa_os live](https://claude.ai/artifact/DaYYzxuZNtddT3kNB3cti9) (Hülle als klickbares Bauteil, Einstellungen als Klick-Dummy); [ALFA_OS · Blob](https://claude.ai/artifact/XYJUbjKdm6VyPXmhTy9Cz3) (Orb, Blobmenü, Zustände; die Folge „Auftrag abspielen“ ist das Drehbuch der Zustände des Assistenten); [ALFA OS Bau-Canvas](https://claude.ai/artifact/SAQmSJkEtr4E1EcNEChavt) (Fenster, Bahn, Griff, Bahnzeile, Bahnkopf, Abzüge von Mail und Einstellungen); [alfa_os Datenwerk](https://claude.ai/artifact/SPjwcQhF381vNRf5eBVy81) (Konzept für „Einstellungen · Daten“).
- **Tokens:** [Hüllen-Baukasten](https://claude.ai/artifact/BDFD2nj8tbWXXUjfeAhCWX) und [Stash · Token-Nachzug](https://claude.ai/artifact/KLYtjeoduQspgt5goQkJ5Y). Es gilt `Resources/tokens.json`.
- **alfa_mails:** Bau-Canvas mit Abzug der Mail-Ansicht und dem Schreiben; [ALFA Mail Richtungen](https://claude.ai/artifact/4yYi9Db2DnHCiDd4cmLcku), drei Richtungen, nur hell, nicht entschieden.
- **alfa_works:** Leitentwurf, Seite „Projekte“, überholt; der Bau ist weiter. Projekte mit Ordner-Stecker und als Verbund mehrerer Stecker hat noch kein Entwurf.
- **alfa_draws:** Vorbild sind die Vorplanungen des Studios und das Blatt aus DrawingDude ([alfa_draws.md](alfa_draws.md#material)). [alfa_draws · Bereich](https://claude.ai/artifact/UiMqrpA8yr6tcENkM1j9m5) passt noch für Bahnen und Bibliothek; bei Editoren ist der Code weiter.
- **alfa_stash:** [DIY Stash · Ansichtsbereich 1:1](https://claude.ai/artifact/F2XGd2kghfbMrRTsv6FdPc); [alfa_os · DIY Stash 1:1](https://claude.ai/artifact/YXPU6H68QHSL3TEiV1JkEL) mit Fenster, Ziehwerk, Ansichtsbereich, Lesebogen, Baum und Token-Nachzug; [Stash Entwurf](https://claude.ai/artifact/K7p7cwYJFveKU1Azz7Ae1t), ein klickbarer Gesamtbildschirm mit drei Bahnen.
- **alfa_assists:** [ALFA Assistent](https://claude.ai/artifact/NwyMBkyVo2irHn61X21HoG), klickbarer Prototyp mit Verläufen, Chat, Kontext-Stapel, Dateien, Quellen und Verbrauch; dazu Leitentwurf, Seite „Assistent v2“.
- **Heute und Widgets:** Leitentwurf, Seite ALFA Widgets, und das Startbrett [Idee 08 Widgets frei ziehen](https://claude.ai/artifact/FbUCoTjfJhjCmjHSVdDqk9); Plan unter `~/alfa_earth/Eingang/widgets/`.

## Ansichten ohne Entwurf

- Globale Suche: gebaut, ohne Entwurf.
- Kontakte, Kalender, Galerie, Aufgaben, Files und Folder, Datenbanken, Verwaltung, Team: nur leere Blätter.
- Einstellungen · Daten: nur das Konzept im Datenwerk.
- Dunkelfassungen von Mail, Projekten und Stash.
- Erster Start und Intro.
- Karte alfa_alcatraz unter Verbindungen ([alfa_alcatraz.md](alfa_alcatraz.md)); alfa_earth hat keine eigene Ansicht.

## Noch kein Bauteil

Gebaut, aber nur in einer Ansicht, noch nicht in `Sources/Chrome` angemeldet. Design gleicht an, der Bau meldet das Teil an und benutzt es dort, wo es passt.

- Einstellungs-Karten für Bereich, Datensatz und Pack (`AreaCard`, `DatasetCard`, `PackCard`).
- Quellprofil-Blatt: Spalte, Sicherheitspunkt, Rolle (`SourceProfileEditor`).
- Auswahl-Blatt für eine Quelle mit Verbindung, Basis, Tabelle, Takt (`AirtablePickSheet`).
- Abgleich-Blatt (`SyncSheet`).
- Gruppe „Prüfen“ in der linken Bahn.
- Karte „Anleitung für fremde KI“ im Assistenten.
- Projekte: Projektkarte, Detail mit Ordnerbaum, Blatt „Neues Projekt“, Karten Projektordner, Ordnerschema und Anschlüsse (`ProjectFolderCard`, `FolderSchemeCard`, `FolderRolesCard`).

## Anderes (nicht alfa_os)

Eigene Werkzeuge und Material ohne alfa_os-Ansicht: ALPHA Moodboard (Werkzeug), Schatzkarte (Bestand der Vorgänger-Repos), mykilOS Wissensgraph (Fremd-App), Schleife und Schleusen (Arbeitsweise der Agenten), die Notizen „Happa Happa Speiseplan“ und „Register und Wissen App“.
