# Glossar alfa_os

Ein Ort für alle Wörter. Neu wird nur, was es hier noch nicht gibt; sonst wird ergänzt. Ein Name gilt, wenn er hier steht.
Spalten: **Wort · was es ist · in der App · im Code · Stand** (Idee · im Bau · läuft).
Ideen-Namen stehen nie im Code; die Zeile ist die Brücke. Im Gespräch gilt das Wort, an der Oberfläche „in der App“, auf Bauaufträgen und im Code nur „im Code“.

- „heute“ nennt den Namen, den der Code noch trägt. Bis zum Umbau nennt ein Bauauftrag beide.
- Wie Namen gebildet werden (`alfa_…`, `awa_…`): [BAUWEISE.md](BAUWEISE.md#namen).

## App und Bereiche

| Wort | was es ist | in der App | im Code | Stand |
|---|---|---|---|---|
| alfa_os | die ganze App; zugleich Bereich Hülle, Hub, Einstellungen | „alfa_os“ | `AppIdentity`; Bereich: `Shell`, `Hub`, `Chrome` | läuft |
| alfa_mails | Mail mit mehreren Konten | „Mail“ | `Sources/Mail`, `App/Mail` | läuft · [Spec](specs/alfa_mails.md) |
| alfa_stash | Bereich der Bauart Stash, erstes Beispiel: DIY-Lager | „DIY Stash“ | `Sources/Stash`, `App/Stash` | im Bau |
| alfa_assists | Assistent in der App, eigener Bereich im Blobmenü nach Mail und Seitenpanel für schnelle Fragen | „Assistent“ | `Sources/Assistant`, `App/Assistant` | läuft |
| alfa_can_estimate | Fähigkeit Kosten schätzen | – | `Sources/Estimate` | läuft |
| alfa_draws | Bereich fürs Zeichnen, Aufmessen und Rendern: fünf Editoren Zeichnen (Aufmaß und Skizze), Konfigurator, Plan (mit Planvergleich), Moodboard, Rendern; Rendering über eine Bild-KI | „Draws“ | `Sources/Draws`, `App/Draws`; `DrawsState`, `EditorKind`, `Variant`, `PlanEngine`, `DrawingSetup` | im Bau · [Spec](specs/alfa_draws.md) |
| alfa_works | Projekte, Aufgaben, Projektordner. Ein Projekt ist ein Bündel; Stecker tragen bei, was zu ihm gehört | „Projekte“ | `Sources/Project`, `App/Projects`; `ProjectsState`, `ProjectConnectorPort`, `ProjectFormState` | im Bau · [Spec](specs/alfa_works.md) |
| alfa_data | Lieferantenkataloge und Artikeldaten | – | – | Idee |
| alfa_sells | Shop, Showroom, eigene Produkte | – | – | Idee |
| alfa_team | Team | – | – | Idee |
| alfa_anything | Ablage für Material, kein Auftrag | – | Zweig `alfa_anything` | läuft |
| alfa_pluto | iOS-Auskopplung | – | Pakete ohne AppKit; `Package.swift` nennt iOS | Idee |
| alfa_earth | Dateiordner für die Dateien von alfa_os, gebildet wie die Projektordner: Eingang, Kassetten, Projekte, Vorlagen, Ausgang, Wissen, Datensätze, Protokoll. Im Finder sichtbar; keine eigene Ansicht | – | Räume in `EarthFolderStore`; Lesezeichen für Ordner über `FolderBookmarkStore` | läuft · [Spec](specs/alfa_earth.md) |
| alfa_can_inventory | Fähigkeit Einlesen aus Fotos: Foto eines Containers, Teile erkennen, Felder füllen, Einträge anlegen. Kommt aus einem Pack | – | – | Idee · [Spec](specs/pack.md) |
| alfa_alcatraz | eine Datei `.lic`: Schlüssel, Zugänge und Lizenz; die App legt sie in ihren Bereich im Schlüsselbund von macOS. Keine eigene Ansicht, kein eigener Tresor | – | `KeychainPort`, `KeychainStore` | läuft (Schlüsselbund), Idee (Karte) · [Spec](specs/alfa_alcatraz.md) |
| alfa_os als Stecker | die App bietet ihre Datensätze, Kassetten und Packs als MCP-Server an, damit Claude-Werkzeuge mit ihnen arbeiten | – | – | Idee |

## Dinge in der App

| Wort | was es ist | in der App | im Code | Stand |
|---|---|---|---|---|
| Stash, Tabelle | angeschlossene Tabelle | „DIY Stash“ | `Dataset` | im Bau |
| Bauart | fertige Zusammenstellung aus Bausteinen, etwa „Stash“; Bereiche sind Instanzen davon. Bereiche, die der Nutzer anlegt, stehen hinter der Vorlage ihrer Bauart | Titel des Bereichs im Blobmenü | Feld `kind` in `Resources/apps.json`; Bereiche des Nutzers `AreaRecord`, `AreaStore` | läuft |
| Datensatz | ganze Sammlung in einem Bereich. Die Quelle hinter seinem Stecker ist die Wahrheit, der Speicher in der App ist Cache | Name im Stapel | `Dataset`, `DatasetShelf` | läuft |
| Ordner-Quelle | Quelle eines von Hand angelegten Datensatzes: ein Ordner unter alfa_earth › Datensätze mit „datensatz.json“ (alle Tabellen), Bildern und Anhängen; liegen dort nur CSV- oder JSON-Listen, werden sie als Artikel gelesen. Änderungen in der App werden zurückgeschrieben, Änderungen im Ordner sofort übernommen | Quelle „Ordner“ und „Neu aufbauen“ in der Datensatz-Karte | `FolderSourceStore`, `DatasetFile`, `DatasetFileEngine`, `DatasetShelf+Folder` | läuft |
| Cache, gespiegelt am, Fingerabdruck | Speicher eines Datensatzes in der App: schnell, offline, wegwerfbar, aus der Quelle neu aufbaubar. „Gespiegelt am“ ist der letzte Stand, an dem Cache und Quelle übereinstimmten; bleibt der Fingerabdruck der Quelle gleich, wird sie nicht neu geladen | „gespiegelt am …“, „Fingerabdruck“, „Neu aufbauen“ | `SyncStand.lastPull`, `SyncStand.fingerprint`, `Fingerprint` | läuft |
| Datenstrom-Protokoll, Schattenprotokoll | was die Stecker lesen und schreiben, je Monat eine Datei `Protokoll/datenstrom-JJJJ-MM.jsonl` in alfa_earth: Zeit, Stecker, Aktion, gelesen, geschrieben, Fehler, Dauer, Ding. Jedes Zurückschreiben trägt die Werte davor mit, damit es sich rückgängig machen lässt | Einstellungen › System › „Datenströme“ | `DataFlowStore`, `DataFlowEntry`, `DataFlowShadow`, `DataFlowCard` | läuft |
| Stapel | Wechsel unten links, wie die Konten in Mail; der Kopf ist die Aktion („Neue Mail“, „Neuer Artikel“, in Draws die Hauptaktion des Editors), daneben steht, was gerade gilt | – | `CardDeck`, Kopf `DeckHead` in `Sources/Chrome` | läuft |
| Prüfen, roter Punkt | ein Datensatz hat Einträge zu prüfen oder einen ungesehenen Fehler beim Speichern; der Punkt steht am Kürzel im Stapel und geht weg, wenn nichts mehr zu prüfen ist oder der Datensatz geöffnet wurde | roter Punkt, „… zu prüfen“ | `DatasetSignal` | läuft |
| Artikel, Eintrag, Zeile | eine Zeile einer Tabelle | „Artikel“ | `Item` | läuft |
| Spalte, Angabe | Feld einer Tabelle | Spaltenname | Felder von `Item`, weitere in `extraFieldsJSON`; in einer Quelle `SourceColumn` mit `SourceRole` | läuft |
| Gruppe, Box, Korb, Kategorie, Container, Projekt, Zusammenstellung | benannte Menge von Zeilen | „Korb“, „Kategorie“, „Container“, „Projekte“ | `Basket`, `MainCategory`, `Project`; Feld `container` am `Item`; ein Projekt im Stash verweist über `Project.reference` (`ProjectReference`) auf sein Projekt in Projekte | läuft |
| Warenkorb | Liste von Verweisen eines Projekts auf Einträge eines Stash (Datensatz, Position, Menge), ohne eigene Kopie der Daten; liegt in den Angaben des Projekts | „Warenkorb“ | `ProjectFacts.cart`, `CartItem`; `propose_cart_item` | im Bau · [Spec](specs/alfa_works.md) |
| smarte Liste | Gruppe nach Regel | – | – | Idee |
| Bahn, Spalte im Fenster | Spalte im Fenster | Bahntitel, etwa „Bestand“, „Detail“ | `LaneKind` (`leading`, `center`, `trailing`) | läuft |
| Ansichtsbereich, Vollansicht | ein Bereich im Fenster | Bereichsname, etwa „Mail“ | `Area`, Menüpunkt `AppEntry` | läuft |
| Hülle | Fensterrahmen mit Blob und Bahnen | – | `Shell` | läuft |
| Fensterrahmen, Knöpfe, Bedienteile | Bauteile der Oberfläche | – | `Chrome` | läuft |
| Baukasten, Tokens | Maße, Farben, Schrift, Bewegung für alle | – | `Resources/tokens.json` → `Tokens`, `Resources/tokens.css` | läuft |
| Gangart | ein Schalter in den Einstellungen unter „Darstellung“: verspielt oder nüchtern, gilt für die ganze App | „Gangart“: „Verspielt“, „Nüchtern“ | `Gait` (`playful`, `sober`) in `Sources/Core`, `SettingsState.gait` | im Bau · [Spec](specs/gangart.md) |
| Insel | Web-Ansicht in der App | – | – | Idee |
| Einstellungen, plumbing | alles rein und raus | „Einstellungen“ | `Hub` | läuft |
| Steckdose | Anschluss, noch nicht eingerichtet | „Verbindungen“ | `Offer` | läuft |
| Stecker, der steckt; Verbindung | eingerichteter Anschluss mit Konto | „Verbindungen“ | `Inlet` | läuft |
| Datensatz-Stecker | Anschluss eines Datensatzes an eine Quelle mit eigenem Stand, etwa eine Airtable-Tabelle; getrennt von der Verbindung, über die er läuft | „Neuer Datensatz aus Airtable …“ | `DatasetSourcePort`, `AirtableDatasetAdapter` | läuft |
| Ordner-Stecker (Ordnerschema, Wurzelname) | Stecker, der einen Ordner mit Projektordnern ans Projekt hängt: liest sie, legt neue an und legt Dateien nach Rolle hinein. Ordnerschema = Wurzelname mit den Platzhaltern JJJJ, NNN, Kunde, STR-Nr und der Ordnerbaum darunter; es beginnt leer und gilt nur für neue Projekte | „Projektordner“, „Ordnerschema“, „Anschlüsse“ unter Einstellungen › Projekte | `FolderProjectAdapter`, `FolderBundlePort`, `FolderScheme`, `RootNameParser`, `FolderConnectorState` | läuft · [Spec](specs/alfa_works.md) |
| Anschluss-Rolle | benannter Platz in einem Projekt, den Bereiche ansteuern: Eingang, Infos, Angebote raus, Angebote rein, Fragebogen, Präsentation PDF, CAD, Gewerke, Fotos Mängel; der Stecker ordnet jeder Rolle einen Ort zu | „Anschlüsse“ | `ProjectRole` | läuft |
| Angaben eines Projekts (Phase, Art, Titel, Favorit, Archiv, Notiz) | was zu einem Projekt neben seinen Daten gehört. Die Angaben liegen in seiner Quelle, beim Ordner-Stecker in einer kleinen Datei im Projektordner (Name als Einstellung des Steckers, anfangs „projekt.json“); Ordner ohne sie gehen auch | Kopf und Formular der Akte | `ProjectFacts`, `ProjectConnectorPort.write` | läuft · [Spec](specs/alfa_works.md) |
| Phase | Stand eines Projekts in seinem Ablauf, etwa Briefing, Vorplanungsangebot, Planung, Bestellung, Ausführung, Abschluss, Service. Die Liste ist Firmenwert | „Phase“ | `ProjectFacts.phase`, `ProjectForm.phases` | läuft |
| Art | Sorte eines Projekts, etwa Küche oder Licht. Die Liste ist Firmenwert | „Art“ | `ProjectFacts.kind`, `ProjectForm.kinds` | läuft |
| Lead | Projekt vor dem Auftrag: ohne Nummer und Ordnerbaum, im Ordner für Leads (Einstellung des Ordner-Steckers). „Zum Projekt machen“ gibt ihm Nummer und Baum | „Leads“, „Neuer Lead“, „Zum Projekt machen“ | `ProjectFacts.lead`, `ProjectStart.lead`, `FolderBundlePort.promote` | läuft |
| Nachtrag | eigenes Projekt mit Nummer und Ordner, das sich merkt, zu welchem Projekt es gehört | „Nachtrag anlegen“, „Nachtrag zu“ | `ProjectFacts.supplementTo`, `ProjectStart.supplement` | läuft |
| Projektformular | Firmenvorgabe für die Akte: Abschnitte mit Feldern, die an- und ausgeschaltet werden, dazu Phasen, Arten und was angelegt werden kann. Die Ordnung der Projektliste gehört nicht dazu, sie ist der eigene Zustand jedes Nutzers | Einstellungen › Projekte › „Projektformular“ | `ProjectForm`, `ProjectFormState`, Vorbelegung `Resources/project_form.json` | läuft |
| Verknüpfung | gespeicherte Einrichtung Datensatz ↔ Quelle: Verbindung, Basis, Tabelle, Ansicht, Takt; der Stand des letzten Abgleichs liegt daneben | Quelle und Takt in der Datensatz-Karte unter Einstellungen › Bereiche | `DatasetLink`; Takt `Cadence`, `CadenceChoice`, `CadenceClock` in `Sources/Core`, wie bei den Verbindungen; Stand `SyncStand` | läuft |
| Abgleich, Abgleich-Plan | Vorschau, was ein Abgleich ändert (neu, geändert, entfernt), vor dem Übernehmen; Rückgängig möglich. Die Quelle führt; nach Airtable wird nichts zurückgeschrieben | „Abgleich mit … …“ im Datensatz-Menü des Stash | `SyncPlan`, `SyncPlanEngine`, `SourceSyncStore` | läuft |
| was ein Anschluss liefert | Mail, Kalender, Kontakte … | – | `Capability` | läuft |
| Technik eines Anbieters | – | – | Ordner `Adapter` | läuft |
| Schaltkasten, Wandler, Sicherung, Verteiler | Zuordnung Quelle → Rolle | – | `Mapping` | Idee |
| Beipackzettel, Quellprofil | gespeicherte Zuordnung einer Quelle, als Daten | – | `SourceMapping` | läuft |
| Kassette | ZIP aus Daten, Bildern und Beipackzettel | – | `SourceEngine` liest ein | läuft (Einlesen) · [Spec](specs/kassette.md) |
| Zuordnungs-Assistent | führt eine Quelle ohne Beipackzettel Schritt für Schritt in einen neuen Datensatz und schreibt den Beipackzettel | „Neuer Datensatz aus Quelle“ | `SourceSetupView` | läuft · [Spec](specs/kassette.md) |
| Sicherheitspunkt | Zeichen an einer Zuordnung oder einem Wert: sicher, wahrscheinlich, geraten; am Wert aus einer Quelle: unverändert = sicher, hier geändert = wahrscheinlich | Punkt | `CertaintyDot` in `Sources/Chrome` | läuft · [Spec](specs/herkunft.md) |
| Herkunft | woher ein Wert kommt, wie sicher er ist und mit welchem Spielraum | – | `originJSON` am Eintrag, `OriginEngine` | läuft · [Spec](specs/herkunft.md) |
| Stecker-Fragebogen | feste Fragen an die Haus-KI eines Anbieters vor jedem neuen Stecker oder Pack | – | – | Idee · [Spec](specs/stecker_fragebogen.md) |
| Pack, Branchenwissen | austauschbarer Baustein der Bedeutung: Felder, Regeln, Wissen; je Datensatz eingeschaltet | „Pack“ | `Pack`, `PackInfo`, `PackStore`; Feld `packs` am `Dataset` | läuft · [Spec](specs/pack.md) |
| Prüfen-Regel | Regel eines Packs für „Prüfen“: ein Ausdruck über Angaben eines Eintrags, wird gelesen und ausgewertet, nie ausgeführt; eine unlesbare Regel wird genannt, nicht ausgewertet | Gruppe „Prüfen“ in der linken Bahn | `PackRule`, `PackCheck`, `PackRuleParser`, `PackRuleEngine`, `SidebarFilter.check` | läuft · [Spec](specs/pack.md) |
| Auftrag, Auftragskennung | eine ausgegebene Anleitung mit Kennung `A-JJJJMMTT-XXXX`, festgehalten im Ordner Auftraege des Bereichs, damit eine gelieferte Kassette mit ihrem Auftrag verglichen werden kann | „Auftrag A-…“ | `PackOrder`, `PackOrderStore` | läuft · [Spec](specs/pack.md) |
| Anleitung für fremde KI | Anleitung eines Packs, ergänzt um Auftragskennung und auf Wunsch das Vehikel eines Werkzeugs, als Text zum Kopieren | „Anleitung für fremde KI“ | `PackHandoutEngine`, `DatasetShelf.handout`; Werkzeug `create_pack_handout` des Assistenten | läuft · [Spec](specs/pack.md) |
| Vehikel | wie sich ein bestimmtes Werkzeug beim Erfassen verhalten hat; austauschbarer Teil eines Packs, getrennt von Daten und allgemeinen Regeln | Werkzeug, etwa „gemini“ | Eintrag `vehikel` in pack.json, Datei `vehikel/<werkzeug>.md` im Pack | läuft · [Spec](specs/pack.md) |
| Vorbelegung, Setup-Pack, Kundensetup | Startwerte und Unterlagen einer Firma: Planvorlagen, CI, Briefpapier, Bilder, Moodboard-Vorlagen als Packs; der Assistent macht sie aus Seeds zur Kassette. Für Draws: Materialliste, Schnellbreiten, Küchen-Pack, Musterseite, Dateinamen-Muster | – | `Preset`; für Draws `DrawingSetup`, `DrawingSetupStore`, Beispiel `Resources/draws_setup.json` | im Bau · [Spec](specs/pack.md) |
| Herauslösen, Clippen | aus einem Dokument Positionen, Texte oder Werte herausnehmen und weiterverwenden, mit Herkunft; Textbausteine in beide Richtungen | – | – | Idee · [Spec](specs/herausloesen.md) |
| Vorlage, Musterseite | Blatt, Plankopf, Briefpapier, Moodboard-Layout als Musterseite unter dem Entwurf, wie in InDesign; kommt als Pack aus dem Kundensetup. Für Ordner: das Ordnerschema. Die Musterseite eines Plans ist Daten: Blattgröße, Ränder, Spalte, Maßstäbe, Strichstärken, Schriftgrößen, Logo-Platz, Plankopf-Felder | „Vorlage“, „Musterseite“ | `Template`; Plan: `SheetTemplate`, Felder `TitleField`; Bauteile `SheetPaper`, `TitleBlock` | im Bau · [Spec](specs/alfa_draws.md) |
| rausschicken, feuern, Entnahme | Ausgabe | „Exportieren“ | `Export`; im Stash `ItemExportEngine`, `StashExport`; PDF über mehrere Seiten `PagedPDF` in `Sources/Core` | läuft |
| Lizenz | signierter Ausweis: wer, welche Firma, welche Bereiche, wie lange. Offen lesbar, die App prüft die Unterschrift | – | – | Idee · [Spec](specs/alfa_alcatraz.md) |
| Assistent, Claus | – | „Assistent“ | `Assistant` | läuft |
| Werkzeug des Assistenten | was der Assistent selbst aufrufen kann, englisch Verb und Gegenstand, etwa `list_events`, `propose_stock_change` | Zeile in seinem Verlauf, etwa „Kalender gelesen“ | `ToolPort`, angemeldet in `ToolShelf` | läuft |
| Vorschlag, Bestätigungskarte | was ein Werkzeug `propose_…` vorlegt: eine Karte mit Ja, Ändern, Abbrechen; ausgeführt wird erst nach Ja. Das Versandetikett hat statt Ja einen Link, kaufen tut der Nutzer selbst | Karte im Gespräch und unter Belege | `Proposal`, `ProposalPort`, `ProposalAdapter`, Ansichten `ProposalCard`, `DecisionCard`; Bestand: `StockChange` | läuft |
| Arbeitsanzeige | zeigt, dass der Assistent gerade ein Werkzeug benutzt: dunkle Pille mit drei Farbtupfen und schimmernder Text wie „Schätzt …“; im Kopf der Mitte „Claude“ mit „Bereit“ oder „Arbeitet …“ | – | Bauteile `AgentPill`, `TextShimmer`; `ToolPort.runningKey` | läuft |
| Rolle und Werkzeugauswahl | was ein Bereich dem Gespräch mitgibt: eine Zeile Rolle und die Werkzeug-Gruppen, die dort gelten; ohne sie gilt der allgemeine Assistent mit allen Werkzeugen | – | `AreaBrief`, `ToolKit`, `Pane.brief` | läuft |
| Gespräch | eine Unterhaltung mit dem Assistenten, je eine Datei in alfa_earth unter Assistent, mit ihren Schritten; anheftbar, nach Zeit geordnet: Angeheftet, Heute, Gestern, Früher; die Zeile zeigt klein, worauf es sich bezieht. Wird es lang, fasst das Modell Älteres zusammen, statt es abzuschneiden | „Gespräch“ | `Conversation`, `ConversationStore`, `ChatState`; Zusammenfassung `SummaryEngine`, `SummaryStore` | läuft |
| Erwähnung | Ding, auf das der Nutzer im Eingabefeld mit @ zeigt oder das er hineinzieht: Projekt, Kunde, Kontakt, Artikel, Mail, Datei, Datensatz, Notiz. Aus einem Bereich gestartet liegt dessen Ding zuerst im Feld. Erwähnungen bleiben am Gespräch und geben Rolle und Werkzeugauswahl mit; ältere Gespräche mit „Für wen“ werden so gelesen | Chip im Eingabefeld, „@“ | `Mention`, `AssistantMentions`, Bauteil `MentionChip` | läuft |
| Belege | was der Assistent in einem Gespräch gelesen, vorgeschlagen, benutzt und geschätzt hat, dazu seine Schritte, als Stapel rechts | „Belege“ | `Evidence`, `EvidenceEngine`, `EvidenceLane` | läuft |
| Dateien einer Antwort | Dateien, die der Assistent für eine Antwort gelesen, geschrieben oder ausgefüllt hat, als Chips unter der Antwort. Antippen zeigt die Datei rechts statt der Belege; „Groß ansehen“ stellt Chat links und Datei rechts nebeneinander; gelesene Zeilen sind als Quelle markiert; „In Projekte öffnen“, wenn das Gespräch ein Projekt erwähnt | „Bereit · 3 Dateien“, „Groß ansehen“ | `AnswerFile`, `AnswerFileCard`, `DeskState.spread` | läuft |
| Werkbank | Werkzeuge, die in jedem Bereich gelten: Dateien in alfa_earth lesen, schreiben, ändern, auflisten, durchsuchen, ohne Karte; dazu Schritte, Skills und Gedächtnis. Hängt an der Freigabe „alfa_earth“, ebenso jedes andere Werkzeug, das aus alfa_earth liest | Freigabe „alfa_earth“ | `ToolKit.workbench`, `EarthFileStore`; `read_file`, `write_file`, `edit_file`, `list_files`, `grep_files` | läuft |
| Schritte | was sich der Assistent für eine Aufgabe in einem Gespräch vornimmt und abhakt; im Code Plan | Karte „Schritte“ unter Belege | `PlanStep`, `PlanPort`; `create_plan`, `update_plan` | läuft |
| Skill | Anleitung als md-Datei in alfa_earth unter Assistent/Skills, mit `name` und `description` im Kopf; Name und Beschreibung stehen im Systemtext, den Text lädt der Assistent bei Bedarf | – | `SkillStore`, `load_skill` | läuft |
| Gedächtnis | was der Assistent über Gespräche hinweg behält: ein Fakt je Datei in alfa_earth unter Assistent/Gedächtnis, Index MEMORY.md im Systemtext. Auch die Rückmeldung unter einer Antwort landet hier: Hilfreich oder Nicht hilfreich mit Grund (Zu lang, Ungenau, Falsche Datei) | „Danke, gemerkt.“ | `MemoryStore`; `remember_fact`, `forget_fact`; `Feedback` | läuft |
| gesetzte Antwort | Antwort mit Absätzen, Listen und Tabellen; nächste Schritte am Ende als Knöpfe | – | `ProseEngine`, `ProseColumn` | läuft |
| Blob, Blobmenü | Knopf mit zwei Augen oben links | – | `Blob` (Menü-Zustand) | läuft |
| Laune des Blobs | was die Augen zeigen: Ruhe (zu, die Pille atmet), Wach (folgen der Maus), Hört zu, Arbeitet (mit dem Verb des Werkzeugs), Erledigt (lachen, kleiner Hüpfer), Fehler (sinken, Signalpunkt, Kopfschütteln), Hinweis (Punkt oben rechts, Blick dorthin); mit „Bewegung reduzieren“ still | – | `BlobMood`, `BlobEyes`, `DeskState.telling` | läuft |
| umdrehen, Blobassistent | – | – | `Blob` (Assistenten-Zustand), Ansicht `AssistantPanel` | läuft |
| Suche über alles | ein Feld über allen Bereichen: findet Bereiche, Projekte, Kunden, Kontakte, Artikel, Medien, Mails, Notizen und Einstellungen in dem, was die App schon hat; Pfeile und Return springen hin | „Überall suchen“ (⌘K, Menü „Gehe zu“, Suchfeld im Blobmenü) | `GlobalSearch`, Ansicht `GlobalSearchCard`, Bauteil `GlassSearch` | läuft |
| mitnehmen, andocken | – | – | `BlobPlacement` | läuft |
| Avatar mit den zwei Punkten | – | – | `AssistantFace` | läuft |
| schätzen, Schätzmodus | Fähigkeit aus einem Pack | – | Rolle und `Tool` für den `Assistant`, `EstimateTool` | läuft |
| Werkstatt, Werkstatt-Faktor | Tischlerei, die ein Möbel baut; beim Schätzen trägt sie einen eigenen Faktor | – | `workshop`, `WorkshopFactors` in `Sources/Estimate` | läuft |
| Geist | Schrift der App | – | `font.family.text` in Tokens, `Typeface` in `Sources/Chrome` | läuft |
| Ziehbild | halbdurchsichtige Kachel beim Ziehen, am Landeplatz | – | `dragImage` (heute `ghost…`, `dragGhost` in Tokens) | läuft |
| Ziehen, Ablegen | Kachel auf Ziel ziehen; in den Kacheln schwebt sie im Fenster, Nachbarn rücken nach, Zeilen links nehmen sie an. In Draws schwebt der Korpus über die Leinwand, ein Strich zeigt die Stelle | „… gelegt · Rückgängig“, „… entfernt · Rückgängig“ | `DragModel`, `DragStage`, `DropEngine`; in Draws `DrawsDrag` | läuft |
| Eigene Reihenfolge | Reihenfolge von Hand, durch Ziehen der Kacheln | „Eigene Reihenfolge“ | `SortOption.custom`, `customRank`, `CustomOrderEngine` | läuft |
| Auswahl, Auswahlleiste | mehrere Einträge zugleich gewählt, mit ⌘- oder ⇧-Klick oder vom Assistenten; die Leiste unten trägt, was mit allen zugleich geht | „… ausgewählt“, „Abwählen“ | `picked` in `InboxState` und `AppState`; Bauteil `SelectionBar` | läuft |
| Buchung, Buchungsgrund | Änderung des Bestands; der Grund ist eine feste Wahl, alter freier Text bleibt lesbar | „Zugang“, „Abgang“, „Korrektur“, „Projekt“ | `StockEntry`, `StockReason`, `StockEngine.adjust` | läuft |
| Feder | Bewegung ohne Nachschwingen: Antwortzeit und Dämpfung 1, Tempo natürlich (verspielt) oder flink (nüchtern) | – | `motion.spring` in Tokens, `SpringMotion`, `DragTempo` | läuft |
| Mengen-Schieber | Menge ziehen; ziehen heißt gezählt | – | `QuantityScrubber`, `StockRangeSlider`, `StockRange` | läuft |
| geschätzt ≈ | Menge ohne Zählung; steht in Tabelle, Kacheln und Stapel des Stash vor der Menge | „≈“ | `Item.countText` | läuft |
| Abzug | Bildschirmfoto mit Maßen | „Abzug sichern …“ | `WindowSnapshot` | läuft |
| Erfindungs-Schranke | Adressen und Nummern nur aus Quellen | – | `Assistant` | läuft |

## Kreativbereiche

| Wort | was es ist | in der App | im Code | Stand |
|---|---|---|---|---|
| Zeichnen, Aufmaß, Skizze, Atelier | ein Editor: Foto oder Plan als Unterlage, darauf Maße, Symbole, Linien, Ebenen; Ergebnis ein Aufmaß-Plan | „Zeichnen“ | `EditorKind.draw` | Idee |
| Moodboard | Seiten aus Bild, Material, Text | – | `board` | Idee |
| Konfigurator | Möbel aus Zonen, Segmenten und Fächern, Material je Teil, Raum-Quelle | „Konfigurator“ | `EditorKind.configurator`, `ConfiguratorCanvas`, `SegmentPanel` | im Bau |
| Bibliothek, Korpusbibliothek | Korpusse als Bildkacheln links in Konfigurator und Plan, gruppiert nach Unterschränken, Hochschränken, Oberschränken, Geräten, Abschlüssen; aus dem Küchen-Pack des Kundensetups und Stash-Datensätzen mit dem Pack „kueche“; ziehen setzt ein | „Unterschränke“, „Geräte“, „Korpus suchen“ | `LibraryCabinet`, `CabinetGroup`, `PlanEngine.packLibrary`, `CabinetLibrary`; Bauteile `PictureTile`, `IsoFigure` | im Bau |
| Zone | benannte Zeile einer Variante mit eigener Segment-Kurzschrift, etwa „Hochschränke“, „Spülenzeile“ | „Zone 1“ (Auswahl rechts), „Zone“ (Leinwand) | `Zone` | im Bau |
| Fach | Einteilung eines Segments: Schubkästen („2 × Schub“), offenes Regal, Fachböden, Geräteplatz; überdeckt das Typkürzel der Kurzschrift | „Fächer“ | `Compartment`, `CompartmentKind`; Bauteil `SegmentTile` mit `SegmentFill` | im Bau |
| Korpus, Typ, Teilung, Anschlag | ein Segment als Schrank: Typ aus dem Küchen-Pack (Unterschrank, Oberschrank, Hochschrank …) mit Breite, Höhe und Tiefe, Teilung der Fronten (Tür, Türpaar, Glas, 1 Schub + Tür, Schübe) und Anschlag links oder rechts. Oberschränke hängen über den Unterschränken, Hochschränke reichen über beide. Was am Korpus gesetzt ist, überdeckt den Typ; eine Teilung ersetzt die Fächer; „Zurücksetzen“ nimmt beides weg | „Typ“, „Teilung“, „Anschlag“, Kontextmenü am Korpus | `CabinetOverride`, `Zone.overrides`, `Split`, `HingeSide`, `CabinetMenu` | im Bau |
| Fuge | Abstand der Fronten aus dem Küchen-Pack, je Kante und zwischen zwei Fronten; ergibt die echten Frontmaße in Teileliste und Maßkette | „Fuge je Kante“, „Fuge zwischen Fronten“ | `KitchenPack.FrontPack` (`edge`, `gap`), `FrontLeaf`; Bauteil `SegmentTile` mit `SegmentLeaf` | im Bau |
| Ebene, Setup-Ebene | Werte des Küchen-Packs in Schichten Default, Firma, Werkstatt, Nutzer, Projekt, jeder mit Status (freigegeben, vorgeschlagen, offen) und Quelle; eine spätere Ebene überdeckt nur, was sie setzt. Nicht freigegebene Werte tragen im Inspektor einen Punkt | Abschnitt „Küchen-Pack“ im Inspektor | `SetupValue`, `SetupLevel`, `SetupLayerEngine`; im Kundensetup `drawing.kitchen.layers`, im installierten Pack der Eintrag `ebenen` in pack.json | im Bau |
| Höhenkette | Maßkette ab Fertigfußboden (OKFF) links der Ansicht: Sockel, Fronten, Arbeitsplatte, Oberschränke; Fugen bleiben ohne Zahl | – | `Dimensioner.chain` (`fixed`, `joint`), Kundensetup `drawing.chain.height` | im Bau |
| Material je Teil | Front, Korpus, Sockel (analog zu Front), Schubkästen, Griff, Arbeitsplatte, gewählt aus der Materialliste des Kundensetups | „Material“ | `MaterialPart`, `MaterialOption`, `MaterialList` | im Bau |
| Raum-Quelle | woher der Raum kommt: Kundenfoto als Unterlage, Freie Maße B × T × H, kein Raum; Aufmaß folgt | „Raum-Quelle“ | `Room`, `RoomKind`, `RoomChoice` | im Bau |
| Plan, Plansatz | A3-Blatt auf einer Musterseite: Ansicht der Zonen mit Maßketten, rechts Geräte, Zubehör, Materialien, unten Plankopf mit Stempel der Stufe | „Plan“, „Plansatz als PDF“ | `EditorKind.plan`, `PlanSheet`, `PlanEngine`; Bauteile `PlanFront`, `DimensionChain`, `VariantPanel` | im Bau |
| Kompilieren | Ausgabe aus Konfigurator oder Plan: Plansatz als PDF in den Projektordner (Rolle Präsentation PDF), Anfrage Tischler als Mail-Entwurf mit PDF | „Kompilieren“ | `PlanExport`, `DrawsState.file`, `AppSession.draftMail` | im Bau |
| Variante | ein Stand des Entwurfs im Projekt: Buchstabe, Stufe, Zonen, Material, Raum-Quelle; liegt als Datei im Projektordner unter `entwuerfe/`, ohne Projekt nur für die Sitzung; „+“ legt eine neue an oder klont die aktuelle | „Variante A“, Schalter „A B +“ | `Variant`, `VariantEngine`, Dateien `entwuerfe/<Buchstabe>.json` über `FolderBundlePort.read`/`write` | im Bau |
| Segment-Kurzschrift | Segmente einer Zeile als Text: Breite in mm plus Typkürzel t Tür, sp Spüle, gs Geschirrspüler, s Auszüge; ohne Kürzel glatt; eine nachgestellte Zahl mit s wie „3s“ gibt dem Segment davor drei Auszüge | „Segmente“, etwa „600t 600sp 600gs 800 3s“ | `SegmentParser`, `Segment`, `SegmentKind`; Bauteil `SegmentTile` | im Bau |
| Stufe | Stand einer Variante: Vorplanung, Vorabzug, Final; gewählt an der Variante, gestempelt im Plankopf | „Stufe“ | `Stage`; Bauteil `StageChip` | im Bau |
| Draws, Blätter | Ansichten auf Blätter setzen | – | `sheets`, DrawingDude | Idee |
| Planvergleich | Modus des Plans, kein eigener Editor: zwei Varianten nebeneinander, geänderte Segmente umrandet | „Planvergleich“ | `DrawsState.comparing`, `PlanEngine.changes` | im Bau |
| ELT | Elektroplanung als Fach | – | `disciplines/electrical` | Idee |

## Akteure und Ablauf

| Wort | was es ist | im Repo | Stand |
|---|---|---|---|
| Bauherr | Johannes | Typ `johannes` | läuft |
| jo, ✌🏻 | Kürzel von Johannes: selbst getippt | – | läuft |
| awa_angel | plant mit dem Bauherrn, baut nicht | Typ `angel`, Skill `awa-angel` | läuft |
| awa_coder | baut, plant nicht | Typ `coder`, Skill `awa-coder` | läuft |
| awa_design | zeichnet Bögen | Typ `design`, Skill `awa-design` | läuft |
| awa_tutor | erklärt, schreibt nicht ins Repo | Typ `tutor`, Skill `awa-tutor` | läuft |
| awa_oma | räumt hinter der bauenden Sitzung auf: README, Glossar, Bauweise, Specs, Skills, `.build/festgestellt.md`, Ansagen; baut nicht | Skill `awa-oma`, eigene Arbeitskopie auf Zweig `oma` | läuft |
| Kran | Claude-Sitzungen in Chrome des Bauherrn, für das, was nur ein Browser kann; was er liefert, ist Material | Issue „Chrome-Sitzung: …“, Lieferung nach `~/alfa_earth/Eingang/<thema>/` | läuft |
| awa_legal | arbeitet Rechtsthemen auf | Typ `legal` | Idee |
| Haustür | das Issue eines Bereichs | Bereichs-Issue | läuft |
| Bogen | Zielbild eines Bereichs | Design-Artefakt | läuft |
| Kasten | gemeinsame Bauteile im Bogen | Design-Artefakt | läuft |
| Bauteilbogen | jedes Bauteil aus `Sources/Chrome` in seinen Zuständen und die Ansichten im schlimmsten Fall, aus dem jüngsten Bau | `utils/bauteilbogen.sh`, Seite `PartsSheet` in der App | läuft |
| Token-Nachzug | Werte ohne Token, Vorschlag für `tokens.json` | Design-Artefakt | im Bau |
| Leiter | Gliederung Model, Logic, Port/Adapter, State, Components, Actions | – | läuft |
| Scheibe | ein Bauauftrag, bis in die Tiefe | Issue oder lokaler Zweig | läuft |
| Bauauftrag, Schild | Ziel, Wo, Fertig wenn, Nicht | Issue, Label `bauauftrag` | läuft |
| Spec | ein Vorhaben, beschrieben als das, was gelten soll | `specs/` | im Bau |
| Richtfest | Abnahme eines Meilensteins | Meilenstein schließen | läuft |
| Teppich-Probe | Ergäbe der Code für eine Teppich- und Seifenfirma Sinn? | – | läuft |
| Baukonto | Konto der Agenten | `bergerjohannesleo-dot` | läuft |

## Doppelt oder strittig

| Wörter | Problem | Vorschlag |
|---|---|---|
| Gespeicherte Namen (`DIYStash/`, `DIYStash.store`, `Stash.store`, Schlüssel `stash.dataset.current`, `calculation` für Migration und Schlüssel von `Estimate`, Präfix im Schlüsselbund, App-Kennung) | weichen vom Glossar ab | bleiben, sind Hausnummern; Code nennt sie an genau einer Stelle, `AppIdentity` |
| `Offer` | Steckdose im Hub und Angebot an Kunden in `Sources/Assistant/Model/DriveEntry.swift` | Kundenangebot umbenennen |
| Katalog | Lieferantenkatalog (alfa_data) und Gruppe mit Cover (Entwurf Galerie) | „Katalog“ nur für Lieferantenkataloge; das Cover gehört zur Gruppe |
| Phasen | Phasen eines Projekts (Projektformular) und „Phasen“ beim Abgleich mit ClickUp | „Phasen“ nur fürs Projektformular; beim ClickUp-Abgleich ein eigenes Wort, sobald klar ist, ob ClickUp Phasen liefert |
| alfa_os | App, Bereich, Projektname | App: alfa_os; Bereich: „Hülle“ |
| Musterseite | Vorlage unter einem Entwurf und die Seite aller Bauteile (`PartsSheet`) | „Musterseite“ nur für die Vorlage; die Seite aller Bauteile heißt Bauteilbogen |
