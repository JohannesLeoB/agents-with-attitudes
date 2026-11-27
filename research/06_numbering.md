# 06 Numbering: number ranges (Nummernkreise) for a small-business macOS app

Research date: 2026-11-27. Scope: German small firms (craft, interior design, agencies). Goal: one configurable numbering mechanism for projects, customers, quotes, orders, invoices, cost centers, time entries, absences.

Marks: **[verified]** = read on the source page itself; **[secondary]** = from search summaries, blogs or forums, not the primary text; **[unverified]** = my own background knowledge, not checked this session.

---

## 1. Legal rules

### 1.1 Invoice number (§14 Abs. 4 Satz 1 Nr. 4 UStG, UStAE 14.5 Abs. 10–14)

Source: BMF Umsatzsteuer-Handbuch, UStAE 14.5. https://usth.bundesfinanzministerium.de/usth/2023/A-Umsatzsteuergesetz/IV-Steuer-und-Vorsteuer/Paragraf-14/ae-14-5.html **[verified]**

- The invoice must carry a "fortlaufende Nummer", one or more series of digits or letters, that is assigned **only once**. The purpose is to make the invoice unique.
- **Letters and digits**: one or more number or letter series are allowed, and so are mixes of digits and letters (so `RE-2026-0042` is fine).
- **Gaps**: "Eine lückenlose Abfolge der ausgestellten Rechnungsnummern ist nicht zwingend." Gaps are allowed.
- **Several ranges (Abs. 11)**: the issuer decides **how many and which separate ranges** to run, for example by period (month, week, day), branch, site or property. Single ranges do not have to be gapless either. Each invoice must be easy to assign to its range, and a prefix can do that.
- **Continuing services (Abs. 12)**: for rent and similar, one unique number in the contract is enough.
- **Gutschrift (Abs. 13)**: when the recipient bills itself (self-billing), the **Gutschrift issuer** assigns the number. When a third party issues invoices, that party may assign it.
- **Exempt (Abs. 14)**: small-amount invoices (§33 UStDV, ≤ 250 EUR gross) and tickets (§34 UStDV) need no running number.
- A group can share one worldwide range across companies. **[verified, same page]**
- Gaps are not automatically grounds for an estimate in a tax audit, but documenting why a gap exists is recommended. https://ecovis-kso.com/blog/betriebspruefung-hinzuschaetzung-rechnung/ **[secondary]**

Consequences for the app:
- **Hard requirement: uniqueness per range, and range plus number unique for the company.** A per-year reset is only legal if the year (or another distinguishing token) is in the number. Otherwise `0001` would repeat. Papierkram says the same: a reset needs a year variable or duplicates follow. https://www.papierkram.de/aktuelles/wie-stelle-ich-den-von-mir-gewuenschten-rechnungsnummernkreis-ein/ **[secondary]**
- Gaps are not illegal. Still: **a number assigned to an issued invoice is never freed again.** Correct an issued invoice by cancelling it (Storno), never by deleting it. Lexware: a cancelled invoice number stays blocked for good. https://help.lexware.de/de-form/articles/2112505-rechnungen-stornieren **[secondary]**
- A cancellation invoice (Stornorechnung) gets its own new number and refers to the number and date of the original. https://taxfix.de/ratgeber/buchhaltung/stornorechnung/ **[secondary]**
- Whether Storno and credit notes may use their **own range** (`ST-`, `GS-`) is disputed on forums. By UStAE 14.5 Abs. 11 (issuer decides how many ranges), a separate prefixed range should be allowed. **[unverified inference; check with a tax advisor]**
- Wording trap: since 2013 the word "Gutschrift" on a document means **self-billing** (mandatory label, §14 Abs. 4 Nr. 10 UStG). A correction to your own invoice is better labelled "Rechnungskorrektur" or "Stornorechnung", so a default prefix `GS` for "credit note to customer" can mislead. **[unverified, background knowledge]**

### 1.2 GoBD

- Every voucher needs a **unique ordering criterion** (Belegnummer) so that each booking can be matched to its voucher and the vouchers can be checked for completeness. The often-cited place is GoBD Rz. 77 (BMF letter 28.11.2019, version of 11.03.2024). https://www.firma.de/rechnungswesen/belegnummer/ **[secondary; Rz. number unverified]**
- The **procedure documentation** (Verfahrensdokumentation) has to describe the numbering logic, including how gaps arise (deleted drafts, cancellations). An assigned invoice number may not be changed afterwards. https://onlinebilanz.de/?p=66221 **[secondary]**
- A Belegnummer (booking reference) is not the same as a Rechnungsnummer (tax requirement), but in small firms they are usually the same value. **[secondary]**
- Immutability: after an invoice is issued, its number and content are frozen, and only a cancellation plus a new invoice may follow. **[secondary, consistent across Lexware, MOCO, sevdesk]**

### 1.3 What needs no legal numbering

- Business Central documents this split directly. Customers, sales quotes and warehouse activities "aren't subject to financial auditing and can be deleted", so their series may allow gaps. Financial postings may not. https://learn.microsoft.com/en-us/dynamics365/business-central/ui-create-number-series **[verified]**
- **Projects, customers, quotes, order confirmations, delivery notes, cost centers, time entries, absences**: there is no legal numbering rule. They only need to be unique and traceable inside the app. Quotes and order confirmations that led to a deal are commercial letters (Handelsbriefe) and must be kept for 6 years (§257 HGB, §147 AO). That is about keeping them, not numbering them. **[unverified, background knowledge]**
- Cost center plans have no legal requirement. https://www.candis.io/blog/kostenstellenplan **[secondary]**

### 1.4 E-invoice fields (EN 16931 / XRechnung)

- **BT-1** invoice number is mandatory. **BT-11** project reference and **BT-13** order number are optional, but public-sector buyers often demand them. https://e-rechnung-bund.de/en/faq/what-required-fields-need-to-be-taken-into-account/ ; https://www.stuttgart.de/medien/ibs/2025-09-24_uebersicht_ueber_die_bt-felder_inkl_pflichtangaben_bei_der_landeshauptstadt_stuttgart.pdf **[secondary]**
- So: the **project number** should go out on invoices as BT-11 and the customer's order number as BT-13. MOCO added exactly these two standard fields ("external project number", "order number") for e-invoices. https://www.mocoapp.com/en/blog/1073-new-standard-field-external-project-number-also-for-e-invoices ; https://www.mocoapp.com/en/blog/1002-new-standard-field-for-order-number-also-for-e-invoices **[secondary]**

### 1.5 Character limits imposed downstream (DATEV)

- **Belegfeld 1** (invoice or voucher number) in the DATEV booking batch is **36 characters**. Allowed: digits, letters, and `$ & % * + - /`. **Not allowed**: spaces, umlauts, `.` `,` `;` `:`. Open-item matching on payment only works if the number equals Belegfeld 1 exactly. DATEV Serviceinfo 1003221 (as of 13.09.2025). https://www.datev.de/dnlexom/v2/content/documents/1003221/pdf **[secondary: search extract of the official PDF]**
- Business Central caps numbers at 20 characters. **[verified]**
- So the app's default invoice format should use only `A–Z 0–9 -` and stay well under 20 characters. **Dots and underscores are a trap** for the DATEV export.

---

## 2. How tools implement number ranges

### Lexware Office (lexoffice)
https://help.lexware.de/de-form/articles/548053-nummernkreise-einstellen-und-rechnungsnummern-vergeben ; https://help.lexware.de/de-form/articles/548680-jahreswechsel-so-gehst-du-mit-rechnungsnummern-richtig-um **[verified]**
- One range per document type, in three fixed parts: **Kürzel** (up to 2 characters, for example `RE`), **Freifeld** (up to 9 characters: letters, digits, `-`, `.`, holds placeholders), **Nächster Wert** (counter, up to 19 digits, minimum length padded with zeros).
- Placeholders: only `{JJ}`, `{JJJJ}`, `{MM}`. No day placeholder. The settings page shows a **preview** of the next number.
- **No automatic yearly reset.** The user sets "Nächster Wert" back to 1 at the new year. Numbers already in use are skipped.
- Drafts get a number at once. A deleted draft's number can be reused by setting "Nächster Wert" back.
- **Customer numbers are fixed to 10000–69999 and suppliers to 70000–99999**, matching DATEV personal accounts. The next free number is used when the field is empty. Manual entry is allowed inside the range if the number is unused. **A customer number can only be changed while no document exists for the customer.** https://help.lexware.de/de-form/articles/547885-wie-vergebe-ich-eine-kundennummer ; https://help.lexware.de/de-form/articles/548155-warum-sind-die-bereiche-fur-kunden-und-lieferantennummern-fest-definiert **[verified]**

### sevdesk
- Help pages on the number format were not reachable. A sevdesk webinar FAQ, quoted in a GitHub issue, says **only one invoice number range**, with no per-customer ranges. https://github.com/Speicherstadt/haben/issues/1426 **[secondary]**
- Its glossary shows the year as part of the number (`2022001`, `2022/001`). https://sevdesk.de/lexikon/rechnungsnummer/ **[secondary]**
- The API has `GET /api/v1/Contact/Factory/getNextCustomerNumber`. Invoices carry `invoiceNumber`. https://www.withone.ai/knowledge/sevdesk/md **[secondary, third-party docs]**
- Exact placeholders and reset behaviour: **[unverified]**.

### MOCO (agency ERP, time tracking and invoicing)
https://www.mocoapp.com/en/blog/593-invoice-numbering-number-ranges-info-examples **[verified]**
- Settings → Number Ranges → Invoices. Placeholders: **`{C}`** counter with minimum width, **`{YY}`** year, **`{KDNR}`** customer number; free separators and letters. Month is possible, but the placeholder name was not given.
- **Reset: never / yearly / monthly**, chosen separately from the format.
- Examples: `0123` (`{C}`, width 4, start 1001), `200123` (`{YY}{C}`, yearly), `MER-200123` (`{KDNR}-{YY}{C}`).
- Advice: start high (for example `RE30001`) so a young firm does not show how few invoices it has written. Drafts get **no number until finalised**. Deleted numbers are logged, so gaps stay explainable. "MOCO ensures that no number can be assigned twice."
- Cost centers to DATEV KOST1/KOST2: the source is either the **project number** or a custom field on the project, invoice or expense. https://www.mocoapp.com/en/blog/860-accounting-cost-centres-for-datev-unternehmen-online **[verified]**
- Project numbers in MOCO are a project "identifier". Its auto-format: **[unverified]**.

### Clockodo (time tracking)
https://www.clockodo.com/en/api/projects/ **[secondary]**
- The project object has an optional **`number` field (string or null)**, set by the client on POST or PUT. It is free text: **Clockodo does not generate it.** Customers are referenced by internal ID. A customer number field: **[unverified]**.
- So Clockodo is a **consumer** of project numbers, and the app should write its own project number into `number`.

### HERO Software (craft)
- Public docs (Lead API) show only an internal numeric project `id`, nothing about number formats. https://hero-software.de/api-doku/lead-api **[verified: absence on that page]**
- HERO hands invoices to Lexware Office, so the invoice counter then lives in Lexware. https://www.lexware.de/partner/hero/ **[secondary]**
- HERO's own range settings: **[unverified]**.

### Craftnote, Projektron BCS, weclapp
- No public documentation on numbering found (Craftnote help returned 403; weclapp and Projektron searches returned nothing relevant). **[unverified]**

### Personio and DATEV payroll
- Personio generates a unique **Employee ID**. It can be copied into the "DATEV Personalnummer" attribute if employees are created in Personio first. If they are created in DATEV first, the DATEV number is entered by hand. Duplicate personnel numbers break the document sync. https://community.personio.com/integrations-workflows-75/auto-assign-of-datev-numbers-1575 **[secondary]**
- **DATEV LODAS: personnel number at most 5 digits; leading zeros are dropped.** A separate "betriebliche Personalnummer" allows up to 20 characters, but the 5-digit one is still required. https://www.datev-community.de/t5/Personalwirtschaft/Personalnummer-gt-5-Stellen-in-LODAS-Nachfolger-geplant/m-p/564903 **[secondary]**
- So: **the employee number belongs to payroll (tax advisor or DATEV).** The app stores it as an imported field and does not generate it, unless no payroll system exists.

### DATEV accounting (SKR03/SKR04)
- With 4-digit general ledger accounts, personal accounts have 5 digits: **debtors 10000–69999, creditors 70000–99999.** https://www.lexware.de/support/faq/faq-beitrag/000004706/ (length) and the Lexware range article above **[verified via Lexware]**. With 5-digit GL accounts (6-digit personal accounts) the ranges become 100000–699999 / 700000–999999. **[unverified]**
- **KOST1 / KOST2**: two cost dimensions on each booking line. Common use: KOST1 = department or cost center, KOST2 = project or cost object (Kostenträger). https://www.spendesk.com/de/blog/kostenstellen-datev/ ; https://norman.finance/de/hilfe-center/kostenstellen **[secondary]**
- Field length: a third-party exporter says **max. 8 characters**. https://help.pickware.com/en/articles/659648-store-your-cost-center-per-subshop-optional **[secondary; DATEV primary text not read — unverified]**
- Community practice: positional codes, such as 2 digits for building and 3 for trade. https://www.datev-community.de/t5/Betriebliches-Rechnungswesen/KOST-Systeme/m-p/260782 **[secondary]**

### Microsoft Business Central "No. Series" (reference model)
https://learn.microsoft.com/en-us/dynamics365/business-central/ui-create-number-series **[verified]**
- A **series code** (for example `S-INV`) has one or more **lines**. Each line has a **Starting Date**, Starting No., Ending No., Warning No., Last No. Used, **Increment-by No.** and **Allow Gaps in Nos.** The active line is chosen by date. A new line for 1 January gives a "yearly reset" without any token logic.
- **Default Nos.** (auto-assign) and **Manual Nos.** (user may type a number), set per series. With one series, Default on and Manual off, the next number fills in by itself.
- **Relationships**: several series for one record type (for example customers by template), and the user picks one.
- Gaps are not allowed by default for financial series. They are allowed for customers, quotes and similar.
- Max 20 characters. Copilot can suggest series. From BC 24 the code moved to a "No. Series" codeunit. Blank number → Default Nos. must be on; given number → Manual Nos. must be on. https://alguidelines.dev/docs/patterns/no-series/ **[secondary]**

### Odoo (token reference)
- Prefix and suffix interpolation: `%(year)s`, `%(y)s`, `%(month)s`, `%(day)s`, plus `%(range_year)s` and others that take the date of the **date range**. A reset needs "use subsequences per date range", and the plain `%(year)s` alone does **not** reset. Padding is a separate field. https://www.odoo.com/forum/help-1/document-sequence-numbering-which-restart-every-year-174405 **[secondary]**
- Lesson: **the reset period must be explicit and tied to the token in the format.** Odoo users regularly hit "year in prefix but counter not reset".

### Projectworks (project numbers, reference)
https://help.projectworks.com/knowledge/project-numbers **[verified]**
- Prefix (may contain dates, such as `2021-`), next number, minimum digits. Three structures: **global, per organisation, per customer** (customer-specific sequence, falling back to global). The number is put **in front of the project name**.

### SAP (PIKON)
https://www.pikon.com/de/blog/so-vergeben-sie-sinnvolle-projektnummern/ **[verified]**
- Warns against **heavily coded ("sprechende") numbers**: positional codes for company, division and type break after reorganisations. Keep attributes in fields, and keep the number a key plus a short prefix and counter.
- Warns against **forcing one number across project, sales order and invoice**: one project can have several orders (currencies, several customers). Link the records instead of sharing the number.

---

## 3. Typical schemes in practice

Formats seen and recommended (combined from the sources above; the examples are illustrative):

| Record | Typical forms | Notes |
|---|---|---|
| Project | `P-2026-014`, `26-014`, `2026-014`, `26014` | Year plus counter dominates in craft and design. The year is the **year the project was opened** and stays when the project runs into the next year. |
| Customer | `10023` (DATEV debtor range), `KD-10023` | Lexware forces 10000–69999. If the customer number equals the DATEV debtor account, the export is direct. |
| Supplier | `70001` | DATEV creditor range. |
| Quote (Angebot) | `AN-2026-0042`, `A26-042` | No legal rule. Revisions as suffix: `AN-2026-0042-2` or `/2`. |
| Order confirmation | `AB-2026-0042` | Often takes the quote's root number. |
| Delivery note | `LS-2026-0042` | Same. |
| Invoice | `RE-2026-0042`, `2026-0042`, `260042` | Legally bound. Partial and final invoices (Abschlags-/Schlussrechnung) use the **same** invoice range. |
| Cancellation / correction | `ST-2026-0003` or from the invoice range | See 1.1. |
| Cost center | `100` Verwaltung, `200` Planung/Büro, `300` Werkstatt, `400` Montage, `500` Fuhrpark; sub-centers `310` Zuschnitt, `320` Oberfläche | Hierarchy by leading digit. Controlling templates use 4 digits: 1000 Material, 2000 Fertigung, 3000 Verwaltung, 4000 Vertrieb, 2100 a sub-center. https://www.whk-controlling.de/wissen/kostenstellenplan-vorlage **[secondary]** Keep ≤ 8 characters for KOST1. |
| Employee | `1`–`99999` | Owned by payroll (DATEV LODAS 5 digits). |
| Time entry, absence | internal ID only | Nobody prints them. Show a sequence only if a user needs a reference (for example absence request `UA-2026-007`). |

**Document chain (Belegkette) with a shared root**: Lexware describes tracing quote → order confirmation → delivery note → invoice through "durchgehende Belegnummern". https://www.lexware.de/wissen/faktura-warenwirtschaft/auftragsabwicklung/ **[secondary]** Common pattern: the root is the project or job number (`2026-014`), and documents take type prefix plus root plus index (`AN-2026-014-1`, `AB-2026-014`, `RE-2026-014-01`). **Caution:** an invoice number built from the project number is still legal (unique, letters allowed; UStAE 14.5 Abs. 11 allows ranges per "property", here per project), but then each project is its own invoice range. That is allowed, but harder to check for gaps, and sevdesk and similar tools cannot hold it (one range only). Recommended: **invoices run in one company-wide range and carry the project number as a reference (BT-11), not inside the number.** Quotes and order confirmations may embed the project root freely.

**Folder and file names**: project number first, then a short name: `2026-014 Müller Küche/`, `RE-2026-0042 Müller.pdf`. Projectworks also puts the number in front of the name. The DATEV rules (no `.` `,` space) apply to the number, not to the folder name.

---

## 4. Several tools, several counters

### 4.1 Who owns which counter
Rule: **the system that legally issues the document owns its counter. All others store a copy as foreign key with origin.**

| Counter | Owner | Others |
|---|---|---|
| Invoice, cancellation, credit note numbers | The accounting/invoicing tool that sends the invoice (sevdesk, Lexware, MOCO) — **or** the app, if it issues invoices itself. Never both at once. | Store the issued number read-only with origin (`source: sevdesk`). |
| Customer / supplier number | The accounting tool if it enforces DATEV ranges (Lexware: 10000–69999). Otherwise the app, generating inside the DATEV range so the numbers stay compatible. | |
| Project number | **The app** (or the craft software if it is the leader). Tools such as Clockodo only receive it (`number` field, free text). MOCO can take it as an external project number. | Push into Clockodo `number`, MOCO, and invoices BT-11. |
| Quote / order confirmation / delivery note | Whoever writes the document. Often the same tool as invoices (sevdesk and Lexware number quotes too). | |
| Cost center | The tax advisor's chart in DATEV (KOST1/KOST2). The app mirrors it as a list, not a counter. | |
| Employee number | Payroll (DATEV LODAS / Personio). | Import. |

If two systems can create the same record type, **only one may be the counter**. The other must run with manual numbering (BC: Manual Nos. on, Default Nos. off), or must use its own distinct prefix so the two can never collide.

### 4.2 Import without collisions
Derived from the BC, Lexware and MOCO behaviour above; the rules themselves are design recommendations.
1. **Keep imported numbers exactly as they came** (string, with origin and import date). Never renumber issued invoices. That would break uniqueness and the DATEV open-item link.
2. **Continue from the highest**: after import, per range, set `next = max(parsed counter in this range's period) + step`. Parse with the range's own format. Imported values that do not match the format count as "foreign" and do not move the counter.
3. **Reserve**: when the user knows that another tool is still issuing in the same range (for example sevdesk keeps writing invoices while the app writes quotes), reserve a block (for example 0001–4999 for the other system, 5000+ for the app) or, better, **give each source its own prefix**.
4. **Prefix per source** for foreign records that keep living elsewhere, such as Clockodo-only projects without a number: show them with a source badge and leave them unnumbered (no invented number; unknown stays empty). Assign an app number only when the user adopts the record.
5. **Collision check on every assignment**: next candidate → skip if present in any known record of that type (Lexware does the same: "already used numbers are skipped").
6. **Manual override**: allowed for non-legal ranges at any time if the result is unique. For invoice ranges only before the document is issued. After issue the number is locked (Lexware locks customer numbers once documents exist).
7. **Assignment moment**: give a number at **finalising**, not at draft (MOCO). That avoids most gaps. Lexware gives one at draft and lets you reuse it by hand, which is worse.
8. **Gaps log**: when an assigned number is dropped (finalised then cancelled, or a draft number skipped), record the reason. That is the procedure documentation the GoBD expects.

---

## 5. Proposed token grammar (synthesis)

Covers what Lexware (`{JJ}{JJJJ}{MM}`), MOCO (`{YY}{C}{KDNR}`), Odoo (`%(year)s`, padding, date range) and BC (start, increment, date lines) offer, without exceeding them.

```
format    := (literal | token)+
token     := "{" name [":" arg] "}"
{YYYY} {YY}          year of the record's date (invoice date, project start)
{MM}                 month 01–12
{DD}                 day (rarely needed; Lexware has none)
{#}  {####}          counter; number of # = minimum width, zero-padded, grows beyond
{CUSTOMER}           customer number of the linked customer (MOCO {KDNR})
{PROJECT}            project number of the linked project (for quote/order chains)
{PARENT}             root number of the chain record (quote → order confirmation)
{REV}                revision/index within parent (1, 2, …)
literal              A–Z 0–9 - / (warn on . , space _ umlauts: DATEV Belegfeld 1)
```
Range settings (separate from the format, as in MOCO):
- `scope`: global | per customer | per project | per parent (BC "relationships", Projectworks per-client)
- `reset`: never | yearly | monthly. **Validate:** a reset of yearly needs `{YY}`/`{YYYY}` in the format, monthly needs `{MM}` too, and per-scope needs the scope token, otherwise refuse (avoids the Odoo/Papierkram duplicate trap).
- `start` (default 1; MOCO tip: start high), `step` (default 1; BC Increment-by)
- `assign`: on create | on finalise (default for legal documents)
- `manual`: allowed | allowed before issue | never
- `legal`: true for invoice/cancellation/self-billing: gaps logged, lock after issue, no reuse
- live **preview** of the next number (Lexware, BC)
- length check: warn > 20 characters (BC), error > 36 (DATEV); cost center ≤ 8 (KOST, unverified)

Default schemes (suggestion, all settings, nothing in code):
- Project: `{YY}-{###}` yearly → `26-014`
- Customer: `{#####}` global, start 10000, end 69999 → `10023`; Supplier start 70000
- Quote: `AN-{YYYY}-{####}` yearly; revision `-{REV}`
- Order confirmation: `AB-{PARENT}` (inherits the quote counter) or `AB-{YYYY}-{####}`
- Invoice: `RE-{YYYY}-{####}` yearly, legal, assign on finalise, project number to BT-11
- Cancellation: `ST-{YYYY}-{###}` yearly, legal (or same range as invoices; check with the tax advisor)
- Cost center: no counter; list of codes `100/200/300…` with parent, ≤ 8 characters
- Employee: imported from payroll; fallback `{###}` global
- Time entry / absence: internal ID; optional `UA-{YYYY}-{###}` for absence requests

---

## Sources (main)
- UStAE 14.5 (BMF): https://usth.bundesfinanzministerium.de/usth/2023/A-Umsatzsteuergesetz/IV-Steuer-und-Vorsteuer/Paragraf-14/ae-14-5.html
- Lexware Office number ranges: https://help.lexware.de/de-form/articles/548053-nummernkreise-einstellen-und-rechnungsnummern-vergeben
- Lexware year change: https://help.lexware.de/de-form/articles/548680-jahreswechsel-so-gehst-du-mit-rechnungsnummern-richtig-um
- Lexware customer numbers: https://help.lexware.de/de-form/articles/547885-wie-vergebe-ich-eine-kundennummer
- Lexware DATEV ranges: https://help.lexware.de/de-form/articles/548155-warum-sind-die-bereiche-fur-kunden-und-lieferantennummern-fest-definiert
- Lexware cancellation: https://help.lexware.de/de-form/articles/2112505-rechnungen-stornieren
- MOCO number ranges: https://www.mocoapp.com/en/blog/593-invoice-numbering-number-ranges-info-examples
- MOCO DATEV cost centres: https://www.mocoapp.com/en/blog/860-accounting-cost-centres-for-datev-unternehmen-online
- MOCO BT-11 / BT-13: https://www.mocoapp.com/en/blog/1073-new-standard-field-external-project-number-also-for-e-invoices
- Business Central No. Series: https://learn.microsoft.com/en-us/dynamics365/business-central/ui-create-number-series
- AL No. Series pattern: https://alguidelines.dev/docs/patterns/no-series/
- Clockodo projects API: https://www.clockodo.com/en/api/projects/
- sevdesk one range (via FAQ quote): https://github.com/Speicherstadt/haben/issues/1426
- DATEV Belegfeld 1 (Serviceinfo 1003221): https://www.datev.de/dnlexom/v2/content/documents/1003221/pdf
- DATEV LODAS personnel number: https://www.datev-community.de/t5/Personalwirtschaft/Personalnummer-gt-5-Stellen-in-LODAS-Nachfolger-geplant/m-p/564903
- Personio / DATEV numbers: https://community.personio.com/integrations-workflows-75/auto-assign-of-datev-numbers-1575
- KOST1/KOST2 meaning: https://www.spendesk.com/de/blog/kostenstellen-datev/
- KOST 8 characters (third party): https://help.pickware.com/en/articles/659648-store-your-cost-center-per-subshop-optional
- Cost center plan template: https://www.whk-controlling.de/wissen/kostenstellenplan-vorlage
- Projectworks project numbers: https://help.projectworks.com/knowledge/project-numbers
- PIKON project numbers (SAP): https://www.pikon.com/de/blog/so-vergeben-sie-sinnvolle-projektnummern/
- Odoo yearly reset: https://www.odoo.com/forum/help-1/document-sequence-numbering-which-restart-every-year-174405
- E-invoice required fields: https://e-rechnung-bund.de/en/faq/what-required-fields-need-to-be-taken-into-account/
- Audit and gaps: https://ecovis-kso.com/blog/betriebspruefung-hinzuschaetzung-rechnung/
- Papierkram reset: https://www.papierkram.de/aktuelles/wie-stelle-ich-den-von-mir-gewuenschten-rechnungsnummernkreis-ein/

## Open / unverified
- sevdesk exact placeholders, reset behaviour, and whether quotes and orders have separate ranges.
- HERO, Craftnote, Projektron and weclapp numbering settings (no public docs found).
- KOST1/KOST2 maximum length in DATEV's own field spec (8 is a third-party figure).
- Whether cancellations and corrections may run in a separate prefixed range (forums disagree; UStAE wording suggests yes).
- GoBD Rz. 77 as the exact place of the "unique voucher number" rule.
