![agents with attitudes – tiny agents. big opinions.](.github/header_agents@2x.png)

# awa – agents with attitudes

## Bauweise

- Eine App für viele Firmen. Das Studio ist der erste Anwender, nicht der einzige.
- Drei Schichten: Maschine (Code, für alle gleich) · Einstellungen (je Firma) · Pack (Branchenwissen, austauschbar).
- Stash (im Code: `Dataset`) = angeschlossene Tabelle. Tabellen rein, Tabellenarbeiten, Tabellen raus.
- Im Hub hat jeder Stecker einen Schaltkasten, in beide Richtungen: herein umformen, zuordnen, absichern, verteilen; hinaus in das Schema des Ziels übersetzen. Vorbelegungen machen den Anfang.
- Eine Bedeutung braucht nur der Bereich, der mit einer Spalte rechnet oder handelt.
- Gruppe = benannte Menge von Zeilen, von Hand oder nach Regel. Box, Kategorie, Korb, Projekt sind Gruppen.
- Vorlage = Struktur, die die App nach außen anlegt (Ordnerbaum, Aufgabenliste, Dokument). Sie ist Einstellung und lässt sich in der App bauen oder aus einem bestehenden Beispiel einlesen.
- Der Wert entsteht darüber: Assistent und Arbeitsbereiche verbinden mehrere Tabellen zu Angebot, Projekt, Auskunft.
- Probe: Ergäbe dieses Stück Code für eine Firma mit Teppichen und Seifen Sinn? Wenn nein: Pack oder Einstellungen.

## Wörterbuch

Im Gespräch gilt die linke Spalte. Auf Bauaufträgen und im Code gilt nur die rechte.

| Johannes sagt | Auf der Baustelle |
|---|---|
| Stash | `Dataset` |
| Artikel, Eintrag, Zeile | `Record` |
| Spalte (in einer Tabelle), Angabe | `Field` |
| Spalte (im Fenster), Bahn | `Lane` (`leading`, `center`, `trailing`) |
| Ansichtsbereich, Vollansicht | `Area` (sein Menüpunkt: `AppEntry`) |
| Stecker, Steckdose | `Adapter` |
| Schaltkasten, Wandler, Sicherung, Verteiler | `Mapping` |
| Vorbelegung, Setup-Pack | `Preset` |
| Box, Container, Korb, Kategorie, Zusammenstellung | `Group` |
| rausschicken, feuern, Entnahme | `Export` |
| Schema, Ordnerbaum, Vorlage | `Template` |
| Einstellungen, plumbing | `Hub` |
| Branchenwissen, Spezialwissen | `Pack` |
| Claus, Assistent | `Assistant` |
| Blob, Blobmenü | `Blob` (Menü-Zustand) |
| umdrehen, Blobassistent | `Blob` (Assistenten-Zustand), Ansicht `AssistantPanel` |
| mitnehmen, andocken | `BlobPlacement` |
| Avatar mit den zwei Punkten | `AssistantFace` |
| Schild, Bauauftrag | Issue in fünf Zeilen: Titel, Ziel, Wo, Fertig wenn, Nicht |

## alfa_os

shell, global UI Design, alfa_assists

preview, wip → [ALFA OS Interface CHEF 3010 MAIL/EINSTELLUNGEN](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS) · [ALFA OS Interface CHEF 2910 Editoren Branch (ETAPPE II)](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS)

→ [#13 awa_design, ui](https://github.com/JohannesLeoB/agents-with-attitudes/issues/13)

→ [#16 alfa_os](https://github.com/JohannesLeoB/agents-with-attitudes/issues/16)

## alfa_mails

full onboard multi account mail client, built in ai alfa_assists

preview, wip → [ALFA Mail, in CHEF 3010](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS)

→ [#17 alfa_mails](https://github.com/JohannesLeoB/agents-with-attitudes/issues/17)

## alfa_works

all things work, projects, projectmanagement, projectfolders, tasks, assignments, tickets, fully integrated Connectors to e.g. Slack, ClickUp, Asana, Monday.com, file

preview, wip → [ALFA Projekte, in CHEF 2910](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS)

## alfa_draws

kreativbereich, design-tools in ansichtsbereichen mit verschiedenen funktionsbereichen

editoren, configuratoren, moodboard, skizzen, aufmaß in fotos, pläne zeichnen, pdf ausgaben, renderings

preview, wip → [ALFA Draws, Atelier, Aufmass, Moodboard, Konfigurator, Planvergleich, in CHEF 3010](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS)

→ [#11 awa_draws](https://github.com/JohannesLeoB/agents-with-attitudes/issues/11)

## alfa_stash

→ [#18 alfa_stash](https://github.com/JohannesLeoB/agents-with-attitudes/issues/18)

## alfa_data

## alfa_sells

## alfa_team

## alfa_plans

## alfa_assists

preview, wip → [ALFA Assistent v2, in CHEF 2910](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS)

→ [#19 alfa_assists](https://github.com/JohannesLeoB/agents-with-attitudes/issues/19)

## alfa_anything

Zweig `alfa_anything`: Ablage von Johannes zum Herantragen von eigenem Material. Was dort liegt, ist Material, kein Auftrag.

skills: awa_asks – asks agents for concepts, reports, plans, evaluation, and strategies

→ [#12 awa_asks](https://github.com/JohannesLeoB/agents-with-attitudes/issues/12)
