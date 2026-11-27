# 09 — Scale, sync, roles: from 1 to 10,000 users without a cloud of our own

Research as of 27 Nov 2026. Labels: **[offiziell]** means vendor or statute text, **[sekundär]** means a law firm, a forum or a third party, **[unverifiziert]** means it was not confirmed in a primary source. Constraints this report works under: a native macOS app, no server of its own, the SaaS tools are the system of record, a small local store, alfa_earth as the file folder, secrets in the Keychain.

---

## 1. Local-first sync without a server of our own

### 1.1 CloudKit
- **Shared DB / CKShare:** a share has at most **100 participants**, and every participant needs an active iCloud account **[offiziell]**: https://developer.apple.com/documentation/cloudkit/ckshare. A public link (`publicPermission`) lets anyone with the URL join. Shared records sit in the owner's private database, in custom zones, and count against the **owner's iCloud storage** (https://developer.apple.com/documentation/cloudkit/shared-records, a forum thread on quota accounting: https://developer.apple.com/forums/thread/851999). A forum report describes `quotaExceeded` errors with family plans: https://developer.apple.com/forums/thread/772198.
- **Limits:** official per-user rate limits are not published. Throttles come back with a retry-after value, and `CKSyncEngine` honors them on its own (TN3162: https://developer.apple.com/documentation/technotes/tn3162-understanding-cloudkit-throttles). Old forum figures (40 req/s, 400 records/operation, 2 MB/request) are **[unverifiziert]**: https://developer.apple.com/forums/thread/808698.
- **Cost:** the private and shared DBs cost the developer nothing, because storage lands on the user's iCloud plan. The public DB scales with active users (dashboard "Telemetry > Usage").
- **Non-Apple users:** there is no native way in. CloudKit JS / Web Services do let web clients in, but only with an Apple account. A forum report says encrypted fields cannot be read over CloudKit JS **[unverifiziert]**: https://developer.apple.com/forums/thread/839408. Windows users, Entra-only accounts and Clockodo-only employees stay locked out.
- **Company accounts:** Managed Apple Accounts (Apple Business Manager) let the admin switch iCloud services on or off and limit collaboration to people inside the organization: https://support.apple.com/guide/apple-business-manager/axm171b3ee95/web.
- **Assessment:** fine for "one person, several Macs" (private DB) and for small teams in which everyone has an Apple account. CloudKit is Apple's server, not ours. That is acceptable under the principle, but it is a second store next to the sources.

### 1.2 iCloud Drive, OneDrive/SharePoint, Google Drive as a shared store
- **iCloud Drive folder sharing** needs macOS 10.15.4+ or iCloud for Windows 11.1+. Rights are "can edit" or "view only". Apple names no participant cap: https://support.apple.com/guide/icloud/mm59dd13d0be/icloud.
- **Microsoft Graph:** delta queries on drives exist. Throttling uses a token bucket and answers with 429 + Retry-After. The general Graph limits say, for example, 350 requests/10 s per app per tenant; SharePoint/OneDrive has its own limits ("Avoid getting throttled or blocked in SharePoint"): https://learn.microsoft.com/graph/throttling-limits.
- **Google Drive:** `changes.getStartPageToken` plus `changes.list` (the token does not expire), and `changes.watch` only sends "something changed" to a **public HTTPS webhook**: https://developers.google.com/workspace/drive/api/guides/manage-changes.
- **The core problem with sync folders:** they sync **files**, not records. Two clients writing the same file produce conflict copies ("file (conflicted copy)"). A SQLite file in a sync folder is a known corruption risk: WAL/SHM side files, no file locking across the sync. The SQLite docs warn against network filesystems: https://www.sqlite.org/useovernet.html.
- **What works:** **one file per record or per user per day** (append-only, JSON/NDJSON), each writer in its own sub-folder (`alfa_earth/<team>/<user>/…`). Readers merge. A single writer per file means no conflicts. This pattern carries alfa_earth documents and the assistant journal, but it does not carry a company-wide database.

### 1.3 CRDTs and local-first
- **Ink & Switch, "Local-first software" (Kleppmann, Wiggins, van Hardenberg, McGranaghan 2019).** Its seven ideals are: no spinners, multi-device, network optional, seamless collaboration, longevity, privacy, user ownership. https://www.inkandswitch.com/local-first/ (PDF: https://inkandswitch.com/essay/local-first/local-first.pdf). The authors later wrote that the ideals are not a sharp definition: https://powersync.com/blog/local-first-software-origins-and-evolution.
- **Automerge 3** cuts memory by more than 10x; the vendor's example went from 700 MB to 1.3 MB: https://automerge.org/blog/automerge-3/. A Swift binding exists (automerge-swift on the Rust core, plus automerge-repo-swift): https://forums.swift.org/t/introducing-automerge-enable-collaborative-asynchronous-syncing-for-your-data-structures/67985. **Yjs** is strong at text and sequences; benchmarks: https://github.com/dmonad/crdt-benchmarks.
- **Limits:** CRDTs merge structurally, but they do not decide *business* conflicts. Example: a team lead approves a time while the employee changes it. CRDTs keep tombstones and history, so documents grow. They need a transport anyway: a relay server, peer-to-peer or a sync folder. A report on a team that moved away from CRDTs to server-authoritative sync: https://www.powersync.com/blog/why-cinapse-moved-away-from-crdts-for-sync.
- **Assessment for alfa_os:** CRDTs only pay off for **app-owned shared documents** that are edited at the same time (notes, drafts). Time entries have a system of record (Clockodo and others), so they need no CRDT. What they need is "source wins + local outbox".

### 1.4 SQLite + change log
- Local **SQLite (GRDB)** in WAL mode with `synchronous=NORMAL`. GROUP BY gets faster with suitable indexes, and secondary indexes cost insert throughput, up to 5x in a microbenchmark: https://developer.android.com/topic/performance/sqlite-performance-best-practices, https://www.powersync.com/blog/sqlite-optimizations-for-ultra-high-performance.
- **Change-log pattern:** each local change becomes an `outbox` row (operation, entity, client UUID = idempotency key, base version, payload). Each incoming change becomes a `mirror` row with source ID, `time_last_change` and the source's ETag/version. SQLite's session extension (changesets) is another option: https://www.sqlite.org/sessionintro.html.

### 1.5 What breaks at 50, 500 and 10,000 users (shared store without a server)
| Size | Sync folder | CloudKit share | CRDT via folder |
|---|---|---|---|
| 50 | works with one writer per file; conflict copies show up when people edit shared files | works if everyone has an Apple ID; owner quota | works; documents grow |
| 500 | file count and listing times grow; Graph/Drive throttling; rights per folder hard to administer | **breaks**: 100 participants per share, and Windows or Entra-only users stay out | sync times grow; each client has to load every change |
| 10,000 | **breaks** as a database: no queries, no rights per record, no consistent snapshot | breaks | breaks; full replication on every client is a data-protection problem as well |

Conclusion: past about 50 users, **company-wide shared state belongs only in the sources**. alfa_os then reads per user, with per-user rights.

---

## 2. SaaS as the system of record

### 2.1 Polling vs. webhooks on a desktop client
- Webhooks need a **public HTTPS endpoint**. A Mac behind NAT does not have one, so true push without a server of our own is not possible. The options:
  1. **Polling** with incremental tokens where they exist (Asana sync token, Drive page token, Graph delta).
  2. A **customer-run relay**: the company's own Azure Function, Cloudflare Worker or n8n receives webhooks, and clients pull from it. That is "the customer's cloud", not ours, so the principle holds. Decision for the owner.
  3. **Webhook as a trigger only**: Clockodo itself recommends fetching the current data over the API after a webhook: https://www.clockodo.com/en/blog/automated-processes-with-webhooks/.

### 2.2 The sources in detail
| Source | Rate limit | Incremental | Webhooks | Deletes |
|---|---|---|---|---|
| **Clockodo** | not published; third party says about 60 req/min per key **[unverifiziert]** (https://jentic.com/apis/clockodo.com/clockodo) | **no** "modified since" filter; `GET /api/v2/entries` needs `time_since/time_until`; the entry carries `time_last_change` (https://www.clockodo.com/en/api/entries/); PostHog therefore syncs full-refresh only (https://posthog.com/docs/data-pipelines/sources/clockodo.md) | yes, create/update/delete per type (https://www.clockodo.com/fr/api/webhooks/) | only via webhook or window comparison |
| | Legacy endpoints switched off 1 May 2026, so use v2/v4 paths: https://www.clockodo.com/fr/blog/deprecation-of-legacy-api-endpoints-on-may-1-2026/ | | | |
| **Clockify** | paid: **50 req/s** (per add-on and workspace); new free workspaces: **30 req/hour per workspace** (https://clockify.me/help/getting-started/webhook-and-api-limitations) | no "updated since"; date window; forum mentions `/entities/deleted?type=TIME_ENTRY` with a 30-day default window **[unverifiziert]** (https://forum.clockify.me/t/api-how-to-retrieve-changed-or-deleted-time-entry/3580) | free: 3 per workspace; paid: 10 per user, max 100 per workspace | `TIME_ENTRY_DELETED` webhook; hard deletes are otherwise lost (https://support.fivetran.com/hc/en-us/community/posts/42307693020567) |
| **Asana** | free 150, paid **1,500 req/min per token**; 429 + Retry-After; concurrency limits too (https://developers.asana.com/docs/rate-limits) | **sync token** on `/events`: 100 events per resource, workspace events 1,000; expires after inactivity; 412 means re-crawl (https://developers.asana.com/docs/events, https://developers.asana.com/docs/workspace-events) | yes | the event stream carries "deleted" |
| **ClickUp** | per token by plan: Free/Unlimited/Business **100/min**, Business Plus 1,000/min, Enterprise 10,000/min; headers `X-RateLimit-Remaining/Reset` (https://developer.clickup.com/docs/rate-limits); report of a roughly 15-hour lockout once the limit is exceeded **[unverifiziert]** (https://feedback.clickup.com/feature-requests/p/api-reduce-15-hrs-suspension-after-hitting-rate-limit-of-100-min-in-business) | `date_updated` filter on tasks | yes | via webhook |
| **Personio** | v2 limits not documented; v1 said 2,000/min **[unverifiziert]**; where webhooks exist, "repeated polling is not permitted" (https://developer.personio.de/docs/event-driven-data-from-personio) | `/v2/attendance-periods` with filters | yes (v2) | webhook |

**Scale consequence:** rate limits mostly apply **per token**. If every user's client polls with **its own** token, load spreads naturally: 10,000 clients means 10,000 buckets. That is the big advantage of the "no server" architecture. One condition: polling is **scoped to the user's own data**, not "everyone loads everything". Where limits are counted per workspace (new free Clockify workspaces, possibly Clockodo), 10,000 clients polling can drain the shared bucket. Use backoff and jitter, poll rarely in the background (5–15 min), and poll often only for the visible view.

### 2.3 Patterns
- **Outbox + idempotency:** each local write gets a client UUID. If the source supports idempotency keys or external IDs, use them; otherwise look the entry up after a timeout before writing again ("did it arrive?"). Stripe's description of the pattern: https://stripe.com/blog/idempotency.
- **Three-way merge:** keep three states, *base* (the source's state when the user started editing), *local* and *remote*. A field changed on one side only is taken automatically. A field changed on both sides is a real conflict, which goes onto a card. The source wins by default and the local change is kept for undo, in line with the principle "sync previews and can be undone".
- **Tombstones:** sources without a delete feed (Clockodo, Clockify) need a **window comparison**: load the window again (for example the last 60 days, plus a monthly full window); an ID that is missing locally becomes a tombstone ("set aside", not deleted). Tombstones are kept at least as long as the source still allows changes.
- **Window strategy for "no modified-since":** the hot window is the current week (every few minutes), the warm window the current and previous month (hourly), the cold window older periods (on demand, or nightly in chunks). Back-dated corrections are caught through `time_last_change`.

---

## 3. Authorization

### 3.1 Models
- **RBAC** (roles carry rights) is the standard in all the tools. **ABAC** decides by attributes (department, location, "own record", amount visible). **ReBAC** decides by relations ("A leads team T, B is a member of T").
- **Google Zanzibar** (USENIX ATC 2019): relation tuples plus a check API, global consistency through "zookies": https://research.google/pubs/zanzibar-googles-consistent-global-authorization-system/. Open implementations: **OpenFGA** (https://openfga.dev) and **SpiceDB** (https://authzed.com/spicedb). Both are **servers** and write tuples to a database ahead of time.
- **Cedar** (AWS, open source): a policy language with RBAC, ABAC and ReBAC elements, evaluated **as a library, locally**. A Rust core, and FFI/WASM is possible: https://www.cedarpolicy.com, comparison: https://github.com/openfga/openfga-cedar-comparison, https://auth0.com/blog/rebac-abac-openfga-cedar/.
- **For alfa_os:** a Zanzibar server contradicts "no cloud of our own". If any engine at all, then a local one (Cedar-like, or a small evaluator of our own). It only governs **what alfa_os itself shows and offers**. Real data protection comes from the source: every client holds a **per-user token** (OAuth or the user's personal API key), and the source returns only what that person may see. **Never** hand out a shared admin key to clients; that would bypass the source's whole rights model.

### 3.2 How the tools define roles
- **Clockodo:** moving from fixed roles to **access groups** with freely defined rights per customer, project and service. New employees land in the "Employee" group: https://www.clockodo.com/en/blog/new-feature-access-groups/, https://support.clockodo.com/en/help-center/what-access-rights-do-my-employees-receive-when-they-join-the-company. A **team lead** sees employee reports, manages absences, approves change requests and analyzes project times, but can only edit times with the extra right "edit reports". The **absence manager** only handles leave: https://support.clockodo.com/en/help-center/what-are-the-responsibilities-and-rights-of-absence-managers-and-team-leaders. The **Änderungsantrag** (change request) is the audit-friendly path for corrections: https://www.clockodo.com/en/api/v2/worktimes/changerequests/.
- **Clockify:** Owner (only one; deletes the workspace, sets up SSO), Admin, Project Manager, Team Manager, Regular. **Who may see billable rates** is a workspace setting; project managers may only set rates when visibility is "Everyone": https://clockify.me/help/administration/user-roles-and-permissions/who-can-do-what, https://clockify.me/help/administration/user-roles-and-permissions/manager-role.
- **Personio:** rights **only through roles**, never per person. Roles can be assigned automatically through attribute filters (ABAC-like). Rights are set per profile section and attribute, and exports are limited to what the role may see: https://support.personio.de/hc/en-us/articles/360000038205-Permissions, https://support.personio.de/hc/en-us/articles/35246604125853.
- **Asana:** super admin, admin, member, guest; project rights Editor/Commenter/Viewer; granular RBAC via an add-on: https://help.asana.com/s/article/understanding-user-role-permissions, https://forum.asana.com/t/new-granular-rbac-permissions/1147024.
- **ClickUp:** one Owner, Admin, Member, Limited Member, Guest, plus custom roles that inherit from Admin/Member/Guest. "View time tracked by other users" exists as a role right only from Business Plus up: https://help.clickup.com/hc/en-us/articles/26603207201431, https://help.clickup.com/hc/en-us/articles/29754533547415.

### 3.3 Visibility per record, the common core
Three axes come up in every tool:
1. **Whose entries:** own | team (direct reports, groups) | everyone.
2. **Which fields:** times | descriptions | **money** (rates, revenue, cost). Money is a separate right everywhere (Clockify "who can see billable rates", Clockodo rights per customer/project, Personio per attribute).
3. **Which operation:** read | propose (change request) | approve | edit directly | export.

### 3.4 Stand-ins (Vertretung)
None of the tools researched shows a first-class "stand-in from–to" feature (the Clockodo, Clockify and Personio pages describe none). The usual workaround is a temporary role or group membership. For alfa_os: a stand-in is a **time-bounded relation** ("B stands in for A as team lead from 1 to 14 Dec") that alfa_os carries out **in the source** (add the group membership, remove it automatically at the end) and records in its journal. A stand-in gets no more than A had.

---

## 4. Enterprise

- **SSO for native apps:** OIDC/OAuth 2.0 with **PKCE** through the system browser (`ASWebAuthenticationSession`), RFC 8252 "OAuth for Native Apps": https://www.rfc-editor.org/rfc/rfc8252. SAML is meant for browsers; a native app uses it at most indirectly, through the SaaS tool's web login. On Entra-managed Macs, **Platform SSO** and the **Enterprise SSO plug-in** give silent sign-in. Apps outside MSAL are enabled through a bundle-ID list (`Enable_SSO_On_All_ManagedApps`): https://learn.microsoft.com/entra/identity-platform/apple-sso-plugin, https://learn.microsoft.com/intune/device-configuration/settings-catalog/configure-platform-sso-macos.
- **SCIM** is **push from the IdP to a SCIM server**; Entra runs a cycle about every **40 minutes** for custom apps, and the interval cannot be shortened (only "provision on demand"): https://learn.microsoft.com/en-us/answers/questions/902409/. **Without a server of our own, alfa_os cannot be a SCIM target.** The way out: the **sources** get SCIM (Personio, Asana Enterprise and ClickUp Enterprise offer it; check Clockodo and Clockify per plan), and alfa_os **reads** groups and users from them or from the directory.
- **Entra / Google Workspace groups as teams:** reading with the user's delegated token works: Microsoft Graph `GET /me/memberOf` or `/groups/{id}/members` (group read rights may need admin consent), Google Admin SDK Directory API `groups`/`members` (needs admin rights or domain-wide delegation, hence a matter for the admin client). Group membership is a **suggestion** for alfa_os teams; the binding team lives in the time-tracking source (Clockodo team leads, Clockify user groups).
- **MDM deployment on macOS:** distribute as a signed and notarized `.pkg` through Intune, Jamf or Kandji, or through Apple Business Manager (Apps and Books) if the app is in the App Store. **Managed app configuration** on the Mac is a configuration profile for the app's preference domain; values land in `/Library/Managed Preferences/` and appear in `UserDefaults`. A forced payload cannot be changed by the user; `UserDefaults.objectIsForced(forKey:)` checks for that. Sandboxing can get in the way: https://support.apple.com/guide/mdm/mdm9abbdbe7/web, https://developer.apple.com/documentation/devicemanagement/managedpreferences, https://developer.apple.com/forums/thread/656370. This is how company settings go out centrally: which sources, tenant IDs, alfa_earth path, pack, whether model calls are allowed. Secrets do **not** go into the profile; they go into the Keychain, through user login or a certificate payload.

---

## 5. Compliance (Germany/EU)

### 5.1 GDPR
- **Art. 5:** purpose limitation, data minimization, **storage limitation** (a local cache counts too) and integrity. **Art. 6:** legal basis, for time recording mainly (1)(c), the legal duty under ArbZG/ArbSchG/MiLoG, plus (1)(b) and (1)(f). **Art. 25:** privacy by design and by default, so the default view shows only one's own data. **Art. 30:** records of processing, kept by the employer. **Art. 32:** security (FileVault, Keychain, encryption, access control). **Art. 35:** DPIA. **Art. 88:** opening clause for employment, under which a **works agreement** can be a legal basis. Text: https://eur-lex.europa.eu/eli/reg/2016/679/oj.
- **§ 26 BDSG after the CJEU ruling of 30 Mar 2023, C-34/21:** the case concerned the almost identical § 23 HDSIG. A general clause that only repeats the GDPR is not a "more specific rule" under Art. 88. The prevailing view is that § 26(1) sentence 1 BDSG **can no longer serve as a stand-alone basis**; processing rests on Art. 6(1)(b)/(c). § 26(1) sentence 2 (detecting crimes) and § 26(2) (consent) are seen as possibly still valid: https://cms.law/de/deu/legal-updates/eugh-keine-generalklauseln-im-beschaeftigtendatenschutz, https://www.gleisslutz.com/de/know-how/unanwendbarkeit-nationaler-generalklauseln-des-beschaeftigtendatenschutzes, the Hessian supervisory authority's handout: https://datenschutz.hessen.de/sites/datenschutz.hessen.de/files/2023-05/handreichung_beschaeftigtendatenschutz_eugh-urteil.pdf.
- **Beschäftigtendatengesetz (employee data act):** BMAS/BMI draft of 8 Oct 2024, which stalled when the coalition broke up. The new coalition put it back on its agenda in 2025 (lobby register RV0019528). **Not passed** as of Nov 2026 **[unverifiziert: no current cabinet decision found]**: https://www.heuking.de/de/news-events/newsletter-fachbeitraege/artikel/referentenentwurf-des-beschaeftigtendatengesetzes-beschdg-neue-regelungen-fuer-den-einsatz-von-kuenstlicher-intelligenz-im-arbeitsverhaeltnis.html, https://background.tagesspiegel.de/digitalisierung-und-ki/monitoring/schwarz-rot-wagt-neuen-anlauf-fuer-beschaeftigtendatengesetz.

### 5.2 Duty to record and retention periods
- **CJEU C-55/18 (CCOO, 2019):** member states must require a system that records working time. **BAG 13 Sep 2022, 1 ABR 22/21:** under § 3(2) no. 1 ArbSchG, employers must already record the **start and end** of daily working time. The works council has **no right to initiate** the "whether", but it does co-determine the "how" (§ 87(1) no. 7 BetrVG): https://www.bundesarbeitsgericht.de/entscheidung/1-abr-22-21/, https://www.haufe.de/id/entscheidung/bag-beschluss-vom-13092022-1-abr-2221-HI15467055.html.
- **§ 16(2) ArbZG:** record working time beyond 8 hours on workdays, keep the records **at least 2 years**: https://www.gesetze-im-internet.de/arbzg/__16.html.
- **ArbZG reform:** a BMAS draft became public in June 2026: working time **in principle electronic**, an exception for firms with **≤ 10 employees**, transition periods, plus a planned switch to a **weekly** maximum. The cabinet package of 18 Nov 2026 (dismissal protection, fixed-term contracts, Sunday work) **contains no ArbZG change** according to the government page; the ArbZG reform is still pending: https://www.bundesregierung.de/breg-de/aktuelles/arbeitsrechtspaket-kabinett-2461564, https://www.freshfields.com/de/unser-denken/briefings/2026/06/ruckschritt-bei-der-arbeitszeitreform, https://www.deel.com/de/blog/arbeitszeiterfassung-pflicht-bmas-entwurf/.
- **§ 17 MiLoG:** for marginal employment and the industries in § 2a SchwarzArbG, record start, end and duration **by the 7th day** after the work, keep **at least 2 years**: https://www.gesetze-im-internet.de/milog/__17.html.
- **Tax law / GoBD:** under **BEG IV** (Fourth Bureaucracy Relief Act), **booking vouchers have been kept 8 years instead of 10 since 2025** (§ 147(3) AO, § 257(4) HGB). Books, inventories and balance sheets stay at 10 years; commercial and business letters at 6 years: https://www.haufe.de/steuern/gesetzgebung-politik/viertes-buerokratieentlastungsgesetz_168_613390.html, https://www.iww.de/pfb/steuern-und-recht-aktuell/abgabenordnung-verkuerzung-der-aufbewahrungsfrist-fuer-buchungsbelege-n163275. So the "GoBD 6/10 years" in the brief is out of date and is now **6/8/10**. Time records are tax-relevant once they underlie **invoices** (billed project hours) or **payroll**. The payroll account under § 41 EStG is kept 6 years **[check against the statute]**. The periods run from the end of the calendar year and are extended while a tax assessment is still open (§ 147(3) sentence 5 AO).
- **GoBD immutability:** changes must stay traceable (original value, who, when). The current GoBD (BMF letter, as amended 2024/2025): https://www.bundesfinanzministerium.de/Content/DE/Downloads/BMF_Schreiben/Weitere_Steuerthemen/Abgabenordnung/AO-Anwendungserlass/2019-11-28-GoBD.html. Consequence: the **source** holds the legally relevant record and its change log (Clockodo change requests, Clockify audit log). alfa_os never deletes or overwrites anything in the source without that path, and it keeps a **local journal of its own write operations** (append-only, with hash chaining if wanted) as supporting evidence.

### 5.3 Works council
- **§ 87(1) no. 6 BetrVG:** co-determination over technical equipment that is **objectively suitable** to monitor behavior or performance. There is no minimum threshold, and evaluating manually collected data counts too (BAG 1 ABR 24/92). An electronic time-recording system is such equipment (LAG Hamm 7 TaBV 79/20): https://www.hensche.de/lag-hamm-initiativrecht-des-betriebsrats-bei-der-einfuehrung-einer-elektronischen-zeiterfassung-lag-hamm-urteil-vom-27.07.2021-7-tabv-79-20.html, https://www.dr-datenschutz.de/mitbestimmungsrecht-des-betriebsrats-auch-bei-zeiterfassung-mit-excel/.
- **For alfa_os:** every evaluation across people (team views, rankings, assistant summaries about employees) is subject to co-determination. A **works agreement** is the usual form, and it can serve as the Art. 88 legal basis. That is why visibility, evaluations and model use must be **switchable per company in settings**: a settings layer, not code.

### 5.4 DPIA and processors
- **DPIA (Art. 35):** state "must lists" (for example Berlin and Hamburg for the private sector) name systematic monitoring of employees: https://datenschutz-hamburg.de/fileadmin/user_upload/HmbBfDI/Datenschutz/Informationen/DSFA_Muss-Liste_fuer_den_nicht-oeffentlicher_Bereich_-_Stand_17.10.2018.pdf. Plain time recording usually needs no DPIA. Performance evaluation, location data or **AI evaluation** of employee data likely does. Lower Saxony FAQ on time-recording data (Nov 2024): https://www.lfd.niedersachsen.de/download/219477/.
- **Processing on behalf (Art. 28):** the SaaS providers (Clockodo, Clockify, Personio, Asana, ClickUp) are **processors of the employer**, each with its own data processing agreement. **alfa_os as local software without a server of its own is not a processor**, because no data passes through us. That is a strong selling point and must stay true; telemetry and crash reports carry no personal data. **Exception:** if the assistant sends employee data to a model provider, that provider is a processor (data processing agreement, possible third-country transfer). That has to be a company setting.
- **Local copies:** a team lead's Mac holds team data, so the cache is part of the processing record (Art. 30). It needs FileVault (enforceable through MDM), a purge rule (Art. 5(1)(e)) and remote wipe through MDM.

---

## 6. Performance and volume

**Assumption:** 220 workdays, 4–8 entries per person per day (project times plus working time).
| Users | Entries/year | Over 10 years | SQLite size per year (about 400–600 B per row incl. indexes) |
|---|---|---|---|
| 1 | ~1,000–1,800 | ~15k | < 1 MB |
| 50 | ~50k–90k | ~0.9 M | ~50 MB |
| 500 | ~0.5–0.9 M | ~9 M | ~0.5 GB |
| 10,000 | **~9–18 M** | ~90–180 M | **~5–10 GB** |

- **Who holds what locally:** an employee holds only their own data (KB to MB). A team lead holds their team, typically 5–50 people (up to about 100k rows per year). A controller or admin of 10,000 people would need GB-sized volumes plus an initial load: about 18 M entries at 1,000 per page is roughly 18,000 requests, which takes **6 minutes** at 50 req/s (Clockify) and **5 hours** at about 60/min (Clockodo, **[unverifiziert]**). Practical only as a scheduled, resumable background job; better is to use the **source's own reports and aggregate endpoints** (Clockodo, for example, has aggregating endpoints such as entrygroups: https://www.clockodo.com/en/api/entrygroups/).
- **Query patterns:** (a) "my week": index `(user_id, start)`. (b) "team month by project": `(team_id/user_id, start, project_id)`. (c) "budget": per project, summed. (d) "overtime account": running sums per person. Precomputed **daily totals per (user, day, project)** shrink 18 M rows to a few million and make month and year views fast. Recompute them when a mirror row changes.
- **SQLite capacity:** an aggregate over 1 M rows takes about 100 ms in tuned WAL mode (benchmark from https://docs.rs/crate/sqlrite-engine/0.9.1/source/docs/benchmarks.md). Columnar engines (DuckDB) are about 60x faster at analytics. For the rare 10,000-person evaluation, a DuckDB file in the admin client could be an option. The everyday client needs no columnar engine.

---

## Empfohlene Architektur (recommended architecture)

**Constant across all tiers (machine):**
- **Sources are the system of record.** Each client signs in **with the user's own identity** (OAuth/PKCE or a personal API key in the Keychain), so the source's rights take effect without extra work.
- A local **SQLite store** in four parts: `mirror` (source data with source ID, version, `time_last_change`, origin), `outbox` (pending writes, client UUID, base version), `journal` (append-only record of its own actions, undo), and `aggregates` (daily totals).
- **Sync engine per source:** a token feed where one exists (Asana events, Graph/Drive delta); otherwise hot, warm and cold windows plus tombstones. Respect 429/Retry-After, jitter, background scheduling.
- **Conflicts:** three-way merge per field; the source wins; the local change stays as an undo or proposal card. Write through the source's correction path (Clockodo change request) where one exists.
- **Visibility** in the app follows a local policy (a Cedar-like evaluator): `whose × fields (money!) × operation`. It may **narrow** what the source returns, never widen it. Rules come from settings or the pack, not from code.
- **alfa_earth** holds documents only, one writer per file (`<user>/…`). No database in sync folders.

**Tier 1: 1 user**
- Mirror plus outbox locally, polling in the foreground. Multiple Macs: settings and assistant notes optionally through the **CloudKit private DB** (CKSyncEngine) or simply alfa_earth in iCloud Drive. No team, no role model, the app shows "own" only.
- Compliance: the user is often self-employed; GoBD periods matter for invoices (8 years), and the source keeps them.

**Tier 2: 5–50 users**
- Teams and roles are **read from the source** (Clockodo access groups and team leads, Clockify user groups, Personio roles) and mapped onto alfa_os's three axes. No separate role model of our own.
- Shared app-owned things (team notes, packs, settings templates) live as files in a **shared alfa_earth folder** (SharePoint/OneDrive/Drive/iCloud), one writer per file. Company settings are a file that only admins may write (folder rights).
- Team leads hold their team's mirror locally (≤ 100k rows per year). Stand-ins are run as a time-bounded group membership in the source.
- Start: a works agreement if there is a works council, and records of processing. alfa_os supplies a template for both (pack).

**Tier 3: 50–500 users**
- **Deployment and configuration through MDM:** a `.pkg` plus a managed-preferences profile (sources, tenant, alfa_earth path, allowed models, visibility defaults, forced). SSO through Entra/Google OIDC; Platform SSO / Enterprise SSO plug-in for silent sign-in.
- **Teams from the directory:** Entra/Google groups as suggestions, read through Graph/Admin SDK. The source stays binding, and SCIM goes to the **sources**, not to us.
- **Push:** polling with per-user tokens carries this tier. Where it is too slow, offer a **customer-run relay** for webhooks (Azure Function/Worker in the customer's tenant, a small open-source template). **Decision for the owner.**
- Shared folders reach their limits for company-wide app state: only settings, packs and documents stay in alfa_earth. Anything that has to be shared and queried as a record belongs in a source (for example a note as a comment in Asana/ClickUp).
- Compliance: a DPIA as soon as the assistant evaluates employee data. FileVault and a purge rule for local caches enforced through MDM.

**Tier 4: 500–10,000 users**
- What changes: **nothing in the client architecture, but a lot in the operating model.** Every client stays scoped to "own plus team". No client mirrors the whole company.
- **Evaluations across thousands of people** come from the **sources' report and aggregate endpoints**, or from an **admin profile** that loads resumably overnight (GB-sized volumes, possibly DuckDB). Optionally from a data warehouse the customer runs (Fivetran and similar connectors exist for Clockodo/Clockify), which alfa_os reads. It stays the customer's infrastructure.
- **Rate-limit hygiene** becomes mandatory: per-workspace limits (Clockodo **[unverifiziert]**, Clockify free) do not survive 10,000 clients polling naively. Use central settings for poll intervals (MDM), jitter, ETag/If-Modified-Since where available, and the relay as the default recommendation.
- **Rights:** more than three axes are not needed, but there are more attributes (location, cost center, company code) as ABAC conditions from Personio or the directory. Money visibility is strictly per role. Stand-ins become a workflow (request, approval in the source, automatic expiry).
- **Compliance:** a works agreement per business, possibly with the group works council; documented DPIA; data processing agreements with every source and model provider; deletion concept per data class (mirror: delete after the period of use or on leaving; journal: as long as the evidence purpose lasts, at least 2 years under ArbZG/MiLoG, 8 years where invoice-relevant). The ArbZG reform (electronic recording, weekly maximum) is pending, so recording rules belong in **settings**, not code.
- **Limit of the "no server" principle:** the only places where a server would really help are webhook receipt, SCIM receipt and company-wide evaluation. All three can be served by **customer-run building blocks** (a relay, the sources' SCIM, the customer's warehouse), so the principle holds.
