# Glossary

Owner words whose code name or UI word is not obvious. In conversation the owner word counts; in code and build goals the code name. "planned" marks a name a goal in specs/ introduces.

| Owner word | Code name | UI word (de) |
|---|---|---|
| alfa_os | `AppIdentity`; modules `Shell`, `Hub`, `Chrome` | alfa_os |
| alfa_mails | `Sources/Mail`, `App/Mail` | Mail |
| alfa_stash, Stash | `Sources/Stash`; area kind `stash` in `Resources/areas.json` | DIY Stash |
| alfa_assists, Assistent | `Sources/Assistant` | Assistent |
| alfa_can_estimate, schätzen | `Sources/Estimate`, `estimate_project` | — |
| alfa_draws | `Sources/Draws`, `EditorKind` | Draws |
| alfa_works, Projekte | `Sources/Project`, `App/Projects` | Projekte |
| alfa_data, Katalog | `CatalogPort`, `search_catalog`, `ArticleStore` | Artikeldatenbank |
| alfa_earth | `EarthFolderStore` | — |
| alfa_alcatraz | `KeychainStore`, `KeychainPort` | — |
| alfa_can_inventory | — | — |
| alfa_pluto (iOS spin-off) | — | — |
| alfa_sells, alfa_team | — | — |
| alfa_anything | branch `alfa_anything` | — |
| Bauart | `kind` in `Resources/areas.json` | — |
| Bereich, Ansichtsbereich | `AreaEntry`, `AreaRecord` | Bereich |
| Bahn, Spalte | `LaneKind` | — |
| Hülle | `Shell` | — |
| Baukasten, Tokens | `Resources/tokens.json` → `Tokens` | — |
| Geist (the font) | `typography.family.text`, `Typeface` | — |
| Feder | `motion.spring`, `Appearance.spring` | — |
| Gangart | `Gait` (`playful`, `sober`) | Gangart: Verspielt, Nüchtern |
| Einstellungen, Schalttafel, plumbing | `Hub`, `App/Settings` | Einstellungen |
| Stecker, Verbindung | `Connector` | Integration, Integrationen |
| Steckdose | `Socket` | — |
| Teil, Datenpunkt | (planned) `Part` | — |
| Fact, Zusammentreffen | (planned) `Fact` | — |
| Verbund, Zusammenstellung | (planned) `Compound` | — |
| Datensatz, Tabelle | `Dataset`, `DatasetShelf` | Datensatz |
| Ordner-Quelle | `FolderSourceStore` | Quelle |
| Cache, gespiegelt am | `SyncCheckpoint.lastPull` | Speicher in der App |
| Datenstrom-Protokoll | `DataFlowStore` | Datenströme |
| Stapel (middle lane) | `ViewMode.stacks` | Stapel |
| Kartenstapel (right lane) | `CardStack` | — |
| Deck | `Deck`, `DeckHead` | — |
| Prüfen, roter Punkt | `DatasetSignal` | Prüfen |
| Artikel, Eintrag, Zeile | `Item` | Artikel |
| Korb | `Basket` | Korb |
| Warenkorb | `ProjectFacts.cart`, `CartItem` | Warenkorb |
| Projektbedarf | `ProjectReference`; stash `Project`, `ProjectLine` | Projektbedarf |
| Lagerliste | `StockPort`, `list_warehouse` | Lagerliste |
| Bestand | stash left lane | Bestand |
| Buchung, Buchungsgrund | `StockEntry`, `StockReason` | Zugang, Abgang, Korrektur, Projekt |
| Ausgabe, Ausgabeschein | `Checkout` | Ausgabeschein |
| Mengen-Schieber | `QuantityScrubber` | — |
| Anschluss-Rolle | `ProjectRole` | Anschlüsse |
| Ordner-Stecker, Ordnerschema | `FolderProjectAdapter`, `FolderScheme` | Ordnerschema |
| Angaben eines Projekts | `ProjectFacts` (file projekt.json in the project folder) | — |
| Lead | `ProjectFacts.lead`, `FolderBundlePort.promote` | Zum Projekt machen |
| Nachtrag | `ProjectFacts.supplementTo` | Nachtrag |
| Verknüpfung | `DatasetLink` | — |
| Abgleich | `SyncPlan`, `SourceSyncStore` | Abgleich |
| Beipackzettel, Quellprofil | `SourceMapping` (file kassette.json in a cassette) | Beipackzettel, Quellprofil |
| Kassette | `SourceEngine` (ZIP) | Kassette |
| Zuordnungs-Assistent | `SourceSetupView` | — |
| Sicherheitspunkt | `CertaintyDot` | — |
| Herkunft | `originJSON`, `OriginEngine` | Herkunft |
| Pack, Branchenwissen | `Pack`, `PackStore` | Pack |
| Vehikel, fremde KI | `vehicle`, key `vehikel` in pack.json | fremde KI |
| Auftrag | `PackOrder` | Auftragskennung |
| Kundensetup, Vorbelegung | `DrawingSetup`, `Resources/draws_setup.json` | — |
| Vorlage, Musterseite | `SheetTemplate`, `SheetPaper`, `TitleBlock`; settings `TemplateStore` | Druckvorlagen |
| Herauslösen, Clippen | `PdfPosition` | — |
| Werkzeug | `ToolPort`, `ToolShelf` | — |
| Vorschlag, Bestätigungskarte | `Proposal`, `ProposalCard` | Ja, Ändern, Abbrechen |
| Arbeitsanzeige | `AgentPill`, `TextShimmer` | Bereit, Arbeitet … |
| Werkbank | `ToolKit.workbench`, `EarthFileStore` | — |
| Schritte | `Step`, `create_steps` | Schritte |
| Belege (assistant) | `Evidence`, `EvidenceLane` | Belege |
| sevDesk-Belege | `Receipt`, `list_receipts` | Belege |
| Gedächtnis | `MemoryStore`, `remember_fact` | — |
| Erfindungs-Schranke | `ProvenanceEngine`, `Grounding` | — |
| Lernbuch des Schätzers | `LearningStore` | — |
| Preisanker | `AnchorStore`, `PriceAnchorPort` | — |
| Kalibrier-Paar | — | — |
| Werkstatt | `workshop`, `SetupLevel.workshop` | — |
| Blob, Blobmenü | `Blob`, `BlobMode.menu` | — |
| Laune des Blobs | `BlobMood` | — |
| umdrehen, Blobassistent | `BlobMode.assistant`, `AssistantPanel` | — |
| Orb | `OrbFace`, `OrbMood` | — |
| Suche über alles | `GlobalSearch` | Überall suchen |
| Abzug | `WindowSnapshot` | Abzug sichern |
| Neu in diesem Bau | `ReleaseNoteStore` | Neu in diesem Bau |
| Sperre | `LockScreen` | Sperre |
| Ziehbild | `ItemDragImage`, `DrawsDragImage` | — |
| Zeichnen, Aufmaß, Skizze, Atelier | `EditorKind.draw` | Zeichnen |
| Korpus | `Cabinet` | — |
| Platte eines Korpus | `Part` in Draws, to become `Panel` (planned) | — |
| Segment-Kurzschrift | `SegmentParser` | — |
| Stufe | `Stage` | Vorplanung, Vorabzug, Final |
| Variante | `Variant`, `entwuerfe/<letter>.json` | — |
| Plan, Plansatz, Blatt | `EditorKind.plan`, `PlanSheet`, `Sheet` | — |
| Kompilieren | `PlanExport` | — |
| Port, Portalfläche | — (planned) | Hereingeschickt, Weitergeben |
| ELT | — | — |
| datan (sub-app for reading data in) | — | — |
| Bauherr | the owner | — |
| Claus | the owner's Claude sessions | — |
| Moin | `main` | — |
| Kran | Claude sessions in the owner's Chrome | — |
| Haustür | an area's issue | — |
| Scheibe | a slice the owner can see and use | — |
| Bauauftrag | build goal; GitHub label bauauftrag | — |
| Abnahme | `AcceptanceScenario`, `abnahmen/` | — |
| Bauteilbogen | `PartsSheet`, `utils/bauteilbogen.sh` | — |
| Bogen, Canvas, Leitentwurf, Nachplanung | design artifacts of awa_design | — |
| Leiter | module folders checked by `utils/check.py` | — |
| Baukonto | GitHub account of the agents | — |
| awa_legal | role idea | — |
