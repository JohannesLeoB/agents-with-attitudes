# Repo checks

Build goals for `utils/check.py`, hooks and scripts, ordered by importance.

### 1. Pre-push gate checks what is pushed
**Goal** Make the gate before a push build the pushed commits and play the acceptance scenarios of those commits, for every push, from a session or the terminal.
**Done when** a push whose commit does not build or whose own scenario fails is stopped, with the working tree differing from the commit and with a push typed in the terminal.

### 2. No exemption for `private static let`
**Goal** Remove the `private static let` exemption from the number and colour rule.
**Done when** `utils/check.py` has no declaration-form exemption and reports nothing in `App/` and `Sources/Chrome`.

### 3. Number rule covers all code
**Goal** Apply the number and colour rule to all of `App/` and `Sources/` except `Sources/Design/Model`.
**Done when** `utils/check.py` checks every Swift file under `App/` and `Sources/` and reports nothing; values left are named constants of their logic, settings or pack values.

### 4. Strings are checked
**Goal** Make `utils/check.py` read string contents, so numbers in CSS and HTML, area IDs, connector IDs, tool names and stored names are checked.
**Done when** a literal size in a CSS string, an unknown area ID or a hand-written connector ID makes `utils/check.py` fail.

### 5. Test targets compile
**Goal** Make the legacy test targets in `Tests/` compile again.
**Done when** `swift build --build-tests` exits 0 and the pre-push gate runs it.

### 6. Folder and suffix rules see every type
**Goal** Apply the folder and suffix rules of `utils/check.py` to every top-level type, not only to the file name.
**Done when** a `…Port` type declared in a `Model/` file makes `utils/check.py` fail.

### 7. `propose_` rule is checked
**Goal** Make `utils/check.py` require the `propose_` prefix for every tool that returns a proposal card, and forbid writing before the card.
**Done when** a tool returning `.proposal` without the prefix makes `utils/check.py` fail.

### 8. Three failed rounds bring in the owner
**Goal** Make the three-rounds hook count failed rounds per agent, not error lines per session, and then call the owner.
**Done when** one agent's third failed build round stops that agent with a message to the owner, while other agents continue.

### 9. Start card names the skills to load
**Goal** Make the start card from `utils/team.py` name `awa-navi`, `bauherr` and the role skill as the skills every session loads.
**Done when** `python3 -I utils/team.py` prints that line with all three.

### 10. Scripts explain themselves
**Goal** Give every script in `utils/` a usage line on `--help`.
**Done when** each script in `utils/` prints its arguments and outputs on `--help`.
