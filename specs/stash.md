# Stash

Build goals for stashes, packs and cassettes, ordered by importance.

### 1. Stash view
**Goal** Show larger photos (`PictureMark`), build the table on `RichRow`/`RowsOrTiles` instead of the native table, drop empty placeholder stripes, keep the selected row readable, and hide groups that are empty or foreign to the dataset's packs.
**Done when** the tour photo of DIY Stash shows no native table, no empty stripe and no group like "Parameter N/A", and the selected row reads in light and dark.

### 2. Stash uses Chrome
**Goal** Build the stash tabs, tiles, stacks and links from Chrome (`FieldRow`, `BlockNote`, `LinkLine`, `RowsOrTiles`, `CardStack`, `Disclosure`) and the stash's `QuantityStepper`.
**Done when** `App/Stash` has no hand-made caption row, no system link style, no raw `Stepper` and no own tile grid.

### 3. Shipped packs and the user's knowledge
**Goal** Ship the kitchenpack with the app, read the user's own knowledge from alfa_earth › Wissen, and layer kitchen knowledge as manufacturer assortment (such as IKEA), feasibility and studio, with the source in alfa_earth and a cache in the app.
**Done when** a fresh install has the kitchenpack, a pack folder placed in alfa_earth › Wissen is offered on datasets, and the three layers show in the pack card.

### 4. Pack fields appear in datasets
**Goal** Show the fields of a pack in datasets that have the pack switched on.
**Done when** switching on the Elektrik pack adds its fields to the item detail.

### 5. Packs from company material
**Goal** Let the assistant make packs from a company's material (templates, identity, letterhead, images, moodboard templates) for Draws and hand them on as a cassette.
**Done when** the assistant turns a folder of sample material into a setup pack that Draws reads and exports it as a cassette.

### 6. Example packs
**Goal** Provide the packs Elektrik (voltage, current, grid) and reading from photos with `alfa_can_inventory`: photo of a container, recognise parts, crop on graph paper, fill fields (quantity counted or estimated, confidence), create items.
**Done when** a container photo creates items with estimated quantities and confidence through the photo pack.
**Not** No code in a pack; no own vision, text recognition or models: the tools behind do that.

### 7. Pack versions and creation
**Goal** Carry new pack versions forward in a dataset, and create a pack from a cassette only after its own confirmation step.
**Done when** a dataset shows the pack version it uses and offers the update, and importing a cassette with an unknown pack asks before installing it.

### 8. Deviating knowledge shown, nothing locked
**Goal** Show where manufacturer data, own list and web disagree, without locking anything.
**Done when** an item whose width differs between pack and own list shows both values with their origins and stays editable.

### 9. Cassettes round-trip
**Goal** Make the mapping assistant write `kassette.json` at the end, so the same cassette imports a second time without questions; export data, images and slip as a cassette again; read rules and several packs from `kassette.json`.
**Done when** export and re-import of a dataset yield the same rows without a question, and a cassette's rule acts like a pack rule.

### 10. Delivery checked against order
**Goal** Compare a delivered cassette with the order ID of its handout and show "fits" or "does not fit, because …" (missing column, rule not met, images missing) as feedback; repeated misses point to the spot; the value's origin names the order.
**Done when** importing a sample delivery with a missing column shows the reason and its origin names the order ID.

### 11. Import takes what it can
**Goal** Make a cassette import take every entry it can and name what it skipped, instead of rejecting the whole archive at a size or entry limit.
**Done when** a ZIP with one oversized file imports the rest and lists the skipped file.

### 12. Pack format shipped as schema
**Goal** Ship a JSON schema and an example pack for `pack.json`, rules and `kassette.json`, so pack authors including foreign AIs have the format from the app.
**Done when** the schema validates the shipped packs and an invalid rule is named by the schema check.

### 13. Questionnaire for new sources
**Goal** Ask the provider's own AI first for a new connector or pack, with one template for every provider (data structure, access, changes, mapping to our roles, pitfalls, cassette export, no question for credentials); answers are material to test against the real connection.
**Done when** an Airtable source profile was created from the questionnaire answers and tested against the real base.

### 14. Media folder as dataset
**Goal** Read manufacturer and category from the path, find duplicates by hash, link images to items and recognise through the pack seam; read Drive media through the Google API with previews, image metadata and checksums.
**Done when** a media folder with duplicates shows them as one and a Drive folder shows previews without downloading.

### 15. Colour code search
**Goal** Search by colour code in the colour fan dataset.
**Done when** typing a colour code finds its item.

### 16. Smart lists
**Goal** Let the user save a rule as a group.
**Done when** a saved rule appears as a group in the left lane and updates with the items.

### 17. Stash project need named apart
**Goal** Rename the stash type `Project` (project need) so `Project` means only the project.
**Done when** only `Sources/Project` declares a type named `Project`.

### 18. Plural fix
**Goal** Write counts with the right plural.
**Done when** a stash with one basket shows the singular.
