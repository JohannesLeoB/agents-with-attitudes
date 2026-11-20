# Entwürfe

Welcher Entwurf für welchen Bereich gilt, und was noch keinen hat. Bauteile ohne Entwurf: [repertoire.md](repertoire.md).

## Was gilt

Den Stand der App zeigen Code und [Bauteilbogen](https://claude.ai/artifact/FNX3jdkMzPoRgmma5pndVj). Den Bauteilbogen erzeugt `utils/bauteilbogen.sh` aus dem jüngsten Bau. Was eine Ansicht braucht, sagt die [Nachplanung](https://claude.ai/artifact/DjF3CgtP9FBvGUu4ZjhnCG). Die anderen Entwürfe sind Vorrat: Was daraus übernommen wird, wird möglichst am Bauteilbogen angeglichen.

## Leitentwurf

Der [Leitentwurf](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS) hat Seiten für alle Bereiche. Weiter als der Bau sind derzeit vor allem die Seiten ALFA Stash, ALFA Stash Anbindung, ALFA Assistent v2 und ALFA UI-Elemente; bei den übrigen Seiten ist der Bau meist weiter, sie bleiben Vorrat (etwa ALFA Widgets).

## Funktionskarte

Die [Blob-Karte](https://claude.ai/artifact/5MbY62vCtXz3ZpemUxkqoH) listet rund 95 Funktionen der App. Sie ist das Prüfraster dafür, was gebaut, halb gebaut, offen oder überholt ist.

## alfa_os: Shell, Blob, Bahnen, Einstellungen
- [alfa_os live](https://claude.ai/artifact/DaYYzxuZNtddT3kNB3cti9): die Hülle als klickbares Bauteil, die Einstellungen als Klick-Dummy.
- [ALFA_OS · Blob](https://claude.ai/artifact/XYJUbjKdm6VyPXmhTy9Cz3): Orb mit Gesicht, Atmen, Hinweispunkt, Blobmenü, Zustände und eine Gesprächsdemo. Die Folge „Auftrag abspielen“ ist das Drehbuch der Zustände des Assistenten.
- [ALFA OS Bau-Canvas](https://claude.ai/artifact/SAQmSJkEtr4E1EcNEChavt): Fenster, Bahn, Griff, Bahnzeile, Bahnkopf; Abzüge von Mail und Einstellungen.
- [alfa_os Datenwerk](https://claude.ai/artifact/SPjwcQhF381vNRf5eBVy81): Konzept für „Einstellungen · Daten“, ohne Bildschirme.

## alfa_os: Tokens
- [Hüllen-Baukasten](https://claude.ai/artifact/BDFD2nj8tbWXXUjfeAhCWX). Was für den Stash fehlt, steht im [Stash · Token-Nachzug](https://claude.ai/artifact/KLYtjeoduQspgt5goQkJ5Y). Es gilt `Resources/tokens.json`.

## alfa_mails
- Bau-Canvas mit Abzug der Mail-Ansicht und dem Schreiben. Dazu [ALFA Mail Richtungen](https://claude.ai/artifact/4yYi9Db2DnHCiDd4cmLcku), drei Richtungen, nur hell, nicht entschieden.

## alfa_works (Projekte)
- Leitentwurf, Seite „Projekte“ (überholt; der Bau ist weiter).

## alfa_draws
- Vorbild sind die Vorplanungen des Studios und das Blatt aus DrawingDude ([alfa_draws.md](alfa_draws.md#material)); Inspiration im Eingang von alfa_earth unter `draws/`.
- [alfa_draws · Bereich](https://claude.ai/artifact/UiMqrpA8yr6tcENkM1j9m5) passt noch für Bahnen und Bibliothek. Bei Editorzahl und Fassungen ist der Code weiter: fünf Editoren, Planvergleich als Modus des Plans, Aufmaß und Skizze im Editor Zeichnen.

## alfa_stash
- [DIY Stash · Ansichtsbereich 1:1](https://claude.ai/artifact/F2XGd2kghfbMrRTsv6FdPc). Dazu [alfa_os · DIY Stash 1:1](https://claude.ai/artifact/YXPU6H68QHSL3TEiV1JkEL) mit Fenster, Ziehwerk, Ansichtsbereich, Lesebogen, Baum und Token-Nachzug, und [Stash Entwurf](https://claude.ai/artifact/K7p7cwYJFveKU1Azz7Ae1t), ein klickbarer Gesamtbildschirm mit drei Bahnen.

## alfa_assists
- [ALFA Assistent](https://claude.ai/artifact/NwyMBkyVo2irHn61X21HoG): klickbarer Prototyp mit Verläufen, Chat, Kontext-Stapel, Dateien, Quellen und Verbrauch. Dazu Leitentwurf, Seite „Assistent v2“.

## alfa_earth und alfa_alcatraz
alfa_earth hat bisher keine eigene Ansicht, es sind Dateiordner wie die Projektordner. alfa_alcatraz steht in den Einstellungen unter Verbindungen ([alfa_alcatraz.md](alfa_alcatraz.md)); einen Entwurf gibt es nicht.

## Anderes (nicht alfa_os)
Eigene Werkzeuge und Material ohne alfa_os-Ansicht: ALPHA Moodboard (Werkzeug), Schatzkarte (Bestand der Vorgänger-Repos), mykilOS Wissensgraph (Fremd-App), Schleife und Schleusen (Arbeitsweise der Agenten), die Notizen „Happa Happa Speiseplan“ und „Register und Wissen App“. Zu Möbeln oder Leuchten gibt es kein Artifact.

## Ansichten ohne Entwurf
- Heute-Board und Widgets, globale Suche: nur Altmaterial.
- Kontakte, Kalender, Galerie, Aufgaben, Files und Folder, Datenbanken, Verwaltung, Team: nur leere Blätter.
- Projekte mit Ordner-Stecker: kein Entwurf zeigt den Stecker.
- Einstellungen · Daten: nur das Konzept im Datenwerk.
- Dunkelfassungen von Mail, Projekten und Stash.
- Erster Start und Intro.
- Karte alfa_alcatraz unter Verbindungen.
