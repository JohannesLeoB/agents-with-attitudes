# Projects

Build goals, ordered by importance.

### 1. Project as compound of sources
**Goal** Hang mails, files, contacts, cart, Draws variants, offers, tasks and hours on a project through their connectors, the project folder being one of them.
**Done when** a project shows parts from at least the folder, Mail and ClickUp, each opened in its source.

### 2. Project management through connectors
**Goal** Bring tasks, responsibilities, kanban, milestones and processes into the projects module from their tools, in the order ClickUp, Asana, Apple Reminders, with one task shape: title, source status, source column, assignees as list, due date, further source fields passed through with an editable flag.
**Done when** ClickUp tasks appear in the project and a change made there goes back to ClickUp.
**Not** No rights system (who may do what); responsibility (who does what) yes.

### 3. Tasks live in their source
**Goal** Move the assistant's own task list into the connected task source, so alfa_os keeps no task store of its own.
**Done when** `create_todo`, `complete_todo` and `list_todos` act on the connected task source and the app database holds no task table.
**Not** The own list stays until the source-backed one works.

### 4. Customer is a contact
**Goal** Make a project's customer a contact from a contact source, linked to all its projects.
**Done when** opening a customer shows the contact with its source and the list of its projects.

### 5. Money on the project
**Goal** Hang offer, order, invoice, cart, catalogue price and budget on the same projects and customers through their connectors (sevDesk, catalogue, price knowledge), and show what is offered, ordered, invoiced and used in hours.
**Done when** a project with a sevDesk offer and invoice and Clockodo hours shows all four sums with links to their sources.

### 6. Every price with origin
**Goal** Make every price carry its source (stash, joiner and trade prices, travel costs, estimate, hourly rate, offers in project files), and show a price band with what it is made of.
**Done when** the cart and the estimate show `PriceBand` with its parts and each part's origin.

### 7. Hours hang on person, project and task
**Goal** Hang each hour on person, project and task.
**Done when** a Clockodo entry shows person, project and task in the project.

### 8. Orders from the cart
**Goal** Order from a project's cart with a coverage check, and show purchase and sales sums and a discount per position.
**Done when** an acceptance scenario orders from a cart, sees covered and missing quantities, and the cart shows both sums and position discounts.

### 9. Service cases
**Goal** Keep service cases per project.
**Done when** a project lists its service cases and a new one can be added.

### 10. Contacts as a stash view
**Goal** Build a contacts view from the stash components, fed by contact sources through their connectors (Google Contacts, macOS Contacts, Outlook, sevDesk customers, an Airtable table, vCards in a folder, mail senders as suggestions), with the same person from two sources as one part with two origins, filled with tasks, times and team.
**Done when** a person in Google Contacts and macOS Contacts appears once with both origins, and creating a contact from Projects writes to a writable contact source.

### 11. Drive as project source
**Goal** Make Google Drive a project source behind a connector beside the local folder.
**Done when** a project whose folder lives in Drive opens its files through the Drive connector.

### 12. Folder scheme from the company
**Goal** Take folder-scheme placeholders from the company's folder scheme instead of code.
**Done when** `RootNameParser` and the tool texts hold no studio placeholder such as `STR-Nr`.

### 13. Tools at the project record
**Goal** Open tools from the project record (survey, moodboard) once those editors exist.
**Done when** the record of a project offers "open tool" for each live Draws editor and opens it with that project.
