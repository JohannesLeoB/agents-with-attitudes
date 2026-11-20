# Secrets (alfa_alcatraz)

Build goals for keys, account access, company keys and the licence, ordered by importance.

### 1. Every secret in the Keychain
**Goal** Move the OAuth client secrets for Google and Microsoft from the JSON file in Application Support into the Keychain.
**Done when** `ClientConfigStore` reads from the Keychain and no file in Application Support or alfa_earth holds a secret.

### 2. The alfa_alcatraz card
**Goal** Add a card "alfa_alcatraz" under Integrationen that lists every Keychain entry of the app with purpose (connection, company, licence), since when and last checked, with check, renew and remove acting on exactly one entry.
**Done when** an acceptance scenario opens the card, sees every entry without its value, and removing one entry leaves the others of the same connection in place.
**Not** No own encrypted store beside the Keychain; no secret shown in plain text.

### 3. Touch ID before reading
**Goal** Let the user require Touch ID before the app reads a Keychain entry.
**Done when** with the switch on, reading any entry asks for Touch ID.

### 4. Licence
**Goal** Accept a licence as a signed `.lic` file (who, company, areas, until when) that may lie openly in alfa_earth; the app carries the public key and checks the signature with CryptoKit.
**Done when** a licence with a valid signature is recognised and an altered one is rejected.
**Not** No private signing key in the repo or the app.

### 5. Team vault by reference
**Goal** Let a company whose people share access read entries from a team vault by reference (`op://…`) without copying them.
**Done when** a connection configured with an `op://` reference signs in and no copy of the secret lands in the Keychain or a file.
