# Glossar alfa_os

Die Wörter von alfa_os an einem Ort. Vor einem neuen Namen erst nachsehen, was es schon gibt, und lieber ergänzen. Wie Namen gebildet werden: [BAUWEISE.md](BAUWEISE.md#namen).

Jede Zeile verbindet die Sprache des Bauherrn mit dem Code: **Wort** (wie er es sagt) · **was er meint** · **im Code** (Typ, Modul, Werkzeug; bei den Akteuren „im Repo“; – wenn es keins gibt). Im Gespräch gilt das Wort, im Code und auf Bauaufträgen der Code-Name.

- Hausnummern, gespeicherte Namen, die bleiben: `DIYStash/`, `Stash.store`, der Schlüssel `stash.dataset.current`, `calculation` beim Schätzen, das Präfix im Schlüsselbund, die App-Kennung, der Schlüssel `vehikel` in pack.json, `inlet` in Tabellen und Dateien der Stecker, `carcass` in Draws und beim Schätzen, `plan` im gespeicherten Gespräch, der alte Pack-Name `kueche`, `offer.…` als Titel gespeicherter Stecker, die Datei stand.json im Abgleich-Ordner, die Rohwerte von `ViewMode` (`tabelle`, `kacheln`, `stapel`) und `GroupBy` (`kategorie`, `unterkategorie`, `hersteller`, `gruppe`) sowie die alten Werte von `ProjectStatus` (`offen`, `laufend`, `abgeschlossen`). Im Code stehen sie in `AppIdentity` oder als Rohwert in `CodingKeys`.

## App und Bereiche

| Wort | was er meint | im Code |
|---|---|---|
| alfa_os | die ganze App; zugleich der Bereich mit Hülle, Hub und Einstellungen | `AppIdentity`; `Shell`, `Hub`, `Chrome` |
| alfa_mails | Mail mit mehreren Konten. [Spec](specs/alfa_mails.md) | `Sources/Mail`, `App/Mail` |
| alfa_stash | Bereich der Bauart Stash, erstes Beispiel DIY Stash. [Spec](specs/pack.md) | `Sources/Stash`, `App/Stash` |
| alfa_assists | der Assistent in der App, eigener Bereich im Blobmenü nach Mail; dazu der Blobassistent für schnelle Fragen | `Sources/Assistant`, `App/Assistant` |
| alfa_can_estimate, schätzen | Kosten schätzen: Werkzeug des Assistenten mit eigenem Lernbuch im Speicher der App; Herstellerwissen kommt aus dem kitchenpack. [Spec](specs/alfa_assists.md#schätzen) | `Sources/Estimate`; `EstimateProjectTool` (`estimate_project`) |
| alfa_draws | Vorplanung zum Gewinnen, in fünf Editoren. [Spec](specs/alfa_draws.md) | `Sources/Draws`, `App/Draws`; `DrawsState`, `EditorKind`, `Variant`, `PlanEngine`, `DrawingSetup` |
| alfa_works | Projekte, Aufgaben, Projektordner. Ein Projekt beschreibt den Zustand eines Bündels aus Teilen und ihren Verbindungen; was dazugehört, tragen Stecker bei. [Spec](specs/alfa_works.md) | `Sources/Project`, `App/Projects`; `Project`, `ProjectsState`, `ProjectConnectorPort`, `ProjectFormState` |
| alfa_data, Katalog | Lieferantenkataloge und Artikeldaten; mit Katalog sind hier in der Regel sie gemeint. In der App die Artikeldatenbank | `CatalogPort`, `search_catalog`; Airtable-Artikel `ArticleStore` |
| alfa_sells | Shop, Showroom, eigene Produkte (Idee) | – |
| alfa_team | Team (Idee) | – |
| alfa_anything | Ablage für Material, kein Auftrag | Zweig `alfa_anything` |
| alfa_pluto | iOS-Auskopplung (Idee) | Pakete ohne AppKit; `Package.swift` nennt iOS |
| alfa_earth | Dateiordner von alfa_os, gebildet wie die Projektordner: Eingang, Kassetten, Projekte, Vorlagen, Ausgang, Wissen, Datensätze, Protokoll, Assistent. Standard `~/alfa_earth`, der Ort wird unter Einstellungen › System › Speicherorte gewählt; ob er in einer Cloud liegt, bestimmt der Nutzer. Im Finder sichtbar; eine eigene Ansicht in der App gibt es bisher nicht | `EarthFolderStore`; Lesezeichen `FolderBookmarkStore` |
| alfa_can_inventory | Einlesen aus Fotos: Foto eines Containers, Teile erkennen, Felder füllen, Einträge anlegen; kommt aus einem Pack. [Spec](specs/pack.md) | – (geplant; Codes scannen heute `ScanSheet`) |
| alfa_alcatraz | Schlüssel und Zugänge der App im Schlüsselbund von macOS, die Lizenz und eine Karte dazu unter Verbindungen (Idee). [Spec](specs/alfa_alcatraz.md) | `KeychainPort`, `KeychainStore`, `ConnectorStore` |
| alfa_os als Stecker | die App bietet Datensätze, Kassetten und Packs als MCP-Server an, damit Claude-Werkzeuge damit arbeiten (Idee) | – |

## Dinge in der App

| Wort | was er meint | im Code |
|---|---|---|
| Bereich, Ansichtsbereich, Vollansicht | ein Bereich der App im Fenster, etwa Mail oder DIY Stash; Instanz einer Bauart | Menüpunkt `AreaEntry` in `AreaDirectory`; vom Nutzer angelegt `AreaRecord`, `AreaStore` |
| Bauart | fertige Zusammenstellung aus Bausteinen, etwa Stash; Bereiche sind Instanzen davon. Bereiche des Nutzers stehen hinter der Vorlage ihrer Bauart | Feld `kind` in `Resources/areas.json` |
| Stash | Bauart der Bereiche, die Datensätze zeigen; es gibt mehrere davon | `kind: "stash"` |
| Datensatz, Tabelle | angeschlossene Tabelle, ganze Sammlung in einem Bereich. Die Daten gehören der Quelle hinter seinem Stecker; der Speicher in der App ist in der Regel ihr Cache | `Dataset`, `DatasetShelf` |
| Ordner-Quelle | Quelle eines Datensatzes ohne andere Quelle, von Hand angelegt oder eingelesen: ein Ordner unter alfa_earth › Datensätze mit datensatz.json, Bildern und Anhängen; reine CSV- oder JSON-Listen werden als Artikel gelesen. Änderungen gehen in beide Richtungen sofort durch | `FolderSourceStore`, `DatasetFile`, `DatasetFileEngine` |
| Cache, gespiegelt am, Fingerabdruck | Speicher eines Datensatzes in der App: schnell, offline, wegwerfbar, aus der Quelle neu aufbaubar. Gespiegelt am ist der letzte gemeinsame Stand; bleibt der Fingerabdruck gleich, wird nicht neu geladen | `SyncCheckpoint.lastPull`, `SyncCheckpoint.fingerprint`, `Fingerprint` |
| Datenstrom-Protokoll, Schattenprotokoll | was die Stecker lesen und schreiben, je Monat eine Datei unter alfa_earth › Protokoll; jedes Zurückschreiben trägt die Werte davor mit, damit es rückgängig geht. In den Einstellungen unter System | `DataFlowStore`, `DataFlowEntry`, `DataFlowShadow`, `DataFlowCard` |
| Stapel | Kartenstapel in der mittleren Bahn | `CardStack` |
| Deck | Wechsel unten links, wie die Konten in Mail; sein Kopf trägt die Aktion (Neue Mail, Neuer Artikel, in Draws die Hauptaktion des Editors), daneben steht, was gerade gilt | `Deck`, Kopf `DeckHead` |
| Prüfen, roter Punkt | ein Datensatz hat Einträge zu prüfen oder einen ungesehenen Fehler beim Speichern; der Punkt am Kürzel im Deck geht weg, wenn nichts mehr offen ist oder der Datensatz geöffnet wurde | `DatasetSignal` |
| Artikel, Eintrag, Zeile | eine Zeile einer Tabelle | `Item` |
| Spalte, Angabe | Feld einer Tabelle | Felder von `Item`, weitere in `extraFieldsJSON`; in einer Quelle `SourceColumn`, `SourceRole` |
| Schlagworte | Stichwörter an einem Eintrag oder einer Datei | `tags` |
| Gruppe, Box, Korb, Kategorie, Container | benannte Menge von Zeilen, von Hand oder nach Regel | `Basket`, `MainCategory`; Feld `container` am `Item` |
| Projektbedarf | was ein Projekt aus dem Stash braucht: Zeilen mit Bedarf, reserviert, verbraucht; verweist auf sein Projekt in Projekte | `StockNeeds`, `ProjectReference` |
| Warenkorb | Verweise eines Projekts auf Einträge eines Stash (Datensatz, Position, Menge), ohne eigene Kopie; liegt in den Angaben des Projekts. [Spec](specs/alfa_works.md) | `ProjectFacts.cart`, `CartItem`; `propose_cart_item` |
| smarte Liste | Gruppe nach Regel (Idee) | – |
| Bahn, Spalte im Fenster | Spalte im Fenster: links, Mitte, rechts | `LaneKind` (`leading`, `center`, `trailing`) |
| Hülle | Fensterrahmen mit Blob und Bahnen | `Shell` |
| Fensterrahmen, Knöpfe, Bedienteile | Bauteile der Oberfläche | `Chrome` |
| Baukasten, Tokens | Maße, Farben, Schrift, Bewegung für alle | `Resources/tokens.json` → `Tokens` in `Sources/Design` und `Resources/tokens.css`, erzeugt von `utils/generate_tokens.py` |
| Gangart | Schalter unter Darstellung: verspielt (Kacheln zuerst, volle Bewegung) oder nüchtern (Tabelle zuerst, knappe Bewegung), gilt für die ganze App; Gesten bleiben dieselben; Bewegung reduzieren des Systems wirkt in beiden | `Gait` (`playful`, `sober`), `SettingsState.gait` |
| Insel | Web-Ansicht in der App (Idee) | – |
| Einstellungen, plumbing | alles rein und raus | `Hub` |
| Steckdose | Anschluss, den die App anbietet, noch nicht eingerichtet; unter Verbindungen | `Socket` |
| Stecker, Verbindung; in der App „Integration“ | eingerichteter Anschluss mit Konto, über den Daten rein und raus gehen; die Gruppe heißt in der App „Integrationen“. [Spec](specs/schalttafel.md) | `Connector` |
| Teil, Datenpunkt | Adresse eines Dings in seiner Quelle: Mail, Datei, Aufgabe, Artikel, Termin, Person, Stunde. [Spec](specs/schalttafel.md) | – (soll `Part` heißen) |
| Fact, Zusammentreffen | mindestens zwei Teile mit Rollen (Wer, Was, Wann, Wo, Wofür), wahlweise mit Wert; in der App als Buchung, Posten, Zuständigkeit sichtbar | – (soll `Fact` heißen; die Eigenschaftszeile im Stash heißt `FieldLine`) |
| Verbund; Zusammenstellung, Baugruppe, Case | Sammlung von Facts um einen Anker mit einer Sorte: Projekt, Team, Kosten, Korb, Termin, Angebot, Moodboard, Gespräch. Seine Inhalte kommen aus den Facts; die App zeigt die Sorte | – (soll `Compound` heißen) |
| Datensatz-Stecker | Stecker eines Datensatzes an eine Quelle mit eigenem Stand, etwa eine Airtable-Tabelle; getrennt von der Verbindung, über die er läuft | `DatasetConnectorPort`, `AirtableDatasetAdapter` |
| Ordner-Stecker, Ordnerschema, Wurzelname | Stecker, der einen Ordner mit Projektordnern ans Projekt hängt: liest sie, legt neue an, legt Dateien nach Rolle hinein. Ordnerschema = Wurzelname mit Platzhaltern JJJJ, NNN, Kunde, STR-Nr und Ordnerbaum; beginnt leer, gilt nur für neue Projekte. [Spec](specs/alfa_works.md) | `FolderProjectAdapter`, `FolderBundlePort`, `FolderScheme`, `RootNameParser`, `FolderConnectorState` |
| Anschluss-Rolle | benannter Platz in einem Projekt, den Bereiche ansteuern: Eingang, Infos, Angebote raus, Angebote rein, Fragebogen, Präsentation PDF, CAD, Gewerke, Fotos Mängel; der Stecker ordnet jeder Rolle einen Ort zu | `ProjectRole` |
| Angaben eines Projekts | Phase, Art, Titel, Favorit, Archiv, Notiz; liegen in seiner Quelle, beim Ordner-Stecker in einer kleinen Datei im Projektordner. Ordner ohne sie gehen auch | `ProjectFacts`, `ProjectConnectorPort.write` |
| Phase | Stand eines Projekts in seinem Ablauf, etwa Briefing, Planung, Ausführung, Service; Liste ist Firmenwert. Bisher im Projektformular benutzt | `ProjectFacts.phase`, `ProjectForm.phases` |
| Art | Sorte eines Projekts, etwa Küche oder Licht; Liste ist Firmenwert | `ProjectFacts.kind`, `ProjectForm.kinds` |
| Lead | Projekt vor dem Auftrag, ohne Nummer und Ordnerbaum; Zum Projekt machen gibt ihm beides | `ProjectFacts.lead`, `ProjectStart.lead`, `FolderBundlePort.promote` |
| Nachtrag | eigenes Projekt mit Nummer und Ordner, das weiß, zu welchem Projekt es gehört | `ProjectFacts.supplementTo`, `ProjectStart.supplement` |
| Projektformular | Firmenvorgabe für die Akte: Abschnitte mit Feldern, Phasen, Arten und was angelegt werden kann. Die Ordnung der Projektliste gehört jedem Nutzer selbst | `ProjectForm`, `ProjectFormState`, `Resources/project_form.json` |
| Angebot | Angebot an einen Kunden; liegt in den Rollen Angebote raus und rein, als Entwurf auch in sevDesk | `Offer`, `OfferDraft`, `propose_offer_draft` |
| sevDesk-Belege | Belege in sevDesk, die der Assistent liest | `Receipt`, `ReceiptStore`, `list_receipts` |
| Verknüpfung | gespeicherte Einrichtung Datensatz ↔ Quelle: Verbindung, Basis, Tabelle, Ansicht, Takt | `DatasetLink`; Takt `Cadence`, `CadenceChoice`, `CadenceClock`; Stand `SyncCheckpoint` |
| Abgleich, Abgleich-Plan | Vorschau, was ein Abgleich ändert, vor dem Übernehmen, mit Rückgängig. Die Quelle gibt den Stand vor; nach Airtable schreibt der Abgleich bisher nicht zurück | `SyncPlan`, `SyncPlanEngine`, `SourceSyncStore` |
| was ein Anschluss liefert | Mail, Kalender, Kontakte … | `Capability` |
| Technik eines Anbieters | wie ein Anbieter technisch angesprochen wird | Ordner `Adapter` |
| Schaltkasten, Wandler, Sicherung, Verteiler | je Stecker im Hub, in beide Richtungen: herein umformen, zuordnen, absichern, verteilen; hinaus ins Schema des Ziels übersetzen (Idee) | – |
| Beipackzettel, Quellprofil | gespeicherte Zuordnung einer Quelle, als Daten | `SourceMapping` |
| Kassette | ZIP aus Daten, Bildern und Beipackzettel; ein fremdes ZIP ist eine Kassette ohne Beipackzettel. [Spec](specs/pack.md#kassette) | `SourceEngine` liest ein |
| Zuordnungs-Assistent | führt eine Quelle ohne Beipackzettel Schritt für Schritt in einen neuen Datensatz; jede Zuordnung trägt ihren Sicherheitspunkt, Geratenes bleibt sichtbar | `SourceSetupView` |
| Sicherheitspunkt | Zeichen an einer Zuordnung oder einem Wert: sicher, wahrscheinlich, geraten. [Grundsatz](BAUWEISE.md#grundsätze) | `CertaintyDot` |
| Herkunft | woher ein Wert kommt, wie sicher er ist und mit welchem Spielraum. [Grundsatz](BAUWEISE.md#grundsätze) | `originJSON` am Eintrag, `OriginEngine` |
| Pack, Branchenwissen | austauschbarer Baustein der Bedeutung: Felder, Regeln, Wissen; je Datensatz eingeschaltet. [Spec](specs/pack.md) | `Pack`, `PackInfo`, `PackStore`; Feld `packs` am `Dataset` |
| kitchenpack | mitgeliefertes Branchenwissen für Küchen, etwa Herstellerdaten von Blum und Häfele, und wo man es findet; an Stash-Datensätzen eingeschaltet | Pack `kitchenpack` |
| Prüfen-Regel | Regel eines Packs für Prüfen: ein Ausdruck über Angaben eines Eintrags, gelesen und ausgewertet, nie ausgeführt; eine unlesbare Regel wird genannt | `PackRule`, `PackCheck`, `PackRuleParser`, `PackRuleEngine`, `SidebarFilter.check` |
| Auftrag, Auftragskennung | ausgegebene Anleitung mit Kennung A-JJJJMMTT-XXXX, festgehalten im Bereich, damit eine gelieferte Kassette mit ihrem Auftrag verglichen werden kann | `PackOrder`, `PackOrderStore` |
| fremde KI | eine KI außerhalb von alfa_os, etwa Gemini, die für ein Pack erfasst; wie sie sich dabei verhält, liegt als eigener Teil im Pack | `vehicle` |
| Anleitung für fremde KI | Anleitung eines Packs mit Auftragskennung und auf Wunsch dem Teil für eine bestimmte fremde KI, als Text zum Kopieren | `PackHandoutEngine`, `DatasetShelf.handout`; `create_pack_handout` |
| Vorbelegung, Setup-Pack, Kundensetup | Startwerte und Unterlagen einer Firma: Planvorlagen, CI, Briefpapier, Bilder, Moodboard-Vorlagen als Packs. Für Draws: Materialliste, Schnellbreiten, Küchen-Setup, Musterseite, Dateinamen-Muster. [Spec](specs/pack.md) | `Preset`; für Draws `DrawingSetup`, `DrawingSetupStore`, `Resources/draws_setup.json` |
| Herauslösen, Clippen | Werkzeug des Assistenten: aus einem Dokument Positionen, Texte oder Werte herausnehmen, mit Herkunft. Positionen aus Angeboten gehen ins Lernbuch des Schätzers. [Spec](specs/alfa_assists.md#herauslösen) | `PdfPosition`, `LearningStore.importPdfPositions` |
| Vorlage, Musterseite | Struktur, die die App anlegt, in der App gebaut oder aus einem Beispiel eingelesen. Blatt, Plankopf, Briefpapier, Moodboard-Layout liegen als Musterseite unter dem Inhalt, wie in InDesign. Für Ordner: das Ordnerschema | `Template`; Plan `SheetTemplate`, `TitleField`; Bauteile `SheetPaper`, `TitleBlock` |
| Exportieren, rausschicken, feuern | Daten nach außen geben | im Stash `ItemExportEngine`, `StashExport`; in Draws `PlanExport`; PDF über mehrere Seiten `PagedPDF` |
| Ausgabe, Entnahme, Ausgabeschein | Artikel aus dem Stash nehmen; der Ausgabeschein hält eine Ausgabe mit ihren Zeilen fest und lässt sich zurücknehmen | `Checkout`, `CheckoutLine`, `CheckoutSheet`, `CheckoutsView` |
| Lizenz | signierter Ausweis: wer, welche Firma, welche Bereiche, wie lange; die App prüft die Unterschrift (Idee). [Spec](specs/alfa_alcatraz.md) | – |
| Assistent | der Assistent in der App. Claude ist nur der Anbieter des Modells | `Assistant` |
| Werkzeug | was der Assistent selbst aufrufen kann, englisch Verb und Gegenstand | `ToolPort`, angemeldet in `ToolShelf`; etwa `list_events`, `propose_stock_change` |
| Vorschlag, Bestätigungskarte | was ein Werkzeug propose_… vorlegt: Karte mit Ja, Ändern, Abbrechen; ausgeführt erst nach Ja. Das Versandetikett kauft der Nutzer bisher selbst bei DHL ([Spec](specs/alfa_assists.md#versandetikett)) | `Proposal`, `ProposalPort`, `ProposalAdapter`, `ProposalCard`, `DecisionCard`; Bestand `StockChange` |
| Arbeitsanzeige | zeigt, dass der Assistent gerade ein Werkzeug benutzt: dunkle Pille mit drei Farbtupfen und schimmerndem Text; im Kopf der Mitte Assistent mit Bereit oder Arbeitet | `AgentPill`, `TextShimmer`; `ToolPort.runningKey` |
| Rolle und Werkzeugauswahl | was ein Bereich dem Gespräch mitgibt: eine Zeile Rolle und die Werkzeug-Gruppen, die dort gelten | `AreaBrief`, `ToolKit`, `Pane.brief` |
| Gespräch | eine Unterhaltung mit dem Assistenten, je eine Datei unter alfa_earth › Assistent; anheftbar, nach Zeit geordnet. Wird es lang, fasst das Modell Älteres zusammen | `Conversation`, `ConversationStore`, `ChatState`; `SummaryEngine`, `SummaryStore` |
| Erwähnung | Ding, auf das der Nutzer im Eingabefeld mit @ zeigt oder das er hineinzieht: Projekt, Kunde, Kontakt, Artikel, Mail, Datei, Datensatz, Notiz; bleibt am Gespräch und gibt Rolle und Werkzeugauswahl mit | `Mention`, `AssistantMentions`, `MentionChip` |
| Belege | was der Assistent in einem Gespräch gelesen, vorgeschlagen, benutzt und geschätzt hat, dazu seine Schritte, als Karten rechts. Mit Belege ist hier in der Regel dies gemeint | `Evidence`, `EvidenceEngine`, `EvidenceLane` |
| Dateien einer Antwort | Dateien, die der Assistent für eine Antwort gelesen, geschrieben oder ausgefüllt hat, als Chips unter der Antwort; Antippen zeigt sie rechts, Groß ansehen stellt Chat und Datei nebeneinander | `AnswerFile`, `AnswerFileCard`, `DeskState.spread` |
| Werkbank | Werkzeuge, die in jedem Bereich gelten: Dateien in alfa_earth lesen, schreiben, ändern, auflisten, durchsuchen; dazu Schritte, Skills und Gedächtnis. Hängt an der Freigabe alfa_earth; dort liest, schreibt und ändert der Assistent bis auf Weiteres ohne Rückfrage, außerhalb legt er Änderungen in der Regel als Karte vor. Eine Höchstzahl an Schritten oder eine Zeitgrenze gibt es nicht | `ToolKit.workbench`, `EarthFileStore`; `read_file`, `write_file`, `edit_file`, `list_files`, `grep_files` |
| Schritte | was sich der Assistent für eine Aufgabe in einem Gespräch vornimmt und abhakt; Karte unter Belege. Plan heißt nur der Plan in Draws | `Step`, `StepPort`; `create_steps`, `update_steps` |
| Skill | Anleitung als md-Datei unter alfa_earth › Assistent › Skills; Name und Beschreibung stehen im Systemtext, den Text lädt der Assistent bei Bedarf | `SkillStore`, `load_skill` |
| Gedächtnis | was der Assistent über Gespräche hinweg behält, ein Fakt je Datei; auch die Rückmeldung Hilfreich oder Nicht hilfreich mit Grund | `MemoryStore`; `remember_fact`, `forget_fact`; `Feedback` |
| gesetzte Antwort | Antwort mit Absätzen, Listen und Tabellen; nächste Schritte am Ende als Knöpfe | `ProseEngine`, `ProseColumn` |
| Mailentwurf | Entwurf einer Mail im Postfach, etwa die Anfrage Tischler aus Draws | `MailDraft`, `AppSession.draftMail` |
| Blob, Blobmenü | Knopf mit zwei Augen oben links, das Menü der Bereiche | `Blob`, `BlobMode.menu` |
| Gruppen im Blobmenü | Bereiche nach Art gruppiert; die Gruppen haben bisher keinen sichtbaren Titel, wie bei macOS. Die Linien bleiben vorerst | Gruppen in `Resources/areas.json` |
| Laune des Blobs | was die Augen zeigen: Ruhe, Wach, Hört zu, Arbeitet, Erledigt, Fehler, Hinweis; mit Bewegung reduzieren still | `BlobMood`, `BlobEyes`, `DeskState.telling` |
| umdrehen, Blobassistent | kleiner Assistent im umgedrehten Blob, für schnelle Fragen | `BlobMode.assistant`, `AssistantPanel` |
| Suche über alles | ein Feld über allen Bereichen (⌘K): findet Bereiche, Projekte, Kunden, Kontakte, Artikel, Medien, Mails, Notizen und Einstellungen; Pfeile und Return springen hin | `GlobalSearch`, `GlobalSearchCard`, `GlassSearch` |
| mitnehmen, andocken | wo der Blob sitzt: mitgenommen oder angedockt | `BlobPlacement` |
| Gesicht des Assistenten | Augen oder Orb | `AssistantFace` (`eyes`, `orb`) |
| Orb | Gesicht des Assistenten als Kugel mit Stimmungen | `OrbFace`, `OrbMood` |
| Werkstatt, Werkstatt-Faktor | die Tischlerei, die ein Möbel baut; beim Schätzen mit eigenem Faktor, im Küchen-Setup eine eigene Ebene | `workshop`, `WorkshopFactors`, `SetupLevel.workshop` |
| Lernbuch des Schätzers | was der Schätzer aus Angeboten und Korrekturen gelernt hat; liegt im eigenen Speicher der App | `LearningStore`, `LearningLedgerPort`, `LearningRecord`, `LearningSnapshot` |
| Preisanker | fester Preis, an dem der Schätzer sich ausrichtet; aus Angebots-PDFs oder Startwerten | `AnchorStore`, `PriceAnchorPort`, `PdfAnchorStore`, `SeedAnchors` |
| Preisbelege | worauf sich ein Schätzpreis stützt: die passenden Positionen und Anker | `EvidenceCase`, `PriceEvidenceEngine` |
| Kalibrier-Paar | Anfrage mit Zeichnung und das fertige Angebot; der Schätzer rechnet das eine aus dem anderen und gleicht sich ab (Idee) | – |
| Lagerliste | Bestandsliste aus Airtable, eine andere Quelle als der DIY Stash | `StockPort`, `ListWarehouseTool` (`list_warehouse`) |
| Notiz | kurzer Text des Nutzers, auch vom Assistenten angelegt | `Note`, `NoteStore`, `create_note` |
| Tagebuch-Eintrag | Stolperstelle, die der Assistent festhält | `JournalEntry`, `JournalPort`, `log_friction_point` |
| Medien-Datensatz, Feld-Datei | ein Ordner mit Dateien als Datensatz im Stash; Angaben je Datei liegen in einer Feld-Datei daneben | `MediaRoot`, `MediaFolderState`, `MediaSidecar` |
| Sperre | Sperrbildschirm der App, mit Touch ID | `LockScreen`, `UnlockClient` |
| Neu in diesem Bau | was ein Bau neu bringt, beim ersten Start gezeigt | `ReleaseNoteStore`, `Resources/release_notes.json` |
| Geist | Schrift der App | `font.family.text` in Tokens, `Typeface` |
| Ziehbild | halbdurchsichtige Kachel beim Ziehen, am Landeplatz | `ItemDragImage`, `DrawsDragImage`, Schatten-Token `dragImage` |
| Ziehen, Ablegen | Kachel auf ein Ziel ziehen; Nachbarn rücken nach, Zeilen links nehmen sie an. In Draws schwebt der Korpus über die Leinwand, ein Strich zeigt die Stelle | `DragModel`, `DragStage`, `DropEngine`; in Draws `DrawsDrag` |
| Eigene Reihenfolge | Reihenfolge von Hand, durch Ziehen der Kacheln | `SortOption.custom`, `customRank`, `CustomOrderEngine` |
| Auswahl, Auswahlleiste | mehrere Einträge zugleich gewählt, mit ⌘- oder ⇧-Klick oder vom Assistenten; die Leiste unten trägt, was mit allen geht | `picked` in `InboxState` und `StashState`; `SelectionBar` |
| Buchung, Buchungsgrund | Änderung des Bestands: Zugang, Abgang, Korrektur, Projekt; alter freier Text bleibt lesbar | `StockEntry`, `StockReason`, `StockEngine.adjust` |
| Feder | Bewegung ohne Nachschwingen, Tempo natürlich (verspielt) oder flink (nüchtern) | `motion.spring` in Tokens, `SpringMotion`, `Appearance.spring` |
| Mengen-Schieber | Menge ziehen; ziehen heißt gezählt | `QuantityScrubber`, `RangeSlider`, `StockRange` |
| geschätzt ≈ | Menge ohne Zählung; ≈ steht vor der Menge | `Item.countText` |
| Abzug | Bildschirmfoto mit Maßen | `WindowSnapshot` |
| Erfindungs-Schranke | Adressen und Nummern nur aus Quellen | `Assistant` |
| Powercore | Gliederung der App neben Modulen und Fachbereichen; was es im Code ist, ist offen | – |

## Kreativbereiche

| Wort | was er meint | im Code |
|---|---|---|
| Zeichnen, Aufmaß, Skizze, Atelier, Skizzenbuch | Editor: Foto oder Plan als Unterlage, darauf Maße, Symbole, Linien, Ebenen; Ergebnis ein Aufmaß-Plan (Idee) | `EditorKind.draw` |
| Moodboard | Seiten aus Bild, Material, Text (Idee) | `EditorKind.board` |
| Rendern | Editor in Draws für den Eindruck im Raum (Idee) | `EditorKind.render` |
| Port | Spalte links in den Draws-Editoren: oben Hereingeschickt, unten Weitergeben; später in jedem Bereich gleich (Idee). [Spec](specs/alfa_draws.md#port) | – |
| Portalfläche, Beam me | Fläche, die beim Ziehen erscheint und ein Teil direkt in ein Ziel legt, etwa ins Moodboard (Idee) | – |
| Konfigurator | Möbel aus Zonen, Segmenten und Fächern, Material je Teil, Raum-Quelle | `EditorKind.configurator`, `ConfiguratorCanvas`, `SegmentPanel` |
| Bibliothek, Korpusbibliothek | Korpusse als Bildkacheln links in Konfigurator und Plan, nach Unterschränken, Hochschränken, Oberschränken, Geräten, Abschlüssen; aus dem Küchen-Setup und Stash-Datensätzen mit dem kitchenpack; ziehen setzt ein | `LibraryCabinet`, `CabinetGroup`, `CabinetLibrary`, `PlanEngine.packLibrary`; `PictureTile`, `IsoFigure` |
| Küchen-Setup | Küchenteil des Kundensetups in Draws: Typen, Maße, Fugen, Ebenen | `KitchenSetup` |
| Zone | benannte Zeile einer Variante mit eigener Segment-Kurzschrift, etwa Hochschränke oder Spülenzeile | `Zone` |
| Fach | Einteilung eines Segments: Schubkästen, offenes Regal, Fachböden, Geräteplatz; überdeckt das Typkürzel | `Compartment`, `CompartmentKind`; `SegmentTile` mit `SegmentFill` |
| Korpus, Typ, Teilung, Anschlag | ein Segment als Schrank: Typ aus dem Küchen-Setup mit Breite, Höhe, Tiefe, Teilung der Fronten und Anschlag links oder rechts. Oberschränke hängen über den Unterschränken, Hochschränke reichen über beide. Was am Korpus gesetzt ist, überdeckt den Typ; Zurücksetzen nimmt es weg | `Cabinet`, `CabinetOverride`, `Zone.overrides`, `Split`, `HingeSide`, `CabinetMenu` |
| Fuge | Abstand der Fronten, je Kante und zwischen zwei Fronten; ergibt die echten Frontmaße in Teileliste und Maßkette | `KitchenSetup` (`edge`, `gap`), `FrontLeaf`; `SegmentTile` mit `SegmentLeaf` |
| Ebene, Setup-Ebene | Werte des Küchen-Setups in Schichten Default, Firma, Werkstatt, Nutzer, Projekt, jeder mit Status und Quelle; eine spätere Ebene überdeckt nur, was sie setzt. Nicht freigegebene Werte tragen im Inspektor einen Punkt | `SetupValue`, `SetupLevel`, `SetupLayerEngine`; im Kundensetup `drawing.kitchen.layers`, im Pack `ebenen` in pack.json |
| Höhenkette | Maßkette ab Fertigfußboden links der Ansicht: Sockel, Fronten, Arbeitsplatte, Oberschränke; Fugen ohne Zahl | `Dimensioner.chain` (`fixed`, `joint`), `drawing.chain.height` |
| Material je Teil | Front, Korpus, Sockel, Schubkästen, Griff, Arbeitsplatte, gewählt aus der Materialliste des Kundensetups | `MaterialPart`, `MaterialOption`, `MaterialList` |
| Raum-Quelle | woher der Raum kommt: Kundenfoto als Unterlage, freie Maße B × T × H, kein Raum; Aufmaß folgt | `Room`, `RoomKind`, `RoomChoice` |
| Plan, Plansatz, Blatt | A3-Blatt auf einer Musterseite: Ansicht der Zonen mit Maßketten, rechts Geräte, Zubehör, Materialien, unten Plankopf mit Stempel der Stufe | `EditorKind.plan`, `PlanSheet`, `PlanEngine`, `Sheet`, `SheetExporter`; `PlanFront`, `DimensionChain`, `VariantPanel` |
| Kompilieren | erzeugt aus Konfigurator oder Plan den Plansatz als PDF in die Rolle Präsentation PDF und die Anfrage Tischler als Mailentwurf mit PDF | `PlanExport`, `DrawsState.file`, `AppSession.draftMail` |
| Variante | ein Stand der Planung im Projekt: Buchstabe, Stufe, Zonen, Material, Raum-Quelle; liegt als Datei im Projektordner, ohne Projekt nur für die Sitzung; + legt eine neue an oder klont die aktuelle | `Variant`, `VariantEngine`, Dateien `entwuerfe/<Buchstabe>.json` über `FolderBundlePort` |
| Segment-Kurzschrift | Segmente einer Zeile als Text: Breite in mm plus Typkürzel t Tür, sp Spüle, gs Geschirrspüler, s Auszüge, etwa 600t 600sp 600gs 800 3s | `SegmentParser`, `Segment`, `SegmentKind`; `SegmentTile` |
| Stufe | Stand einer Variante: Vorplanung, Vorabzug, Final; gestempelt im Plankopf | `Stage`; `StageChip` |
| Planvergleich | Modus des Plans: zwei Varianten nebeneinander, geänderte Segmente umrandet | `DrawsState.comparing`, `PlanEngine.changes` |
| ELT | Elektroplanung als Fach im Zeichnen: Symbolsatz, Ebene (Idee) | – |

## Akteure und Ablauf

| Wort | was er meint | im Repo |
|---|---|---|
| Bauherr | Johannes | Typ `johannes` |
| jo, ✌🏻 | Kürzel von Johannes: selbst getippt | – |
| Claus | die Claude-Sitzungen des Bauherrn, mit denen er baut; in der App heißt es Assistent | – |
| awa_angel | bespricht und plant mit dem Bauherrn, liefert Pläne und Specs | Typ `angel`, Skill `awa-angel` |
| awa_coder | baut mit dem Bauherrn auf main, leitet Bauaufträge aus dem Chat ab | Typ `coder`, Skill `awa-coder` |
| awa_design | zeichnet Entwürfe und schlägt Bauteile vor; gebaut wird bei awa_coder | Typ `design`, Skill `awa-design` |
| awa_tutor | erklärt, in der Regel als Seite außerhalb des Repos | Typ `tutor`, Skill `awa-tutor` |
| awa_oma | zieht hinter der bauenden Sitzung die Unterlagen nach und sagt an | Skill `awa-oma`, Zweig `oma` |
| Kran | Claude-Sitzungen in Chrome des Bauherrn, für das, was nur ein Browser kann | – |
| awa_legal | arbeitet Rechtsthemen auf (Idee) | Typ `legal` |
| Haustür | das Issue eines Bereichs | – |
| Entwurf | Design-Artefakt von awa_design. In Draws heißt ein Stand Variante, bei Mail Mailentwurf | – |
| Bogen, Canvas | Entwurf mit dem Zielbild eines Bereichs | – |
| Leitentwurf | Entwurf mit Seiten für alle Bereiche; welche noch gelten, steht in [specs/entwuerfe.md](specs/entwuerfe.md) | – |
| Nachplanung | Entwurf: jede Ansicht der App aus dem Code erfasst, mit den Fragen ans Design | – |
| Kasten | gemeinsame Bauteile im Bogen | – |
| Bauteilbogen | jedes Bauteil aus Chrome in seinen Zuständen und die Ansichten im schlimmsten Fall, aus dem jüngsten Bau | `utils/bauteilbogen.sh`, `PartsSheet` |
| Token-Nachzug | Entwurf: Werte ohne Token, Vorschlag für tokens.json | – |
| Leiter | Ordner in einem Modul: Model, Logic, Port, Adapter, State, Store, Tool; Bauteile in Chrome › Components | `utils/check.py` |
| Scheibe | etwas, das der Bauherr sehen und benutzen kann, bis in die Tiefe gebaut | – |
| Bauauftrag, Schild | Ziel, Wo, Fertig wenn, Nicht | Label `bauauftrag` |
| Spec | was je Bereich geplant und noch nicht gebaut ist | `specs/` |
| Abnahme | die Maschinen-Abnahme: ein Szenario, das die echte App abspielt, Foto je Schritt, Prüfung am Zustand | `AcceptanceScenario`, `abnahmen/`, `utils/abnahme.sh` |
| Richtfest | ein Meilenstein ist erreicht | – |
| Teppich-Probe | die Probe aus [BAUWEISE.md](BAUWEISE.md#grundsätze) | – |
| Baukonto | Konto der Agenten | `bergerjohannesleo-dot` |

## Doppelt oder strittig

| Wörter | Problem | Vorschlag |
|---|---|---|
| Mood | Laune des Blobs (`BlobMood`), Stimmung des Orbs (`OrbMood`) und Farbsatz in `Sources/Design` (`Moods`) | Den Farbsatz umbenennen |
| Lager, Bestand | DIY Stash und Lagerliste aus Airtable | Lager am liebsten für die Lagerliste, DIY Stash bleibt DIY Stash |
| Part | Platte eines Korpus in Draws (`Part`) und das geplante Teil aus Teil · Fact · Verbund | Den Draws-Typ umbenennen, etwa `Panel` |
