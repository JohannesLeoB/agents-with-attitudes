# Data

Build goals for how data is kept, imported, changed and deleted across all areas, ordered by importance.

### 1. Import keeps the raw value
**Goal** Make every import keep each source value verbatim beside its parsed number, with nothing rounded, zeroed or dropped.
**Done when** an acceptance scenario imports a dataset with "12 mm", "ca. 12", "2,5" and an unreadable cell in quantity and width columns, and the item shows the raw text, ≈ where estimated and an empty value where unreadable.

### 2. Deleting moves aside
**Goal** Make deleting user data move it aside: files to the Trash, records to a restorable state.
**Done when** deleting a note, a media attachment and a template leaves each restorable, and `utils/check.py` reports `removeItem` on user data.

### 3. No silent failure on writes
**Goal** Make every failed write reach the user in words instead of vanishing in `try?`, and never overwrite a file after a failed read.
**Done when** `utils/check.py` reports `try?` on store writes and finds none.

### 4. Part, Fact, Compound
**Goal** Introduce `Part` (address of a thing in its source), `Fact` (two or more parts with roles who, what, when, where, what for, optional value; only appended or withdrawn; from a source, a rule or by hand) and `Compound` (facts around an anchor with a kind such as project, team, cost, basket, appointment, offer, moodboard, conversation).
**Done when** the three types exist, a project is a `Compound` whose cart entries and folder are facts, and "used by" on an integration card is a query over facts.
**Not** Contents stay in their sources; alfa_os keeps addresses, anchors and hand-made facts.

### 5. Changes go back to the source
**Goal** Make changes to an Airtable-backed dataset write back to Airtable, previewed in the sync plan and undoable.
**Done when** an acceptance scenario edits an item of an Airtable dataset, the sync plan shows the outgoing change, and the data-flow protocol holds the value before.

### 6. What the user touches lives in alfa_earth
**Goal** Store user templates, chat uploads and DIY Stash data that is not a cache under alfa_earth.
**Done when** `TemplateStore`, chat uploads and DIY Stash files resolve under the alfa_earth folder, and Application Support holds only caches, assistant notes and journal, settings and the estimator ledger.

### 7. Stored names in one place
**Goal** Declare every stored legacy name (`vehikel`, `kueche`, `stand.json`, old `ProjectStatus` values, `carcass`, `inlet`, `offer.…`, `integrationLog`, `assistantTasks`) in `AppIdentity` or as a raw value in `CodingKeys`.
**Done when** a search for each name outside `AppIdentity`, `CodingKeys` and SQL schema finds nothing.

### 8. Cut content is announced
**Goal** Make every limit that cuts content (ZIP size and entry count, list windows, preview lengths, search hits) say what it left out.
**Done when** every limit in `Sources/` that cuts content shows "n more" or a reason where it applies.
