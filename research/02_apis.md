# 02 — APIs of time-tracking, HR-absence and adjacent tools

Research for a native macOS app (Swift, no backend of its own, secrets in Keychain) that connects to 15–20 tools through one connector layer. Researched November 2026 from official docs where reachable.

**Confidence tags** used throughout:
- **[V]** verified in the official docs, or in a vendor-maintained SDK, during this research.
- **[K]** from prior knowledge or third-party sources. It is plausible, but check it before building.
- **[?]** no public docs found. Ask the vendor.

---

## 0. Findings that shape the architecture

1. **Webhooks barely help a backend-less app.** Every webhook system found (Clockodo, Clockify, Toggl, MOCO, Everhour, Personio, Factorial, Hubstaff, awork, ClickUp, Asana, monday, Timely, Graph, Google push) needs a public HTTPS receiver. A Mac app without a server cannot receive them. **The default is polling with incremental cursors.** Webhooks become an optional upgrade only if a relay is ever added. A relay would be a cloud of ours, so it is out under the current principles.
2. **Incremental-sync primitives differ a lot:**
   - Real delta tokens: Google `syncToken`; Graph `@odata.deltaLink`; Jira `worklog/updated?since=` plus `worklog/deleted`.
   - `updated_after` / `updated_since` filters: MOCO, Harvest, Personio v2, Teamwork, Toggl `since`.
   - Date-window re-reads only, comparing `time_last_change`: Clockodo, Kimai, Papershift, Everhour.
   - The connector layer needs a per-connector **ChangeStrategy** enum: `deltaToken`, `updatedSince`, `windowRescan`.
3. **Auth splits three ways:**
   - **(a) OAuth 2 with PKCE for public clients.** Fits a native app cleanly: Everhour (OAuth 2.1 + dynamic registration), Factorial, awork, Hubstaff, Asana, Google, Microsoft, Timely (has `/oauth/authorize/native`), DATEV (OIDC).
   - **(b) OAuth that needs a client secret.** A secret shipped in an app is not secret, so prefer a personal token there: Harvest, ClickUp, Tempo, Jira 3LO, Teamwork, monday.
   - **(c) Key or token only:** Clockodo, Clockify, Toggl, MOCO, Kimai, TimeCamp, Timing, Papershift, Personio (client credentials), TimeTac (client credentials), Jibble (client credentials), HERO, sevdesk, Lexware.
   - **The common denominator is "user pastes key, app stores it in Keychain".** Add OAuth-PKCE where available, because it is nicer.
4. **Rate limits are tight on cheap plans:**
   - Clockify Free: 30 requests per hour.
   - Toggl Free: 30 requests per hour; `/me` is always capped at 30 per hour.
   - Timing: 500 requests per hour.
   - Lexware: 2 requests per second.
   - A shared **token-bucket per connector-account**, with budgets set in settings rather than code, is mandatory. Bulk endpoints should be preferred where they exist.
5. **"Time" means three different things**, and the model must keep them apart:
   - **Project time** (Clockodo entries, Harvest, Toggl, MOCO activities, Jira worklogs).
   - **Attendance or work time** (Clockodo workTimes, MOCO presences, Personio attendance periods, Factorial shifts, Papershift working sessions, Everhour timecards).
   - **Planned or calendar time** (Google, Graph, EventKit, ICS).
6. **Absence and HR data come in three shapes:**
   - Approval-stateful requests: Personio, Factorial, Clockodo `status` 0–4, Hubstaff, Jibble, Everhour.
   - Day-grids: MOCO schedules with am/pm halves.
   - Balances and quota: Clockodo holidaysQuota/holidaysCarry/overtimeCarry, Factorial allowances, Hubstaff time-off balances, Everhour allocations, Personio v1 balance.

---

## 1. Capability matrix

Legend:
- **RW** = read and write. **R** = read only. **–** = not available. **(p)** = partial or limited. **?** = unknown.
- **Timer**: native running-timer start/stop through the API.
- **Hook**: webhooks exist, which still needs a public receiver.
- **Auth**:
  - PKCE = OAuth 2 with PKCE, usable by a native public client.
  - OAuth-S = OAuth that needs a client secret.
  - CC = OAuth client credentials (machine key pair).
  - Key = API key or personal token.

| # | Connector | Entries | Timer | Customers | Projects | Tasks/Services | Users/Teams | Absences | Holidays | Target hrs / work model | Balances | Approval | Hook | Auth | Conf. |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | **Clockodo** | RW (v2 entries, lumpsum) | ✓ (v2/clock) | RW (v3) | RW (v4) + subprojects | RW services (v4), lumpSumServices | RW users v3, teams v3 | RW (v4, 15 types, status) | RW nonbusinessDays/Groups | RW targethours | holidaysQuota, holidaysCarry, overtimeCarry, overtimeReductions | absences status; workTimes changeRequests approve/decline | ✓ (limited count) | Key (+ app header) | V |
| 2 | Clockify | RW | ✓ (open entry / PATCH end) | RW | RW | RW tasks, tags | RW users, groups | RW time-off requests | RW holidays | (p) capacity / workday settings | RW policies/balances | ✓ approval-requests | ✓ (≥3) | Key / add-on token | V |
| 3 | Toggl Track v9 | RW | ✓ (duration −1, PATCH stop) | RW | RW | RW tasks, tags | R/W ws users, groups | – | – | – | – | (p) Premium approvals | ✓ (1–3 per ws) | Key (Basic) | V/K |
| 4 | Harvest v2 | RW | ✓ (restart/stop) | RW | RW | RW tasks (+ assignments) | RW users, roles | – | – | (p) weekly_capacity | – | (p) approval via UI | – | OAuth-S / PAT | V/K |
| 5 | Everhour | RW (time records, seconds) | ✓ | RW | RW | RW tasks | R users | RW time-off (schedule) | ? | (p) timecards / policy | RW allocations | (p) timesheets | ✓ | PKCE (OAuth 2.1 + DCR) / Key | V |
| 6 | MOCO | RW activities (+ presences) | ✓ (start/stop_timer, same day) | RW companies | RW | RW project tasks, tags | RW users, units | RW schedules (absence codes 1–5, am/pm) | (p) code 2 = public holiday | RW employments (am/pm pattern) | RW user holidays, work-time adjustments | (p) absence/holiday requests (hooks) | ✓ | Key | V |
| 7 | Kimai 2 (self-hosted/cloud) | RW timesheets | ✓ (active, stop, restart) | RW | RW | RW activities, tags | RW users, teams | RW via Controlling plugin | RW public holidays (plugin) | (p) contract (plugin/core) | plugin | (p) | – (events only) | Key (Bearer) | V/K |
| 8 | TimeCamp | RW (v3 time-entries) | ✓ (`/timer` action) | (p) | RW (tasks = projects tree) | RW tasks, tags | R users, groups | (p) away/attendance v3 | ? | ? | ? | ? | ? | Key | K |
| 9 | Timely | RW hours | ✓ (`hours/{id}/start/stop`) | RW | RW | labels | RW users, teams, capacities | – | – | RW capacities, day_properties | – | ✓ hours states, timesheet submit | ✓ | PKCE-capable OAuth (native authorize) | V |
| 10 | Tempo (Jira) v4 | RW worklogs | – | (p) accounts/customers | (Jira projects) | (Jira issues), work attributes | R teams | (p) via holiday schemes / plans | R holiday schemes | R workload schemes, user-schedule | – | ✓ timesheet-approvals | (p) ? | OAuth-S / Key token | K |
| 11 | Jira Cloud worklogs | RW worklogs | – | – | R projects | R issues | R users | – | – | – | – | – | ✓ (apps/admin) | Key (email + token) / OAuth-S 3LO | K |
| 12 | ClickUp | RW time entries | ✓ (start/stop, running) | – | (spaces/folders/lists) | RW tasks, tags | R members, groups | – | – | – | – | – | ✓ | Key (`pk_`) / OAuth-S | V |
| 13 | Asana | RW time tracking entries | – | – | R/W projects | R/W tasks, time tracking categories | R users, teams | – | – | – | – | (p) | ✓ | PKCE / PAT | V |
| 14 | monday.com | R + create (time tracking column) | (p) read running; no API start/stop | – | (boards) | (items) | R users, teams | – | – | – | – | – | ✓ | Key / OAuth-S (GraphQL) | V |
| 15 | **Personio** | RW attendance periods (v2) | – | – | RW projects (v2) | – | R persons (v2), legal entities | RW absence periods (v2) | – | (p) work schedule on person [K] | R (v1 balance) [K] | status filters | ✓ (v2) | CC | V |
| 16 | **Factorial** | RW shifts, worked time, project time records | (p) clock-in/out, open shifts | – | RW projects, subprojects | RW project tasks | R employees, teams, locations | RW leaves, leave types | RW company holidays | RW work schedules | RW allowances, allowance stats | ✓ overtime requests, edit-timesheet requests | ✓ | PKCE (public client) / Key | V |
| 17 | Papershift | RW working sessions (+ confirm) | (p) actions (beta) | – | – | – | R users, locations | RW absences | ? | – | R vacation entitlements | ✓ confirm | ? | Key (add-on) | V/K |
| 18 | TimeTac | RW timeTrackings (v4) | (p) checkpoints / start | – | RW projects/tasks | RW tasks | R users, departments | RW (absence resources) [K] | R public holidays [K] | R time accounts [K] | [K] | [K] | ✓ | CC | K |
| 19 | clockin | ? (REST API exists) | ? | ? | ? | ? | ? | ? | ? | ? | ? | ? | ? | ? | ? |
| 20 | Crewmeister | R stamps, bookings (v3) | (p) stamps | – | (p) | – | R users | R (bookings origin ABSENCES) | ? | R working-time models [K] | R time accounts [K] | ? | ? | user login → token [K] | K |
| 21 | HERO Software | (p) logbook / time via GraphQL schema | ? | RW customers | RW projects | (p) | ? | – | – | – | – | – | ? | Key (on request) | V/K |
| 22 | awork | RW time entries (+ setbilled) | ✓ (start/pause/resume/stop) | RW companies | RW | RW tasks, type of work | RW users, teams | RW absences | RW absence regions | (p) workload | – | – | ✓ | PKCE / Key | V |
| 23 | Teamwork.com | RW time (v3) | ✓ (timers) | RW companies | RW | RW tasks, tags | R people, teams | (p) unavailable times [K] | – | (p) workload [K] | – | (p) | ✓ | Key (Basic) / OAuth-S | V/K |
| 24 | Hubstaff v2 | RW time entries, activities (R) | (p) via desktop app; timers webhook | RW clients | RW | RW tasks / global todos | R members, teams | RW time-off requests | R holidays | R attendance schedules/shifts | R time-off balances | ✓ timesheets, manual-time requests | ✓ | PKCE / PAT (refresh) / org token | V |
| 25 | Jibble | RW time entries (In/Out) | ✓ (clock in/out) | (p) clients | RW projects | RW activities | R people, groups | RW time-off requests | ? | (p) work schedules | R leave balance | ✓ time-off status | ? | CC | K |
| 26 | Timing (macOS) | RW time entries | ✓ (start/stop/running) | – | RW projects (hierarchy) | – | R teams, members | – | – | – | – | – | – | Key (Bearer) + AppleScript locally | V |
| 27 | Google Calendar | RW events | – | – | – | – | – | (p) OOO events | (p) holiday calendars | – | – | – | push (HTTPS) | PKCE (installed app, loopback) | K |
| 28 | MS Graph calendar | RW events | – | – | – | – | – | (p) showAs=oof | – | (p) mailbox working hours | – | – | ✓ (HTTPS) | PKCE (MSAL public client) | V/K |
| 29 | Apple EventKit | RW events, reminders | – | – | – | – | – | – | (p) subscribed holiday cals | – | – | – | EKEventStoreChanged (local) | TCC permission | K |
| 30 | CalDAV / ICS | RW (CalDAV) / R (ICS) | – | – | – | – | – | – | (p) holiday ICS feeds | – | – | – | – (ctag/etag/sync-token) | Basic / app password | K |
| 31 | DATEV LODAS / LuG | W only (export file / Lohnimportdatenservice) | – | – | – | wage types (Lohnarten) | personnel no. (PNr) | W (absence wage types / days) | – | – | – | – | – | OIDC + PKCE (online API), or file hand-over | V/K |
| 32 | sevdesk | W invoices from time (+ R contacts) | – | RW contacts | – | R parts/services | – | – | – | – | – | – | – | Key (raw header) | K |
| 33 | Lexware Office (lexoffice) | W invoices/quotations (+ R contacts) | – | RW contacts | – | R articles | – | – | – | – | – | – | ✓ event subscriptions | Key (Bearer) / partner OAuth | V |

---

## 2. Connector details

### 2.1 Clockodo (top priority) [V]
- **Base URL:** `https://my.clockodo.com/api/`.
- **Versions are per resource.** Legacy unversioned paths were **removed on 1 May 2026**. Current paths (official deprecation table plus the `@peerigon/clockodo` SDK, which is maintained with Clockodo):
  - **Entries:** `v2/entries` (GET list needs `time_since` and `time_until`; POST/PUT/DELETE `v2/entries/{id}`), `v2/entrygroups` (bulk edit/delete by group), `v3/entriesTexts`.
  - **Clock / running timer:**
    - `GET v2/clock` returns the running entry.
    - `POST v2/clock` starts it.
    - `PUT v2/clock/{entriesId}` changes the duration.
    - `DELETE v2/clock/{entriesId}` stops it.
  - **Favorites:** `v2/favorites/{id}/start`.
  - **Master data:** `v3/customers` (+ `countProjects`), `v4/projects` (+ `v4/projects/reports`, `v3/projects/{id}/setBilled`, `v2/projects/{id}/createNextInterval`), `v3/subprojects`, `v4/services`, `v4/lumpSumServices`, `v4/rates` (+ `default`).
  - **People:** `v3/users`, `v4/users/me` (incl. `target_hours_default[weekday]`), `v3/teams`. Access: `v2/accessGroups/*`, `v2/individualUserAccess/*`, `v2/users/{id}/access/*`.
  - **HR:**
    - `v4/absences`.
    - `targethours` (unversioned, still in the SDK).
    - `v2/holidaysQuota`, `v3/holidaysCarry`, `v3/overtimeCarry`, `v3/overtimeReductions`.
    - `v2/nonbusinessDays`, `v2/nonbusinessGroups`, `v3/usersNonbusinessGroups`, `v2/usersNonbusinessDays`.
    - `userreports` (unversioned).
  - **Work times:** `v2/workTimes` (GET), `v2/workTimes/changeRequests` (GET/POST/DELETE), `v3/workTimes/changeRequests/{id}/approve`, `v2/workTimes/changeRequests/{id}/decline`.
- **Auth:** headers `X-ClockodoApiUser` (e-mail) + `X-ClockodoApiKey`, or HTTP Basic with the same pair. Also `X-Clockodo-External-Application: <name>;<contact>`, at most 50 characters. Never put personal data in it beyond what the user configured.
- **Entry model:**
  - `type`: 1 = time, 2 = lumpsum value, 3 = lumpsum service.
  - `billable`: 0 = no, 1 = yes, 2 = billed (12 = filter "billable or billed").
  - Further fields: `texts_id`, `time_since`/`time_until`, `duration`, `offset`, `clocked`, `clocked_offline`, `time_clocked_since`, `hourly_rate`, `lumpsum`, `lumpsum_services_id`/`amount`, `time_last_change`, `time_last_change_work_time`.
- **Absences:**
  - `status`: 0 reported, 1 approved, 2 declined, 3 approval cancelled, 4 request cancelled.
  - `type` 1–15: regular holiday, special leave, overtime reduction (hours-based), sick, sick child, school/education, maternity, home office, out of office, unpaid special leave, unpaid sick, unpaid sick child, quarantine, military service, sick with sickness benefit.
- **Pagination:** a `paging` object (`items_per_page`, `current_page`, `count_pages`, `count_items`) [K]. The SDK's `get*()` reads all pages.
- **Rate limit:** not officially published. Third-party sources cite a soft fair-use cap of about 60 per minute per key [K]. Handle 429 with backoff.
- **Webhooks:** they exist. Types: user, absence, customer, project, subproject, service, lumpsum service, team (create, update, delete). A token is in the payload. The limit is 2 webhooks, or 3 per type on Enterprise. They need a public URL, so they are unusable without a relay.
- **Quirks:**
  - Entries are filtered by time range, not by change date. Detect changes by re-reading a window and comparing `time_last_change`.
  - Billed entries (`billable = 2`) are effectively locked.
  - Clockodo work times are derived from clocked entries plus change requests.
  - Free tier: trial only.
- Sources: <https://www.clockodo.com/en/blog/deprecation-of-legacy-api-endpoints-on-may-1-2026/>, <https://docs.clockodo.com/>, <https://github.com/peerigon/clockodo> (src/clockodo.ts, models/absence.ts, models/entry.ts), <https://www.clockodo.com/en/blog/automated-processes-with-webhooks/>

### 2.2 Clockify [V]
- **Base URLs:**
  - Global: `https://api.clockify.me/api/v1`.
  - Regional: `https://euc1.clockify.me/api/v1` (DE), `use2`, `euw2`, `apse2`.
  - Reports: `https://reports.api.clockify.me/v1`.
- **Auth:** `X-Api-Key`, or `X-Addon-Token` for marketplace add-ons. Subdomain workspaces need a workspace-specific key. No public OAuth for third-party desktop apps.
- **Rate limits:**
  - Free: **30 per hour** per workspace.
  - Paid: 20 per second; Enterprise: 50 per second.
  - Add-on token: 50 per second.
- **Pagination:** `page` (1-based) + `page-size`/`pageSize`. Header `Last-Page`.
- **Running timer:** create an entry without `end`. Stop with `PATCH /workspaces/{ws}/user/{uid}/time-entries` setting `end`. There is an "in progress" endpoint.
- **Resources:** time entries (bulk edit, duplicate, mark invoiced), clients, projects, tasks, tags, users, groups, custom fields, expenses, invoices, scheduling, **time off (policies, requests, balances), holidays**, approval requests (WEEKLY/SEMI_MONTHLY/MONTHLY; PENDING/APPROVED/REJECTED/WITHDRAWN…).
- **Webhooks:** 3 on Free, 10 per user and 100 per workspace on paid. Events include NEW_TIMER_STARTED, TIMER_STOPPED, NEW/UPDATED/DELETED_TIME_ENTRY, TIME_OFF_REQUESTED, NEW_APPROVAL_REQUEST.
- **Quirks:** inconsistent parameter names. An experimental "entity changes" endpoint (created/updated/deleted) could serve as a delta feed.
- Source: <https://docs.clockify.me/>

### 2.3 Toggl Track API v9 [V/K]
- **Base URL:** `https://api.track.toggl.com/api/v9`. Reports: `/reports/api/v3`. Webhooks: `/webhooks/api/v1`.
- **Auth:** HTTP Basic `api_token:api_token`. No public OAuth.
- **Limits:**
  - Since 5 September 2025, hourly quota per user per organisation: Free 30, Starter 240, Premium 600.
  - `/me` and other personal endpoints: 30 per hour regardless of plan.
  - Leaky bucket per token per IP: about 1 request per second, or 429.
  - Quota exhausted: **402**.
  - Headers: `X-Toggl-Quota-Remaining`, `X-Toggl-Quota-Resets-In`.
- **Timer:** POST `workspaces/{wid}/time_entries` with `duration: -1` and `start`. Stop with `PATCH …/time_entries/{id}/stop`. Current entry: `GET me/time_entries/current`.
- **Incremental:** `GET me/time_entries?since=<unix>` returns entries changed since then, including deleted ones (`server_deleted_at`) [K].
- **Webhooks:** Free 1 (3 events), Starter 2 (6), Premium 3 (12).
- **Quirks:**
  - Eventual consistency: wait 2–5 seconds after creating projects.
  - Send only changed fields.
  - 410 means: don't retry.
- Sources: <https://engineering.toggl.com/docs/track/>, <https://support.toggl.com/en/articles/11484112-api-webhook-limits-are-changing>

### 2.4 Harvest API v2 [V/K]
- **Base URL:** `https://api.harvestapp.com/v2`. Headers `Authorization: Bearer`, `Harvest-Account-Id`, and a **mandatory `User-Agent` with app name and contact**; without it the API answers 400.
- **Auth:** personal access token, or OAuth 2 (authorize `https://id.getharvest.com/oauth2/authorize`, token `https://id.getharvest.com/api/v2/oauth2/token`). Code flow with client secret, or implicit grant. **No PKCE documented.** Tokens last about 14 days, with refresh tokens.
- **Limits:** 100 requests per 15 seconds; reports 100 per 15 minutes; 429 with `Retry-After`.
- **Resources:** `time_entries` (+ `/{id}/restart`, `/{id}/stop` [K]), clients, contacts, projects, tasks, task/user assignments, users (incl. `weekly_capacity`), roles, invoices, estimates, expenses, reports.
- **Pagination:** `page`/`per_page` (max 2000) plus `links.next`; cursor for some lists [K]. `updated_since` filter on most lists [K].
- **Webhooks:** none in v2 [K].
- Sources: <https://help.getharvest.com/api-v2/introduction/overview/general/>, <https://help.getharvest.com/api-v2/authentication-api/authentication/authentication/>

### 2.5 Everhour [V]
- **Base URL:** `https://api.everhour.com`.
- **Auth:** `X-Api-Key`, or **OAuth 2.1 with PKCE and Dynamic Client Registration** (no app to register, no secret; access JWT about 1 hour, rotating refresh token; no scopes, the user's role applies). Discovery: `/.well-known/oauth-authorization-server`.
- **Limit:** 100 requests per 10 seconds per key; 429 with `Retry-After`.
- **Resources:**
  - Time records in seconds per task and date: `/team/time`, user, task.
  - Timers: `/timers/current`, start, stop, team timers.
  - Timecards (clock-in/out = attendance).
  - Timesheets (week id = Monday date).
  - Clients (+ budgets), projects, tasks, invoices (generated from time; export to Xero/QB/FreshBooks).
  - Schedule assignments; time-off via `/resource-planner/assignments/time-off`.
  - Time-off types and allocations; expenses; users.
- **Webhooks:** `POST /hooks`, with a handshake via `X-Hook-Secret`. Events include `api:timer:started`/`stopped` and task/project/client/invoice events.
- **Quirks:**
  - Time is attached to tasks, and those tasks often mirror Asana/Jira/ClickUp tasks.
  - Deleting a time record means setting its duration to 0.
  - `from`/`to` default to today.
- Sources: <https://developers.everhour.com/llms.txt>, <https://developers.everhour.com/oauth.md>, <https://developers.everhour.com/webhooks.md>

### 2.6 MOCO (everii group) [V]
- **Base URL:** `https://{domain}.mocoapp.com/api/v1`.
- **Auth:** `Authorization: Token token=KEY`, or Bearer. Impersonation via `X-IMPERSONATE-USER-ID`, which needs the Staff permission.
- **Limits:** 120 requests per 2 minutes; Unlimited plan 1,200 per 2 minutes; 429.
- **Pagination:** 100 per page; `X-Page`, `X-Per-Page`, `X-Total`, `Link rel=next`.
- **Resources:**
  - **Activities:** `seconds` = billable, `worked_seconds` = actual; `timer_started_at`; `PATCH /activities/{id}/start_timer` and `stop_timer` (current day only); `bulk`; `disregard`; `billable_seconds`. Remote ticket fields: `remote_service`, `remote_id`, `remote_url`.
  - **Presences** (attendance): `POST /users/presences/touch` acts as a time clock. It answers **423 Locked** on conflicts and accepts an `override` timestamp.
  - **Employments** (weekly model with am/pm hour pattern, `weekly_target_hours`, from/to); user holidays; work-time adjustments.
  - **Schedules:** absences only. `absence_code`: 1 unplannable absence, 2 public holiday, 3 sick day, 4 holiday, 5 absence. Halves via `am`/`pm`.
  - Planning entries, companies, contacts, projects, tasks, tags, units/teams, invoices, offers, purchases, VAT codes, hourly rates.
- **Incremental:** `updated_after` (UTC ISO 8601) on most resources.
- **Webhooks:** `/account/web_hooks`, with target × create/update/delete. Targets include Activity, Presence, Schedule, User::HolidayRequest, User::AbsenceRequest, User::PeriodLockOverride.
- **Quirks:**
  - Activities and presences are created only for the key owner, or via impersonation.
  - Billed or locked activities cannot be deleted.
  - There are period locks.
  - The documentation is marked outdated; the OpenAPI spec is at docs.mocoapp.com.
- Source: <https://everii-group.github.io/mocoapp-api-docs/>

### 2.7 Kimai 2 [V/K]
- **Base URL:** `{installation}/api`, self-hosted or kimai.cloud. Docs at `/api/doc`, with OpenAPI export.
- **Auth:** `Authorization: Bearer <API token>` from the user profile. The old `X-AUTH-USER`/`X-AUTH-TOKEN` headers are deprecated [K]. There is a QR-code onboarding payload `{type: kimai, version, url, token}`, a nice pairing UX for a Mac app.
- **Pagination:** `page`/`size` (default 50, max 500); `X-Page`, `X-Total-Count`, `X-Total-Pages`, `X-Per-Page`.
- **Resources:** `timesheets` (+ `/active`, `PATCH /{id}/stop`, `/{id}/restart`, `/recent`), customers, projects, activities, tags, users, teams, rates. The "Controlling" plugin adds working contracts, `/api/absences`, `/api/public-holidays` and a lock-date check.
- **Quirks:**
  - POST/PATCH times are local without offset; responses carry an offset.
  - **Any boolean that is not literally `false`, including `null`, counts as true.**
  - No webhooks; no rate limit on self-hosted.
- Sources: <https://www.kimai.org/documentation/rest-api.html>, <https://www.kimai.org/documentation/api-pagination.html>, <https://www.kimai.org/store/controlling.html>

### 2.8 TimeCamp [K]
- **Base URL:** `https://app.timecamp.com/third_party/api`, with v3 under `/v3/…`.
- **Auth:** token from user settings, as a header or `?token=`.
- **Resources:** `POST /timer` with `action` = status/start/stop; v3 `time-entries`; tasks tree (projects = top tasks); users, groups, tags; v3 attendance (6 operations); away-time.
- No reliable official reference reachable; verify.
- Sources: <https://jentic.com/apis/timecamp.com/timecamp.md>, <https://developer.timecamp.com/>

### 2.9 Timely [V]
- **Base URL:** `https://api.timelyapp.com/1.1/{account_id}/…`.
- **Auth:** OAuth 2 authorization code. Apps are created by an admin at `/{account_id}/oauth_applications`. There is a dedicated **`/1.1/oauth/authorize/native`** endpoint, plus `token`, `revoke` and `introspect`.
- **Resources:**
  - `hours` (time entries) + `/{id}/start`, `/{id}/stop`; `bulk/hours`.
  - `hours/states` (approval states); `project_timecards/submit|recall`.
  - Clients, projects (rates, budgets, `external_id`), labels (tags), users, teams.
  - `users/capacities`, `day_properties`.
  - Forecasts (planned), events (memory/auto-tracking), webhooks, invoices.
- **Pagination:** `page`/`per_page` (max 100).
- **Quirks:** `external_id` on resources plus `entity_external_id` in webhooks, designed for sync. Bulk writes of 20 or more records go async (202 + job).
- Source: <https://dev.timelyapp.com/> (embedded OpenAPI 3.1)

### 2.10 Tempo (Jira) API v4 [K]
- **Base URL:** `https://api.tempo.io/4` (EU region host exists [K]).
- **Auth:** Bearer, either a Tempo API integration token (Settings → API integration) or Tempo OAuth 2.0 per Jira site (authorization code, client secret, redirect URI).
- **Rate limit:** about 5 requests per second per token at the gateway (KB article; may be dated).
- **Resources:** worklogs (`/worklogs`, `/worklogs/issue/{id}`, `/worklogs/user/{accountId}`, `/worklogs/search`), accounts (customer/billing accounts), customers, work attributes, plans, workload schemes, holiday schemes (+ holidays), user-schedule (required vs. actual), timesheet approvals, periods, teams/memberships, roles.
- **Pagination:** `offset`/`limit` + `metadata.next`. `updatedFrom` filter on worklog search.
- **Quirks:** v4 returns Tempo worklog ids, so mapping to Jira worklog ids needs `/worklogs/jira-to-tempo` and back. Identity uses Atlassian `accountId`.
- Sources: <https://apidocs.tempo.io/>, <https://help.tempo.io/kb/latest/api-requests-error-or-limitations>

### 2.11 Jira Cloud worklogs [K]
- **Base URL:** `https://{site}.atlassian.net/rest/api/3`.
- **Auth:** Basic `email:api_token`, or OAuth 2.0 3LO via `api.atlassian.com/ex/jira/{cloudid}` (client secret).
- **Endpoints:**
  - `POST/PUT/DELETE /issue/{key}/worklog[/{id}]`. Fields: `started`, `timeSpentSeconds`, `comment` in ADF. Plus `adjustEstimate`.
  - `GET /worklog/updated?since=<ms>`, `GET /worklog/deleted?since=` and `POST /worklog/list` (up to 1000 ids): a real delta feed.
- **Limits:** cost/points-based per app and tenant; 429 with `Retry-After`.
- **Webhooks:** `worklog_created`/`_updated`/`_deleted`.
- Source: <https://developer.atlassian.com/cloud/jira/platform/rest/v3/api-group-issue-worklogs/>

### 2.12 ClickUp [V]
- **Base URL:** `https://api.clickup.com/api/v2`.
- **Auth:** personal token `pk_…` in a raw `Authorization` header, or OAuth (code + client secret; tokens currently do not expire [K]).
- **Limits:** per token by plan. Free/Unlimited/Business 100 per minute, Business Plus 1,000, Enterprise 10,000 [K]. Header `X-RateLimit-Remaining`.
- **Time:** `/team/{team_id}/time_entries` (range, default last 30 days, own entries), `/current`, `/start`, `/stop`, tags on entries. A **negative duration means the timer is running**.
- **Webhooks:** with signature.
- Sources: <https://developer.clickup.com/llms.txt>, <https://developer.clickup.com/docs/rate-limits.md>

### 2.13 Asana [V]
- **Base URL:** `https://app.asana.com/api/1.0`.
- **Auth:** PAT, or OAuth with **PKCE**. Native apps use the `urn:ietf:wg:oauth:2.0:oob` redirect, or loopback. Access token 1 hour, with refresh.
- **Limits:** per token per minute (free about 150, paid about 1,500 [K]); search 60 per minute; concurrency limits.
- **Time:** `time_tracking_entries` (per task, or filtered by task, attributed project, portfolio, user; CRUD), `time_tracking_categories`, `budgets`. Needs paid plans.
- **Webhooks:** with handshake (`X-Hook-Secret`).
- Sources: <https://developers.asana.com/llms.txt>, <https://developers.asana.com/docs/oauth.md>, <https://developers.asana.com/docs/rate-limits.md>

### 2.14 monday.com [V]
- **Base URL:** GraphQL `https://api.monday.com/v2`.
- **Auth:** API token, or OAuth app (client secret).
- **Limits:** complexity budget per minute, plus timeouts.
- **Time tracking column:** read (`running`, `started_at`, `history[]` sessions), filter, **create**. **Timer values cannot be updated or cleared through the API**, so it is effectively import-only.
- A free developer sandbox account exists.
- Source: <https://developer.monday.com/api-reference/reference/time-tracking.md>

### 2.15 Personio [V]
- **Base URLs:** `https://api.personio.de/v2` (v1 still at `/v1`).
- **Auth:** OAuth 2 **client credentials** at `POST /v2/auth/token` (form-encoded). The token prefix is `papi-` [V for v1]; the auth endpoint allows 150 per minute.
- **Headers:** `X-Personio-Partner-ID` and `X-Personio-App-ID` are strongly recommended.
- **v2 resources:**
  - Persons; legal entities.
  - **Attendance periods** (CRUD; filters `status`, `updated_at`; `limit` + cursor; `_meta.links` absolute URLs).
  - **Absence periods** (CRUD + daily **breakdowns**); **absence types**.
  - Projects (+ members).
  - Webhooks (signing secret rotation; redelivery and event log for 30 days; ping/test events).
  - v1 still holds time-off balances and custom attributes [K].
- **Webhook events:** attendance and absence events, e.g. `absence-period.updated.timerange`.
- **Quirks:**
  - Attendances cannot overlap or span two days.
  - Absence change = delete + create in v1.
  - Browser/CORS calls are blocked.
  - Rate limit for data endpoints not published; parallel calls get throttled.
  - Credentials are created per company by an admin ("custom integration").
- Sources: <https://developer.personio.de/llms.txt>, <https://developer.personio.de/reference/authentication.md>, <https://developer.personio.de/reference/include-our-headers-in-your-requests.md>

### 2.16 Factorial [V]
- **Base URL:** `https://api.factorialhr.com/api/{YYYY-MM-DD}/resources/{area}/{resource}`. The version is dated, e.g. `2026-10-01`, and each is supported for 1 year. **An expired version fails silently**, so pin it.
- **Auth:** `x-api-key` (company-wide), or OAuth 2 Bearer. OAuth comes as a **company token** or a **user token**. **Public client = authorization code + PKCE without a secret** (explicitly meant for desktop apps). Token endpoint `https://id.factorialhr.com/api/oauth/token`; access 1 hour + refresh.
- **Demo cluster:** `api.eu2.demo.factorial.dev`. A 200 with an empty body means you used the wrong environment's credentials.
- **Resources:**
  - Attendance: shifts, open shifts, worked time, estimated time, break configurations, overtime requests (approve/reject), edit-timesheet requests, review.
  - Time off: leaves, leave types, allowances (+ stats/incidences), policies, blocked periods.
  - Holidays: company holidays. Work schedule: schedules, day configurations.
  - Projects: projects, tasks, subprojects, time records, rates, workers.
  - Employees, teams, locations, contracts (incl. German contract types), payroll.
- **Pagination:** cursor, max 100.
- **Webhooks:** subscriptions via API (e.g. shift clock-in).
- Sources: <https://apidoc.factorialhr.com/docs/getting-started>, <https://apidoc.factorialhr.com/llms.txt>, <https://apidoc.factorialhr.com/docs/oauth-2.md>

### 2.17 Papershift [V/K]
- **Base URL:** `https://app.papershift.com/public_api/v1/`. `api_token` as a parameter. **The API is a paid add-on**, activated by sales.
- **Resources:** `working_sessions` (GET by range/user, POST, PUT, `/confirm`), working session actions (beta: clock-style), absences (range, by id or `external_id`), absence types, vacation entitlements, users, locations, shifts.
- **Quirks:** forum reports of pagination returning duplicates or truncating at 3 pages, so de-duplicate by id.
- Sources: <https://developers.papershift.com/docs>, <https://developers.papershift.com/docs/working-sessions>, <https://developers.papershift.com/docs/absences>

### 2.18 TimeTac [K]
- **Base URL:** `https://go.timetac.com/{account}/userapi/v4/{resource}/{action}/`, where actions are get/create/update/delete. A sandbox host exists.
- **Auth:** **OAuth 2 client credentials only** (API credentials in account settings), via `/auth/oauth2/token`.
- **Resources:** timeTrackings (nested checkpoint trackings), tasks/projects, users, departments, absence resources, public holidays, time accounts, webhooks section [K].
- v3 docs still online.
- Sources: <https://docs.timetac.com/>, <https://api.timetac.com>

### 2.19 clockin [?]
- A REST API is advertised in feature lists and is probably plan-dependent. No public developer docs were found; ask the vendor.
- It has existing DATEV, Lexware and Personio integrations.
- Source: <https://www.clockin.de/en/funktionen-von-clockin/features-overview>

### 2.20 Crewmeister [K]
- A Swagger spec is referenced at `github.com/crewmeister/api/blob/master/swagger.yaml`; the repo was not reachable during this research.
- Third-party connector: v3 API authenticated with a Crewmeister user's e-mail and password, which returns a token.
- Endpoints: stamps (raw clock events), aggregated durations, bookings (origin STAMPS/ABSENCES/SHIFTS), time-account balances, working-time models.
- Verify with the vendor. Password-based auth is unattractive.
- Sources: <https://apps.make.com/crewmeister-nx14td.md>, <https://anythingmcp.com/guides/crewmeister-to-mcp>

### 2.21 HERO Software [V/K]
- GraphQL at `https://login.hero-software.de/api/external/v7/graphql`. The schema is introspectable there.
- **Auth:** Bearer API key, requested from support; HERO OS plan.
- Covers customers, projects, documents. A separate Lead REST API exists at `/api/v1/Projects/create`.
- Time tracking and logbook fields: read the schema per account.
- Sources: <https://hero-software.de/api-doku/graphql-guide>, <https://hero-software.de/api-doku/lead-api>

### 2.22 awork [V]
- **Base URL:** `https://api.awork.com/api/v1`.
- **Auth:** API key (Settings → Integrations → client), or **OAuth 2.1 authorization code + PKCE** with public clients.
- **Limits:** 1,000 per minute and 50 per second (Enterprise 3,000 per minute), shared per workspace; `RateLimit-*` headers.
- **Time:** `timeentries` (CRUD, batch, setbillable/setbilled/settypeofwork, simplified list), `/me/timetracking/start|pause|resume|stop`, `/me/timeentries/last`.
- **Also:** absences (CRUD), absence regions (public-holiday regions per country/location), companies, projects, tasks, types of work, users, teams, workload, webhooks.
- Sources: <https://developers.awork.com/llms.txt>, <https://developers.awork.com/authentication.md>, <https://developers.awork.com/rate-limits.md>

### 2.23 Teamwork.com [V/K]
- **Base URL:** `https://{site}.teamwork.com/projects/api/v3/` (time: `time.json`; timers: `timers.json` + start/pause/resume/complete [K]).
- **Auth:** Basic (API key as user) or OAuth 2 App Login flow (client secret). Partners are told to use OAuth because Basic will be deprecated.
- **Limits:** plan-based, global per installation; docs mention 120 per minute; `X-Rate-Limit-*`. `updatedAfterDate` for sync.
- Sources: <https://apidocs.teamwork.com/guides/teamwork/rate-limit>, <https://apidocs.teamwork.com/docs/teamwork/endpoints-by-object/time-tracking>

### 2.24 Hubstaff API v2 [V]
- **Base URL:** `https://api.hubstaff.com/v2`. OpenAPI at `/v2/docs`.
- **Auth:** OIDC. Discovery at `https://account.hubstaff.com/.well-known/openid-configuration`.
  - **PAT = refresh token**: exchange at `/access_tokens`; access 24 h; refresh 90 days sliding. **The refresh token changes on every refresh, so persist it to Keychain every time.**
  - OAuth app: code + optional PKCE (with client secret).
  - Org access tokens `hsoat_…`. DPoP optional.
- **Limits:** 120 requests per minute per token; heavier endpoints (activities, screenshots) lower; `X-Rate-Limit-*`.
- **Pagination:** `page_start_id` + `page_limit` (max 500).
- **Resources:** time entries, activities (tracked slices with activity %), timesheets (approval), manual-time requests, projects, tasks, clients, members, teams, attendance schedules and shifts, holidays, time-off policies/balances/requests, overtime policies, rates, invoices, webhooks.
- Sources: <https://developer.hubstaff.com/llms.txt>, <https://developer.hubstaff.com/authentication/>, <https://developer.hubstaff.com/pagination-rate-limits/>

### 2.25 Jibble [K]
- **Auth:** OAuth 2 client credentials (created by the organisation owner, Settings → API credentials), via the identity service.
- **Resources:** OData-style lists with cursor pagination. Time entries are In/Out events (clock in/out with device context, activity, project, location); hour entries; people; groups; activities; projects; clients; time-off policies and requests (full-day/hourly, status changes); leave balance.
- Official docs were not reachable; verify.
- Sources: <https://docs.nexla.com/user-guides/connectors/jibble_api>, <https://composio.dev/toolkits/jibble.md>

### 2.26 Timing (macOS) [V]
- **Web API:** `https://web.timingapp.com/api/v1`, `Authorization: Bearer <key>`. 500 requests per hour, plus a temporary limit above 200 per minute (`x-ratelimit-remaining`).
- **Endpoints:**
  - `time-entries`: list, get, create, update, delete, `latest`, `running`, `start`, `stop`, `batch-update`.
  - `projects`: CRUD + `hierarchy`; `report`; `teams` + members; `activity-hierarchy` (auto-tracked app usage, AI-friendly).
  - Custom fields; colleague entries for team admins.
- **Local:** AppleScript dictionary (read app usage, create entries) and `timing2://` URL schemes. Usable from the same Mac, with an Automation (TCC) permission prompt.
- Sources: <https://timingapp.com/llms.txt>, <https://web.timingapp.com/llms.txt>, <https://timingapp.com/help/applescript>

### 2.27 Google Calendar [K]
- **Base URL:** `https://www.googleapis.com/calendar/v3`.
- **Auth:** OAuth "Desktop app" client: loopback redirect + PKCE (the installed-app "client secret" is not secret). Scopes such as `calendar.events`; sensitive scopes need app verification.
- **Incremental:** `events.list` with `syncToken`. **410 GONE** means do a full resync.
- **Push channels:** need an HTTPS receiver.
- **Quota:** per project and per user per minute.
- **Other:** extended properties (`private`) can store our external id on an event. `eventType` includes `outOfOffice`, `focusTime`, `workingLocation`. Public holiday calendars exist (`*.holiday@group.v.calendar.google.com`).
- Sources: <https://developers.google.com/calendar/api/guides/sync>, <https://developers.google.com/identity/protocols/oauth2/native-app>

### 2.28 Microsoft Graph calendar [V/K]
- **Base URL:** `https://graph.microsoft.com/v1.0`.
- **Auth:** MSAL public client (macOS: `msauth.<bundleid>://auth` redirect, PKCE built in), delegated `Calendars.ReadWrite`.
- **Incremental:** `/me/calendarView/delta?startDateTime&endDateTime` returns `@odata.deltaLink`. It is per calendar and date range; `$select` is unsupported.
- **Change notifications:** need an HTTPS endpoint.
- **Other:** `showAs = oof` marks absence; `mailboxSettings/workingHours` gives the work model; open extensions or `singleValueExtendedProperties` hold our id. Throttling: 429 with `Retry-After`.
- Source: <https://learn.microsoft.com/graph/delta-query-events>

### 2.29 Apple EventKit [K]
- Local `EKEventStore`. macOS 14+: `requestFullAccessToEvents` / `requestWriteOnlyAccessToEvents`, with Info.plist key `NSCalendarsFullAccessUsageDescription`.
- It sees every account configured in macOS: iCloud, Exchange, Google, CalDAV.
- Change signal: `EKEventStoreChanged` notification, then re-fetch a window.
- Ids: `calendarItemIdentifier` is local; `calendarItemExternalIdentifier` comes from the server but is not stable across all account types.
- Read Apple's docs for the target macOS before building (project rule).
- Source: <https://developer.apple.com/documentation/eventkit>

### 2.30 CalDAV / ICS [K]
- **CalDAV** (RFC 4791): PROPFIND/REPORT; `sync-collection` (RFC 6578) with a sync-token, or ctag/etag comparison. Auth is Basic with an app password (iCloud, Nextcloud, Fastmail).
- **ICS:** read-only HTTP GET with ETag/Last-Modified. Good for public-holiday and school-holiday feeds. RRULE expansion is needed.
- Sources: <https://datatracker.ietf.org/doc/html/rfc4791>, <https://datatracker.ietf.org/doc/html/rfc6578>

### 2.31 DATEV (payroll export) [V/K]
- **LODAS ASCII import** (text file, semicolon, comma decimal, `TT.MM.JJJJ`):
  - `[Allgemein]`: `Ziel=LODAS`, `Version_SST=1.0`, `BeraterNr=`, `MandantenNr=`, `Feldtrennzeichen=;`, `Zahlenkomma=,`, `Datumsformat=TT.MM.JJJJ`, `Stringbegrenzer="`.
  - `[Satzbeschreibung]`, e.g. record 10 = current billing month: `10;u_lod_bwd_buchung_standard;pnr#bwd;abrechnung_zeitraum#bwd;bs_nr#bwd;bs_wert_butab#bwd;la_eigene#bwd;` [K, exact field names from LODAS_SSH.pdf / help doc 1080789].
  - `[Bewegungsdaten]`.
  - Bearbeitungsschlüssel: **1 = hours, 2 = amount, 3 = net deduction, 10 = days**.
  - Own wage type: numeric, at most 4 digits. Billing date = 1st of the month.
- **Lohn und Gehalt (LuG):** its own ASCII import for movement data. Look up the LuG Schnittstellenhandbuch [K].
- **Transfer routes:**
  - (a) Hand the file to the tax adviser or user: Mandant imports it, or "DATEV Datenservice".
  - (b) **Lohnimportdatenservice**: online API. The file goes through the DATEV cloud to LODAS/LuG; only the header is validated, full validation happens in the DATEV app.
  - (c) **Lohnaustauschdatenservice**: master + movement data exchange with HR systems.
  - (d) **Lohnergebnisdatenservice** (`hr:exports`, read payroll results) and **Lohnauswertungsdatenservice** (reports; sandbox available).
- **Online APIs:** base `https://<api>.api.datev.de/platform/`. OIDC auth code + PKCE via DATEV login. Production needs a DATEV Marktplatz partnership. The legacy "Payroll" desktop API is deprecated (only 3.1.0 from August 2024).
- **Recommendation:** build the **file export first** (mechanism in code; wage-type mapping, Berater/Mandant numbers and absence → wage-type rules in settings or a pack). Add the online API once a partnership exists.
- Sources: <https://developer.datev.de/datev/platform/en/schnittstellenvorgaben/ascii>, <https://developer.datev.de/datev/platform/en/node/33203>, <https://www.datev-community.de/t5/Personalwirtschaft/ASCII-Bewegungsdaten-aus-Drittanbieter-Software-nach-LODAS/m-p/408631>

### 2.32 sevdesk [K]
- **Base URL:** `https://my.sevdesk.de/api/v1` (docs at api.sevdesk.de).
- **Auth:** 32-hex API token in a raw `Authorization` header, no Bearer.
- **Invoice from time:** `POST /Invoice/Factory/saveInvoice` with a fully specified model (every nested object needs `objectName` and `mapAll`; references are `{id, objectName}`); positions carry quantity, unit, price, tax. Then render or send (`/Invoice/{id}/sendViaEmail`, `/getPdf`).
- Rate limit not published; plan for backoff.
- Sources: <https://github.com/api-evangelist/sevdesk>, <https://nordflux.de/en/insights/connecting-lexoffice-sevdesk-or-datev-which-interface-carries-your-automation>

### 2.33 Lexware Office (formerly lexoffice) [V]
- **Base URL:** `https://api.lexware.io`. The legacy `api.lexoffice.io` ran until December 2025.
- **Auth:** private API key as Bearer (public-api add-on); a partner OAuth exists.
- **Limit:** **2 requests per second per client**, token bucket, 429.
- **Invoices:** `POST /v1/invoices[?finalize=true]`; the default is a draft. Line items: `custom`, `material`, `service` (id required), `text`. Hours go in as `service`/`custom` with quantity + `unitName` ("Stunde"); unknown units are auto-created.
- Also quotations, contacts, event subscriptions (webhooks).
- **Pagination:** `page` from 0, `size`; `content`/`totalPages`/`last`.
- **Optimistic locking:** `version` field, which must be sent on PUT.
- Source: <https://developers.lexware.io/docs/>

---

## 3. Canonical data model (`alfa_can_track` / connector layer)

Principles applied:
- Provenance on every row.
- Unknown stays empty (optional, never a default value).
- Source data is kept as it came (`rawPayload`).
- Business rules (rounding, which absence counts as what, wage-type mapping) are **settings or pack**, not code.
- Names: English, typed.

### 3.1 Shared envelope (every entity)
```
Provenance {
  connectorID        // "clockodo", "personio", … (stable stored name)
  accountID          // which connected account (company/workspace/site)
  externalID         // string id at source (Clockodo int → string; Tempo vs Jira id → both via aliases)
  externalAliases    // [kind: id] e.g. ["jiraWorklogID": "10023"], ["tempoWorklogID": "…"]
  sourceURL?         // deep link if known
  sourceVersion?     // etag / version / time_last_change / updated_at as seen
  fetchedAt
  rawPayload         // JSON as received (kept, not interpreted)
  certainty          // .source (as delivered) | .derived (computed) | .userEntered | .inferred (AI/heuristic)
}
SyncState { localRevision, remoteRevision?, state: .clean | .localChanged | .remoteChanged | .conflict | .pendingCreate | .pendingDelete | .deletedRemote | .orphaned, lastSyncedAt?, lastError? }
```

### 3.2 Entities

| Entity | Key fields | Maps from |
|---|---|---|
| **Person** | displayName, email?, personnelNumber? (DATEV PNr), employeeNumber?, timeZone?, active, roles[], teamIDs[], costCenterID?, defaultRateIDs[], identities[{connector, externalID}] | Clockodo user, Toggl/Clockify user, Personio person, Factorial employee, Jira accountId, Hubstaff member … |
| **Team** | name, memberIDs[], leadIDs[] | Clockodo team, Clockify group, MOCO unit, Personio/Factorial team, Hubstaff team |
| **Customer** | name, number?, active, billingAddress? (ref to contact store), externalInvoiceContactRefs[] (sevdesk/Lexware contact id) | Clockodo customer, Harvest client, MOCO company, Toggl client, Tempo account/customer |
| **Project** | name, number?, customerID?, parentProjectID? (sub-project), active/completed, billable default, budget{kind: hours/money, amount, period?}, rateIDs[], externalTicketRef? | Clockodo project/subproject, Asana/ClickUp container, Jira project, Personio/Factorial project |
| **WorkItem** (task/service) | kind: .task / .service / .activity / .lumpsumService / .issue / .typeOfWork, name, projectID?, unitPrice?, unit? | Clockodo service & lumpsum service, Kimai activity, Harvest task, Jira issue, awork type of work |
| **CostCenter** | code, name, validFrom/To | DATEV Kostenstelle, Personio/Factorial attributes; mostly settings |
| **Tag** | name, color?, scope (workspace/space) | Toggl/Clockify tags, Timely labels, ClickUp tags, MOCO tags, Clockodo entriesTexts as text ref |
| **Rate** | kind: .billable / .cost / .internal, amount, currency, appliesTo{person?, project?, workItem?, customer?}, validFrom/To | Clockodo v4/rates, Harvest, MOCO hourly rates, Timely project rates |
| **TimeBlock** (entry/block) | personID, start, end? (nil = **running**), duration (s), breakDuration?, kind: .project / .attendance / .planned / .lumpsum, description, projectID?, workItemIDs[], tagIDs[], customerID?, billability: .nonBillable / .billable / .billed / unknown, billableDuration? (MOCO seconds vs worked_seconds), lumpsum{amount?, quantity?, workItemID?}, rateSnapshot?, location?, origin: .timer / .manual / .clock / .import / .calendar / .autoTracked, approvalState, lockState, invoiceRef? | Clockodo entries (type 1–3) and workTimes, Toggl, Harvest, MOCO activities and presences, Personio attendances, Factorial shifts and time records, Jira/Tempo worklogs, calendar events (planned) |
| **AbsenceType** | name, category: .vacation / .sick / .sickChild / .specialLeave / .overtimeReduction / .education / .parental / .remote / .businessTrip / .publicHoliday / .unpaid / .other (**category mapping = pack/settings**), unit: .days / .halfDays / .hours, paid?, countsAsWorkTime?, affectsQuota?, payrollWageType? (→ DATEV via settings) | Clockodo types 1–15, Personio absence types, Factorial leave types, MOCO codes 1–5, Everhour/Hubstaff/Jibble policies |
| **Absence** | personID, typeID, start, end, startHalf?/endHalf? (am/pm), hours? (hourly), dayBreakdown[]? (Personio breakdowns), note?, substitutePersonID?, approvalState, certificate? (flag only; documents stay at source) | Clockodo v4 absences, Personio absence periods, Factorial leaves, MOCO schedules, Papershift, awork, Hubstaff |
| **HolidayCalendar** | name, region (country/state/locality), source (connector, ICS URL, pack), days[{date, name, fraction (1.0/0.5)}] | Clockodo nonbusinessGroups/Days, Factorial company holidays, awork absence regions, Hubstaff holidays, Tempo holiday schemes, Kimai public holidays, ICS feeds |
| **WorkModel** (target hours) | personID, validFrom/To, kind: .weeklyPattern / .weeklyTotal / .monthlyTotal / .flexible, pattern[weekday: hours] or am/pm split, weeklyTargetHours?, holidayCalendarID?, breakRules? (pack) | Clockodo targethours + users/me defaults, MOCO employments, Factorial work schedules, Tempo workload schemes, Timely capacities, Harvest weekly_capacity, Graph working hours |
| **TimeAccount** | personID, kind: .vacationDays / .overtimeHours / .other, period (year), entitlement?, carryIn?, carryOut?, taken?, planned?, balance?, asOf, **certainty** (.source when the tool reports the balance, .derived when we compute it) | Clockodo holidaysQuota/holidaysCarry/overtimeCarry/overtimeReductions, Factorial allowances, Hubstaff/Everhour balances, MOCO user holidays/work-time adjustments, Personio v1 balance |
| **ApprovalState** (value type) | state: .none / .draft / .submitted / .approved / .rejected / .withdrawn / .cancelled, by?, at?, sourceCode (raw, e.g. Clockodo 0–4) | Clockodo absence status and workTime change requests, Clockify approvals, Timely states, Personio status, Factorial requests, Hubstaff timesheets |
| **LockState** (value type) | .open / .billed / .periodLocked / .approvedLocked / .sourceReadOnly, reason?, until? | Clockodo billable = 2, MOCO billed/locked and period locks, Kimai lock date, awork setbilled |
| **ChangeRequest** | targetBlockID?, proposedBlock, state, requestedBy | Clockodo workTimes changeRequests, Factorial edit-timesheet requests, Hubstaff manual-time requests |
| **ExportBatch** (payroll/invoice) | target (.datevLODAS / .datevLuG / .sevdesk / .lexware), period, personIDs, lines[{personnelNumber, wageType, key (hours/amount/days), value, costCenter?}], file?, sentAt?, remoteRef? | DATEV ASCII, invoice drafts |

### 3.3 ConnectorDescriptor (machine layer, same for all)
```
ConnectorDescriptor {
  id, displayName
  auth: .apiKey(fields) | .basic | .oauthPKCE(discoveryURL | endpoints, scopes) | .oauthClientCredentials | .oauthWithSecret(userSupplied) | .refreshTokenPAT | .local(permission)
  baseURL template (+ region / domain / site / installation)
  capabilities: Set<Capability>   // entriesRead, entriesWrite, timer, customers, projects, workItems, people, teams, absencesRead/Write, holidays, workModel, timeAccounts, approvals, webhooks, export
  changeStrategy per entity: .deltaToken | .updatedSince(field) | .windowRescan(window, versionField) | .fullOnly
  pagination: .page(size, max) | .cursor | .linkHeader | .startID | .offsetLimit
  rateBudget: default from descriptor, overridable in settings (requests per window, burst)
  idempotency: supportsExternalID? (Timely external_id, Papershift external_id), supportsBulk?
  quirks flags: timesOnlyLocal (Kimai), negativeDurationRunning (ClickUp), durationMinusOneRunning (Toggl), sameDayTimerOnly (MOCO), silentVersionExpiry (Factorial), rotatingRefreshToken (Hubstaff, Everhour)
}
```
Each connector is an adapter with three jobs: `fetch(entity, since)`, `apply(changeSet)`, `mapIn`/`mapOut`. Mapping tables, such as absence type → category or wage type, are data, so they live in a pack or in settings.

---

## 4. Sync strategy

### 4.1 Who is master (per entity, a setting with defaults)
- **Master data** (customers, projects, services, users, teams, absence types, holiday calendars, work models): **the source tool is master.** alfa_os reads, shows and links, and writes back only on an explicit gesture.
- **Time blocks:**
  - **The tool the user tracks in is master for blocks it created.** Blocks born in alfa_os (timer, manual entry, calendar suggestion) are pushed to one chosen **home connector** per account. From then on the home connector is master, and alfa_os keeps provenance.
  - Calendar sources (Google/Graph/EventKit/ICS) are always **read-only suggestions** (`kind: .planned`, `origin: .calendar`) until the user accepts them. Accepting creates a real block in the home connector.
- **Absences and balances:** the HR tool (Personio/Factorial/Clockodo absences) is master. alfa_os may create **requests** (state `.submitted`), never approved absences, unless the tool's own permission model allows it and the user acts.
- **Exports** (DATEV, sevdesk, Lexware): alfa_os is master of the batch and the target only receives. Store the batch with what was sent and the remote ref.

### 4.2 Change detection
- Each connector and entity runs on its `changeStrategy`:
  - `deltaToken`: Google, Graph, Jira, Toggl `since`.
  - `updatedSince`: MOCO, Harvest, Personio v2, Teamwork.
  - `windowRescan`: Clockodo, Kimai, Papershift, Everhour, Timing. Re-read a sliding window (default "this and last month", a setting) and diff by `sourceVersion`. Ids missing from a fully read window become `.deletedRemote`.
- The scheduler runs on app foreground, after a timer start/stop, and periodically. The interval is a setting, adapted to the remaining rate budget. Webhooks stay off: no receiver.

### 4.3 Conflicts
- Use field-level three-way merge with base = last synced snapshot (`rawPayload` + mapped).
- Non-overlapping field edits merge automatically.
- Same-field edits, or remote delete versus local edit, produce `.conflict`. It shows as a card with both versions; the user picks with one gesture. Default policy is a setting: "source wins" or "newest wins".
- **Locked blocks** (billed, period-locked, approved) are never written. A local edit becomes a **ChangeRequest** where the tool supports one (Clockodo workTimes changeRequests, Factorial edit-timesheet requests, Hubstaff manual-time requests). Otherwise it stays local with a visible "not sent: locked" state.
- **Running timer:** only one per person per home connector. If a timer is started remotely while one runs locally, the remote one wins and the local one is stopped and kept as a local block for review.

### 4.4 Offline
- All writes go to an **outbox** (ordered operations per account, with idempotency key = local id). It is replayed when online.
- Creates use the tool's external-id feature where available (Timely `external_id`, Papershift `external_id`). Otherwise do a post-create lookup by (start, person, project) to avoid duplicates after a retry.
- The timer runs locally: start/stop timestamps are captured locally and pushed later. For MOCO, where the timer works only on the same day, push it as a finished activity if the day has passed.

### 4.5 Preview before import, and undo
- **Import (first connection) creates:**
  - It shows a **preview**: counts per entity, a sample, mapping proposals (absence type → category, person identity matching across connectors by e-mail or personnel number, proposed and not forced).
  - Nothing is written to any tool.
  - Import is one batch with a batch id, so it can be undone locally as a whole.
- **Sync previews:** outgoing changes are listed as a change set (create/update/delete per tool) before the first run of a new mapping, and for any bulk operation over a threshold (a setting). Small single-gesture changes run without a question. Undo comes afterwards.
- **Undo** (per change set, after the fact):
  - **Local undo** always.
  - **Remote undo** = compensating operation: delete what we created, PUT back the previous `rawPayload` fields, recreate a deleted item from its kept payload (new external id, old one kept as an alias).
  - If the source is now locked, undo becomes a ChangeRequest or is reported as not possible.
  - Deleted things go aside into a local "set aside" area with full payload, never hard-deleted.
- **Exports:** a DATEV file is generated, previewed (per person: hours per wage type) and saved. "Undo" here means a correction batch, because payroll imports cannot be recalled by API.

### 4.6 Identity across connectors
- One Person can carry several identities (Clockodo user 12, Personio person 345, Jira accountId …).
- Matching is proposed by e-mail, personnel number or name similarity, and confirmed by the user. It is stored with certainty.
- Unmatched people stay separate. Unknown fields stay empty.

### 4.7 Secrets
- Keychain items per (connector, account): API key / client secret / refresh token.
- Refresh tokens that rotate (Hubstaff, Everhour, Factorial) are written back after every refresh.
- Never log tokens. The `X-Clockodo-External-Application` / Harvest `User-Agent` / Personio App-ID values come from settings: app name plus a contact the company configures, no personal data by default.

---

## 5. Suggested connector order (fit × effort)
1. **Clockodo** (full HR + project time, key auth), **Personio**, **Factorial** (PKCE), **MOCO**: the core German SMB set.
2. **EventKit** (one integration covers iCloud/Exchange/Google locally) and **ICS** holiday feeds. Google and Graph direct only if EventKit is not enough.
3. **DATEV LODAS file export**, **Lexware**, **sevdesk** (hand-over targets).
4. Toggl, Clockify, Harvest, Kimai, Timely, awork, Everhour, Hubstaff, Timing (project-time trackers with timers).
5. Jira/Tempo, ClickUp, Asana, monday (worklogs from work tools).
6. Papershift, TimeTac, Jibble, Crewmeister, clockin, HERO: vendor contact needed, or the API is a paid add-on.
