# Assistant

Build goals for the assistant, estimating and extracting, ordered by importance.

### 1. Assistant asks before touching app files
**Goal** Make the file tools leave files the app owns (`datensatz.json`, `projekt.json`) to their stores, and mark text from foreign mails as foreign when the model reads it.
**Done when** an acceptance scenario asks the assistant to edit a `projekt.json` and gets a proposal card instead of a silent write, and a mail read by `read_mail` reaches the model marked as foreign text.

### 2. Model texts apart from UI texts
**Goal** Move the system text and tool descriptions out of the UI text files into their own files per area, then check each rule in them against the owner's decisions and remove invented ones.
**Done when** `Resources/assistant.localizable.json` holds no `assistant.prompt.*` or `assistant.tool.*` key, and no model text forbids an action the owner wants (such as buying a label on the user's click).

### 3. Attitude from settings and pack
**Goal** Keep only mechanism in model texts (tool contract, parameters, enforced confirmation) and take tone, language, persona, business rules and preferences from user settings, company, pack, memory or the model.
**Done when** `assistant.prompt.style`, `assistant.prompt.identity` and `assistant.prompt.place` come from settings or a pack, and `utils/check.py` finds no studio or kitchen words (Gestaltungsbüro, Küche, legrabox, folder names like `01 INFOS`) in model texts.

### 4. Model texts in English
**Goal** Send everything the model reads as instruction (system text, tool descriptions, parameter descriptions) in English.
**Done when** the request body to the model API holds no German instruction text.

### 5. Estimator values from pack and settings
**Goal** Make the estimator read prices, hourly rates, factors, material words and manufacturer knowledge from the kitchenpack and company settings instead of code.
**Done when** `Sources/Estimate` contains no price, rate or material literal and no manufacturer name, and the estimate changes when the pack's values change.

### 6. Work indicator and status line
**Goal** Show the work indicator (`AgentPill`) in the center head with Ready or Working, make the state line shimmer, the status line show "answering", and error lines carry an exact title.
**Done when** steps 19 and 20 of `abnahmen/auftrag_abspielen.json` pass with these checks.

### 7. Shipping label bought on click
**Goal** Restore the label chain from before commit ffbc81f and connect it: the assistant prepares a DHL label as a card, the user's click buys it through his DHL integration, and a shipments widget (`WidgetCard` in Chrome) shows it.
**Done when** an acceptance scenario with a recorded DHL answer goes from card to bought label to the shipment in the widget.

### 8. Calibration pairs
**Goal** Let the user upload an inquiry with drawing and the finished offer as a pair; the estimator computes one from the other and adjusts; it learns first from the predecessors' estimating knowledge, takes positions from offers with page reference into its ledger, and shows each estimate with ≈ and its certainty dot.
**Done when** after uploading a pair the next estimate for a similar request lies closer to the offer and the ledger shows which pair it learned from.

### 9. Extract from documents
**Goal** Extract from documents without retyping: whole positions from offer PDFs in a project folder (designation, text, quantity, unit, price, page) into own offers, the cart or the estimator ledger; text blocks in both directions as a dataset of their own; each extract carrying document, page, spot and original text.
**Done when** an acceptance scenario extracts the positions of a sample offer PDF into a cart, with quantity and unit separate and the page shown as origin.

### 10. Fill a form
**Goal** Let the assistant fill an open form, starting with a mail account: read what the form has and what the app tried, then look in the app, on the Mac and on the web (MX records, provider settings, own contact card, passwords via autofill, Keychain entries), show each value with its origin, leave unknown fields empty and leave the final press to the user.
**Done when** for an IONOS address the assistant fills server, port, security and user name with origins, names port 587 with STARTTLS as the alternative, and the user only confirms the password and presses sign-in.

### 11. Tool lists say when they are cut
**Goal** Make every tool result that is limited (rows, hits, tasks, projects in the system text) say how many more exist and how to get them, and make the conversation summary cover every message older than the verbatim tail.
**Done when** a catalogue search with more than ten hits, a ClickUp list with more than 25 tasks and a project list over 40 each say "n more", and no message falls between summary and tail.

### 12. No fixed tool timeout
**Goal** Let tools run without the fixed 15-second cutoff, showing progress while they work.
**Done when** a slow connector answer after 30 seconds reaches the conversation.

### 13. Proposal tools named propose_
**Goal** Name every tool that presents a confirmation card `propose_…` and make none write before the yes.
**Done when** `fill_form`, `suggest_event_link` and `propose_stock_project` follow the rule and the repo check for it passes.

### 14. Chat colours like Mail
**Goal** Give the assistant chat in its lane the lane colours like Mail; dark only inside the blob.
**Done when** the tour photos show the assistant lane in the same colours as Mail in light and dark.
