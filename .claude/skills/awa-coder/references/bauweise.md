# Bauweise der Musterzimmer

Mail und Einstellungen sind das Maß. So sind sie gebaut; ein Bereich, der umgebaut wird, nimmt dieselben Teile.

## Hülle
- Ein Bereich ist ein `Pane` (`App/Shell/Pane.swift`): `content(lane)` für die drei Bahnen über eine Weiche (`InboxLane.swift`, `SettingsPane.swift`), `marks` für gefaltete Bahnen als `LaneRail` mit `RailMark`, dazu `badge`, `opened`, `toast`, `undo`, wo der Assistent mitarbeitet `brief` und `mention` (`InboxPane.swift`).
- `ownsHead(lane)`: false, dann zeichnet die Hülle den Kopf mit `title` (`DeskLane.swift`); true, dann baut die Bahn ihren `LaneHead` selbst.
- Links Navigation: `ScrollView` mit `LaneRow` und `SectionHead`, Einzug `Raster.listInset`, oben `Raster.contentTop`, `.scrollEdge` für die Kopflinie (`FolderLane.swift`). Mitte Liste oder Kacheln. Rechts Stapel.
- Breite über `GeometryReader`, umgeschaltet an `Tokens.Size.breakpoint*` (`MessageLane.swift`, `StackLane.swift`).

## Köpfe
- Listenbahn: `LaneHead(scrolled:search:filter:view:fold:) { HeaderTitle(text:count:) } actions: {…}` mit `HeadSearch`, `HeadTool`, `LaneFold` (`MessageLane.swift`, `SettingsCenter.swift`).

## Listen
- Zeile: `RichRow(selected:marked:menuOpen:separated:) { Mark } title: meta: lines: actions:` mit `RowTitle`, `RowMeta`, `RowLine` (`SettingsCenter.swift`). Hover-Aktionen `RowActions`/`RowAction`, Gefährliches `ConfirmPill` (`InboxRow.swift`).
- Trennlinie nur zwischen zwei nicht gewählten Zeilen.
- Zeilen oder Kacheln: `RowsOrTiles` mit `RowsGroup`, `OverviewTile`, `AddTile`. Viele Einträge: Fenster mit `ListWindowEngine.spacer` und `.loadsAhead` (`MessageLane.swift`).
- Mehrfachauswahl mit Shift und Cmd, `SelectionBar` unten.

## Detail und Karten
- Karte: `CardFace(depth:lacquered:last:bring:) { CardHeader(front:ink:dot:depth:) { Mark } title: meta: trailing: { CardHeadButton } } content: {…}` in `CardStack(order:overviewOpen:)` (`MessageCard.swift`, `SettingsCard.swift`).
- Einstellungskarte: `VStack(spacing: 0)` aus `FieldRow(label:sub:line:)` mit genau einem Bedienteil: `ValueField`, `ToggleSwitch`, `ChoiceButton`, `SegmentedControl`, `TextButton`, `ValueText`. Abschnitte `BlockHead`, Erklärungen `BlockNote` (`SettingsDetail.swift`).
- Alles Angebundene (Quelle, Ordner, Konto) zeigt dieselben Blöcke in dieser Reihenfolge: `LinkStateRows`, `DisconnectNotice`, `SupplyBlock`, `UsedByBlock`. Eigene Felder stehen dazwischen: in `ConnectorCard.swift` vor `SupplyBlock`, in `DatasetCard.swift` das Namensfeld zuerst und weitere Felder zwischen `SupplyBlock` und `UsedByBlock`.

## Leerzustände und Fehler
- Leer: `ContentPlaceholder(kind:title:text:glyph:action:)`, Arten `loading`, `permissionRequired`, `failed`, `noResults`, `empty`; `action` ist der Ausweg, wo es einen gibt. Rechts ohne Auswahl `ContentPlaceholder(kind: .empty, text:)` ohne Ausweg.
- Bahn: `Notice(kind:title:text:placement: .lane) { Glyph } actions: { TextButton(kind: .accent) }`, ein Ausweg je Hinweis. Auf dem Blatt `placement: .sheet` mit `onSheet: true` (`SheetDetail.swift`). In der Karte `Notice(kind: .failure, title:)`.
- Fehler einer Geste: Toast über `fail` oder `notify(failed: true, retry:)` (`SettingsPane.swift`).

## Rückgängig, Menüs
- Die Geste wirkt sofort, der Toast bietet Rückgängig, `Pane.undo` legt es auf ⌘Z (`InboxPane.swift`). Halten zum Bestätigen nur bei Unwiderruflichem (`SettingsCommand.asks`).
- Befehle als Enum mit `glyph` und `key`; Gefährliches markiert `Action` in Mail mit `danger`, `SettingsCommand` mit `signal` (`SettingsCommandHead.swift`). Menüzeilen aus einer Engine, übersetzt wie `MenuLine.entries` (`AppSession+Mail.swift`). Menü am Element `AnchorBox.showMenu`, Rechtsklick `MenuPanel.shared.show`, Menüleiste über `FocusedValue` (`MailCommands.swift`).

## Tokens, Texte, Zustand
- Maße aus `Raster` (`head`, `row`, `listInset`, `rowInset`, `markEdge`, `contentTop`), sonst `Tokens.Spacing.stepN`, `Tokens.Size`, `Tokens.Count`, `Tokens.Duration` mit `appearance.ease`. Farbe nur `appearance.color(\.rolle)` oder `designText(\.rolle, Tokens.TextStyle.*)`. Text nur `appearance.text/string/format/count`.
- Die Ansicht liest einen beobachtbaren Zustand des Moduls und ruft dessen Methoden. `@State` nur für Flüchtiges (Kopflinie, Suchtext, Listenfenster, Anker, Entwurfsfeld). Felder schreiben über `Binding(get:set:)` in den Zustand. Abhängigkeiten kommen gebündelt (`SettingsContext`); eine Ansicht holt keinen Store selbst.

## Nicht übernehmen
- den doppelten Kopf über dem rechten Stapel (`CommandHead` mit `ConfirmPill` im Pillenplatz);
- Weichen über mehrere Dateien und Ablaufzustand in `App/`;
- Sonderfälle je Anbieter in Ansichten;
- Zeilen, Formen und Hover von Hand statt mit den Bauteilen oben.
