# Design system

Build goals for tokens and Chrome components, ordered by importance.

### 1. Tokens are one shared sheet
**Goal** Make `Resources/tokens.json` a sheet of shared role values in which no token only renames a literal at a single spot, starting with Mail as the baseline.
**Done when** a check in `utils/check.py` reports every token read by exactly one Swift file whose name repeats that file's name, and it reports none for `App/Mail` and `Sources/Mail`; then none for every other area.
**Not** No new token to satisfy the number rule; the value joins an existing role or the component owns it.

### 2. One token per role
**Goal** Make values with the same role (lane widths, card and lane radii, stroke widths, dialog widths, capsule heights) come from one token each.
**Done when** the component sheet shows lanes, cards, dialogs, chips and strokes reading one token per role, and no token is named after one component but read by others.

### 3. Motion runs through Appearance
**Goal** Make every animation go through `appearance.spring` or `appearance.ease`, so gait tempo and reduced motion apply everywhere.
**Done when** `utils/check.py` reports `.spring(duration:`, `.snappy`, `.linear(` and `motion(.spring(` outside `Sources/Chrome/Design`, and finds none.

### 4. Springs settle without overshoot unless a gesture threw them
**Goal** Make spring tokens settle without overshoot; only motion that follows a released drag or flick may bounce.
**Done when** every `motion.spring` entry in `tokens.json` has damping 1 except entries used only after a drag release, which stay at about 0.8.

### 5. Geist everywhere
**Goal** Make every text the app renders, including PDF exports and the mail editor, use Geist and the code family from tokens.
**Done when** no `NSFont.systemFont`, `monospacedSystemFont` or `CTFontCreateUIFontForLanguage` remains outside the fallback in `Typeface`, and a Stash PDF export shows Geist.

### 6. One way from tokens to CSS
**Goal** Make `utils/generate_tokens.py` the only way from tokens to CSS: the sign-in page loads `tokens.css`, the component sheet uses it without copied fallbacks.
**Done when** `SignInStyle.swift` holds no hand list of variables, the sign-in CSS holds no literal durations or sizes, and `utils/bauteilbogen.sh` holds no `var(--x, #hex)` fallback.

### 7. Every token is read, every reference resolves
**Goal** Remove unread tokens and make the generator reject dangling references.
**Done when** `python3 -I utils/generate_tokens.py --check` fails on an unread leaf or a reference such as `{radius.capsule}` that points nowhere, and passes.

### 8. Tokens hold only design values
**Goal** Move result counts, list windows, excerpt lengths and acceptance timing out of `tokens.json` to the logic that uses them.
**Done when** `tokens.json` has no entry read only by state, store or acceptance code, and the `count`, `confirm` and `ratio` groups hold only values a view reads.

### 9. No kitchen in Chrome
**Goal** Move the kitchen drawing (`SegmentTile`, `PlanFront`) and its tokens out of Chrome into Draws, drawn once.
**Done when** `Sources/Chrome` and `tokens.json` contain no sink, drawer, appliance, worktop or plinth names, and front, sink, appliance band and handle are drawn by one Draws type.

### 10. Confirm, menu and dialog through Chrome
**Goal** Make every confirmation, context menu and dialog use `ConfirmPill`, `AnchoredMenu`/`MenuRow` and `DialogSheet`.
**Done when** `utils/check.py` finds no `.alert(`, `.confirmationDialog(`, `NSAlert` or system `.contextMenu` in `App/`, the blob menu uses `MenuRow`, and Esc and Return work in every sheet.

### 11. One component per job
**Goal** Merge components that do the same job: the six capsule chips, `PillButton` and `TextButton`, `EntryField` and `ValueField`, `DialogSheet` and `GlassSheet`, the hand-made hairlines and spinners, the dots of `AgentPill` and `OrbFace`.
**Done when** the component sheet shows one chip, one text button, one value field, one sheet frame, one hairline and one spinner, each with its states.

### 12. Text entry only through Chrome fields
**Goal** Replace raw `TextField` in `App/` with Chrome fields that carry an accessibility label.
**Done when** `utils/check.py` finds no `TextField(` or `NSTextField` in `App/`.

### 13. One drag layer, one drag image
**Goal** Make one Chrome component carry the floating drag layer and the drag image for Stash, Draws and the deck.
**Done when** an item looks the same while dragged in Stash, reordered in Stash and dragged in Draws, and `FloatingTileView` and `DrawsDragLayer` are gone.

### 14. Card header carries its content
**Goal** Make `CardHeader` carry title, meta, pin and close itself instead of every area filling it.
**Done when** the six right-lane cards build their header from one `CardHeader` call and one pin text key.

### 15. One lane head like Mail
**Goal** Compose every lane head like Mail: same slots for title, search and switches.
**Done when** the tour (`abnahmen/rundgang.json`) shows the same head layout in every area.

### 16. Area pieces become components
**Goal** Move into `Sources/Chrome` the settings cards for area, dataset and pack, the source profile sheet, the source pick sheet, the sync sheet, the Prüfen group, the handout card, the project cards and the app-side controls `SyncButton`, `FinderButton`, `FromButton`, `OptionalNumberField` and `DwellHint`.
**Done when** each of them is a Chrome component with a part on the component sheet, and the areas use it.

### 17. Component sheet complete and fresh
**Goal** Make the component sheet show every Chrome component in its states, generated with every build; a component used only on the sheet gets used or removed.
**Done when** `utils/build_app.sh` writes `.build/bauteilbogen`, and a check lists no file in `Sources/Chrome/Components` without a part and no component without a user outside the sheet.

### 18. Colour set renamed
**Goal** Rename the colour set `Moods` so "mood" means only the blob and the orb.
**Done when** no type, token or CSS variable for colours contains `mood`.

### 19. As-built artifact per area
**Goal** Publish after each build one clickable 1:1 as-built artifact per area, made from the tour photos (light and dark, 1512×982) and the component sheet, titled with area and build number, with an overview page linking all.
**Done when** every area has its as-built artifact with the current build number and README.md links the overview.

### 20. Draft overlay
**Goal** Compare app photo and draft photo of each area at 1512×982 and list deviations as a sheet.
**Done when** one command produces the overlay and deviation list for an area.
