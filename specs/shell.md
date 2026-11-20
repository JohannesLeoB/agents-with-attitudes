# Shell

Build goals for the window, the blob and what all areas share, ordered by importance.

### 1. Gait sets the first view everywhere
**Goal** Make the gait choose the first view in every area: tiles first when playful, table first when sober.
**Done when** an acceptance scenario in sober gait opens every area in table or list view, and in playful gait in tiles.

### 2. Areas come from areas.json
**Goal** Take area titles, lane titles and area IDs only from `Resources/areas.json`, and report an unknown area ID instead of ignoring it.
**Done when** no pane sets its own lane title, no area ID is a string literal outside `areas.json`, and selecting an unknown ID shows an error.

### 3. Every screen size
**Goal** Run the tour at 1512×982 and at 1800×1169, in window and full screen.
**Done when** `abnahmen/rundgang.json` passes at both sizes and in full screen.

### 4. Same field, same word
**Goal** Give one field one text key, so the same thing carries the same word in every area.
**Done when** no connection field ID has two titles and no two keys carry the same text beside a shared `common.*` key.

### 5. Packages build for iOS
**Goal** Make the packages build for iOS (alfa_pluto).
**Done when** `xcodebuild` for an iOS destination builds every package that `Package.swift` declares for iOS.

### 6. alfa_os as MCP server
**Goal** Offer datasets, cassettes and packs as an MCP server so Claude tools work with them.
**Done when** Claude Code connected to the running app lists and reads a dataset.
