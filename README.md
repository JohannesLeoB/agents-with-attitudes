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
- Bildschirme: Die App läuft im Fenster und im Vollbild, auf Displays mit und ohne Kerbe, in jeder Skalierung, auf einem oder mehreren Bildschirmen. Abgenommen wird auf einem MacBook Pro 14 Zoll mit Kerbe unter macOS 27, bei 1512 × 982 und bei 1800 × 1169, und an zwei externen 27-Zoll-Displays.
- Maße des Systems (Menüleiste, Titelleiste, Kerbe, sichere Bereiche) liest die App zur Laufzeit vom System. Sie stehen nicht als feste Zahl in Tokens oder Code.
- Vor Arbeiten an Fenstern, Eingabefeldern und Funktionen des Systems wird Apples Dokumentation zur Zielversion gelesen.

## Namen

Die Vorsilbe sagt, wovon die Rede ist: `alfa_` ist die App, `awa_` sind die Akteure. Bei `alfa_` entscheidet das zweite Wort, was ein Name ist; nur `can` und `knows` sind dafür reserviert.

| Name | Was es ist | Beispiel |
|---|---|---|
| `alfa_can_…` | Fähigkeit, die mehr als ein Bereich braucht oder deren Wissen aus einem Pack kommt | `alfa_can_estimate` |
| `alfa_knows_…` | Wissen eines Packs. Vorgesehen, noch nicht vergeben. | |
| `alfa_…` mit jedem anderen zweiten Wort | Bereich der App | `alfa_mails`, `alfa_draws` |
| `awa_…` | Akteur: eine Claude-Sitzung mit fester Rolle | `awa_coder`, `awa_angel` |

- Ein drittes Wort engt ein und wechselt nie die Sorte: `alfa_draws_cad` ist der Teil CAD im Bereich `alfa_draws`.
- Höchstens drei Wörter.
- Eine Tätigkeit, die kein Bereich ist, ist immer ein `alfa_can_…`, auch Finden.
- Ein Name gilt, wenn er in diesem README steht.
- Diese Namen sind Etiketten für Bereiche, Akteure, Issues und Labels. Im Code kommen sie nicht vor. Dort heißen Module und Typen englisch, ohne Vorsilbe, nach dem, was sie tun; die Zeile „Code“ je Bereich führt vom Etikett zum Ordner.

## Wörterbuch

Drei Spalten, ein Ding je Zeile. Im Gespräch gilt die linke. An der Oberfläche steht die mittlere. Auf Bauaufträgen und im Code gilt nur die rechte: Typen, Ordner und Tests tragen dieses Wort und kein zweites.

| Johannes sagt | In der App steht | Im Code |
|---|---|---|
| Stash | „DIY Stash“ | `Dataset` (heute `Stash…`) |
| Artikel, Eintrag, Zeile | „Artikel“ | `Record` (im Stash heute `Item`) |
| Spalte (in einer Tabelle), Angabe | Name der Spalte | `Field` |
| Spalte (im Fenster), Bahn | Titel der Bahn, etwa „Bestand“, „Detail“ | `Lane` (`leading`, `center`, `trailing`) |
| Ansichtsbereich, Vollansicht | Name des Bereichs, etwa „Mail“ | `Area` (sein Menüpunkt: `AppEntry`) |
| Steckdose | Eintrag unter „Verbindungen“, noch nicht eingerichtet | `Offer` |
| Stecker, der steckt; Verbindung | Eintrag unter „Verbindungen“, mit Konto | `Inlet` |
| was ein Anschluss liefert | Mail, Kalender, Kontakte … | `Capability` |
| Technik eines Anbieters | – | Ordner `Adapter` |
| Schaltkasten, Wandler, Sicherung, Verteiler | – | `Mapping` (noch nicht gebaut) |
| Vorbelegung, Setup-Pack | – | `Preset` |
| Box, Container, Korb, Kategorie, Zusammenstellung | „Korb“, „Kategorie“, „Container“, „Projekte“ | `Group` (heute `Basket`, `MainCategory`, `Project`) |
| rausschicken, feuern, Entnahme | „Exportieren“ | `Export` |
| Schema, Ordnerbaum, Vorlage | „Vorlage“ | `Template` |
| Einstellungen, plumbing | „Einstellungen“ | `Hub` |
| Fensterrahmen, Knöpfe, Bedienteile | – | `Chrome` |
| Branchenwissen, Spezialwissen | – | `Pack` (noch nicht gebaut) |
| Claus, Assistent | „Assistent“ | `Assistant` |
| Blob, Blobmenü | – | `Blob` (Menü-Zustand) |
| umdrehen, Blobassistent | – | `Blob` (Assistenten-Zustand), Ansicht `AssistantPanel` |
| mitnehmen, andocken | – | `BlobPlacement` |
| Avatar mit den zwei Punkten | – | `AssistantFace` |
| schätzen, Schätzmodus | – | Fähigkeit aus einem `Pack`: Rolle und `Tool` für den `Assistant` |
| smarte Liste | – | `Group` nach Regel |
| Schild, Bauauftrag | – | Issue in fünf Zeilen: Titel, Ziel, Wo, Fertig wenn, Nicht |
| jo, ✌🏻 | – | Kürzel von Johannes: selbst getippt |

- „heute“ nennt den Namen, den der Code noch trägt. Bis zum Umbau nennt ein Bauauftrag beide.
- Wo Oberfläche und Code verschieden heißen, steht am definierenden Typ eine Kommentarzeile mit dem Wort der Oberfläche, etwa `/// In der App: „Stash“.` Nur dort.
- `Offer` heißt in `Sources/Integrations/Google` auch das Angebot an einen Kunden. Das ist ein zweites Ding unter demselben Wort und noch nicht bereinigt.

## Zusammenspiel

Am Bau zwei Rollen. awa_angel plant mit dem Bauherrn und baut nicht. awa_coder baut und plant nicht. Sie reden nicht miteinander, sie legen sich Dinge an feste Stellen.

Keine Rolle arbeitet allein: Der Bauherr führt alle Sitzungen. Passt ein Wunsch technisch gerade nicht (falsche Reihenfolge, Doppelarbeit, zwei Änderungen stoßen zusammen), sagt die Rolle es ihm zuerst und nennt die Reihenfolge, die trägt.

| Richtung | Was | Wo | Form |
|---|---|---|---|
| awa_angel → awa_coder | freigegebener Bauauftrag | Issue, Label `bauauftrag` | Ziel, Wo, Fertig wenn, Nicht |
| awa_coder → awa_angel | Ergebnis | Pull Request | Was sich ändert, Geprüft, Nicht geprüft, Nicht |
| awa_coder → awa_angel | Auffälliges außerhalb des Auftrags | ein Kommentar am Bereichs-Issue | „Befund“, nur Feststellungen |
| Bauherr | Freigabe | Merge im Browser | |

Vier Akteure: `awa_angel`, `awa_coder`, `awa_design`, `awa_tutor`. Der Name ist zugleich Sitzungsname und Label.

- `awa_design` zeichnet, merkt an und schlägt neue Bauteile vor. `awa_tutor` erklärt dem Bauherrn und schreibt nichts ins Repo.
- Das Label mit dem Namen zeigt, bei wem ein Issue liegt. Ist er fertig, kommt es ab oder wandert zum Nächsten.
- Eine kleine Rückfrage in einem Issue ist ein Kästchen mit Namen, etwa `- [ ] awa_coder …`. Wer angesprochen ist, hakt ab.

- awa_coder liest drei Dinge: den Bauauftrag, dieses README, das Issue seines Bereichs.
- awa_coder baut nicht, was ihm auffällt. Er meldet es als Befund.
- awa_angel arbeitet Befunde in das Bereichs-Issue ein. Der Stand steht nur dort.
- Gestaltung: Angleichen und Wiederverwenden in Worten, mit Bildschirmfoto der Stelle. Neues als einzelnes Bauteil mit seinen Zuständen, zuerst in `Sources/Chrome` und `Resources/tokens.json` angemeldet, dann benutzt.

## alfa_os

Code: `App/Shell`, `App/Settings`, `Sources/Shell`, `Sources/Hub`, `Sources/Chrome`, `Sources/Design`, `Sources/Core`, `Sources/Storage`, `Sources/Integrations`.

shell, global UI Design, alfa_assists

preview, wip → [ALFA OS Interface CHEF 3010 MAIL/EINSTELLUNGEN](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS) · [ALFA OS Interface CHEF 2910 Editoren Branch (ETAPPE II)](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS)

→ [#13 awa_design, ui](https://github.com/JohannesLeoB/agents-with-attitudes/issues/13)

→ [#16 alfa_os](https://github.com/JohannesLeoB/agents-with-attitudes/issues/16)

## alfa_mails

Code: `App/Mail`, `Sources/Mail`.

full onboard multi account mail client, built in ai alfa_assists

preview, wip → [ALFA Mail, in CHEF 3010](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS)

→ [#17 alfa_mails](https://github.com/JohannesLeoB/agents-with-attitudes/issues/17)

## alfa_works

all things work, projects, projectmanagement, projectfolders, tasks, assignments, tickets, fully integrated Connectors to e.g. Slack, ClickUp, Asana, Monday.com, file

preview, wip → [ALFA Projekte, in CHEF 2910](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS)

→ [#25 alfa_works](https://github.com/JohannesLeoB/agents-with-attitudes/issues/25)

## alfa_draws

kreativbereich, design-tools in ansichtsbereichen mit verschiedenen funktionsbereichen

editoren, configuratoren, moodboard, skizzen, aufmaß in fotos, pläne zeichnen, pdf ausgaben, renderings

preview, wip → [ALFA Draws, Atelier, Aufmass, Moodboard, Konfigurator, Planvergleich, in CHEF 3010](https://claude.ai/artifact/HuNih9jEs69R4hgy9gf5jS)

→ [#11 alfa_draws](https://github.com/JohannesLeoB/agents-with-attitudes/issues/11)

## alfa_stash

Code: `App/Stash`, `Sources/Stash`.

→ [#18 alfa_stash](https://github.com/JohannesLeoB/agents-with-attitudes/issues/18)

## alfa_data

## alfa_sells

## alfa_team

## alfa_plans

## alfa_assists

Code: `Sources/Assistant`. `alfa_can_estimate`: `Sources/Calculation`.

preview, wip → [ALFA Assistent v2, in CHEF 2910](https://claude.ai/artifact/MVsYAxFkR5cUjtpMwgYsWS)

→ [#19 alfa_assists](https://github.com/JohannesLeoB/agents-with-attitudes/issues/19)

→ [#22 alfa_can_estimate](https://github.com/JohannesLeoB/agents-with-attitudes/issues/22)

## alfa_anything

Zweig `alfa_anything`: Ablage von Johannes zum Herantragen von eigenem Material. Was dort liegt, ist Material, kein Auftrag. Im Ordner `fundus` liegen ältere Stände als Fundstelle: `alfa-os-stash`, `DIYStash`, `stash-design`, `stash-db`.

skills: awa_asks – asks agents for concepts, reports, plans, evaluation, and strategies

→ [#12 awa_asks](https://github.com/JohannesLeoB/agents-with-attitudes/issues/12)
