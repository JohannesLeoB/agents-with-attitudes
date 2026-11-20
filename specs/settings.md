# Settings (switchboard)

Build goals, ordered by importance.

### 1. Three views of the same things
**Goal** Show settings in three views, switched in the head like list and tiles: by area (one tile per area including Assistant and Draws; its card shows the integrations used, the assistant tools split into reading and changing, the model, and jumps to where each is set), by connection (accounts in and out, directories, integrations) and by compound (project, team, cost, basket, appointment, offer, moodboard, conversation).
**Done when** the tour shows all three views and every area has its tile.

### 2. View and order survive a restart
**Goal** Store "my state" (views, order) and company settings separately, export them separately, and restore each area's view and order after a restart.
**Done when** an acceptance scenario switches an area to tiles, reorders it, relaunches, and finds both kept; the export holds profile and company in separate files.
**Not** No second user yet.

### 3. Hints lead to the fix
**Goal** Make a hint that names where to fix something open that settings section, and make every route text name existing groups and sections, telling app settings from macOS settings.
**Done when** every `Hint.fixIn` opens its section, and no text names a section that does not exist.

### 4. Uniform integration states
**Goal** Give every integration the same states: Connected, Connecting, Syncing, Retrying, Your turn (sign-in or approval missing), Expiring, Error with reason and one button, Not connected; and per delivered part a "read up to here" marker.
**Done when** the component sheet shows an integration card in each state and each feed part carries its marker.

### 5. Several accounts per kind
**Goal** Show several things of one kind as tiles in the middle, a card per thing on the right and a last tile "+" to add, for every kind (two Google accounts, two Airtable bases, mail accounts, stash areas).
**Done when** a second Google account and a second Airtable base each appear as their own tile with "+" after them.

### 6. Model per area
**Goal** Treat AI providers as integrations and choose the model per area from the provider's list.
**Done when** Mail and Draws run with different models chosen on their area cards.

### 7. Company file and layers visible
**Goal** Show the company file (Airtable bases, tables, fields) under Company, and show for each value which layer it comes from: machine, company, pack, user.
**Done when** the Company card lists the bases, tables and fields of the company file, and a value set in a pack shows "Pack" as its layer.

### 8. Team and company stay
**Goal** Keep team and company in settings with people, responsibilities, company data and company sources.
**Done when** settings have a team section listing people with their responsibilities.
**Not** No rights system.

### 9. One name for the connector in code
**Goal** Call the connector `Connector` throughout the code and take connector IDs from the catalogue constants.
**Done when** no type or member named `Connection` or `service` means a connector, and `App/Shell/Assembly.swift` holds no connector ID literal.

### 10. Sober gait by keyboard
**Goal** Make the sober gait fully operable by keyboard.
**Done when** an acceptance scenario in sober gait reaches every settings section and action by keyboard only.
