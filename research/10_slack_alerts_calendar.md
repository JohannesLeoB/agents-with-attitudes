# 10 — Slack/Teams, notifications, calendar, focus, mail as time source

Research for the alfa_os time/team/project area (native macOS, no server of its own). Researched 2026-11-27. Vendor claims are marked as such; where a source could not be found, that is said.

---

## 1. Slack integrations of time and work tools

### 1.1 What the tools actually ship

| Tool | Native Slack app? | What it does in Slack | Source |
|---|---|---|---|
| **Toggl Track** | Yes, free | `/toggl start`, `/toggl stop` (stop and add description/project/client/task/tags), `/toggl track` (log time for a past date and time), `/toggl connect` (link a channel to a project: time tracked from that channel is assigned to the project automatically), `/toggl timesheet`, `/toggl help`, `/toggl feedback`. DM reminders to track time and to submit timesheets. AI bot in the Messages tab: start/stop timers, summarise yesterday or last week. An org admin enables it; each user connects their own account. | https://support.toggl.com/slack-integration |
| **Harvest** | Yes | `/harvest start [notes]`, `/harvest stop`, `/harvest log [hours] [notes]`. Personal time-tracking reminders via Slack (profile → Notifications → "Message me on Slack"). No found feature for "timer has been running too long". | https://support.getharvest.com/hc/en-us/articles/360048180892 · https://www.getharvest.com/integrations/slack |
| **Clockify** | **No native Slack app found.** Clockify's own help says it does not send timesheet or time-off notifications natively to Slack or Teams and points to Zapier. The browser extension can put a timer button into Slack's web UI. | https://clockify.me/help/track-time-and-expenses/notifications-in-clockify · https://clockify.me/help/apps/chrome-extension |
| **Clockodo** | **No first-party Slack app found.** Only third-party glue (viaSocket, Mazaal, MindCloud, AI agents such as Viktor/Runbear via API key or MCP). | https://viasocket.com/integrations/clockodo/slack · https://viktor.com/integrations/clockodo |
| **Everhour** | Yes (admin connects) | Daily timesheets of team members posted to a chosen channel (reported time, tasks, clock-in/out, share via timer); a separate message lists people with **no tracked time** that day; weekly summaries. Uses Everhour names/avatars. Approvals and locked periods stay in Everhour — Slack is a visibility layer. | https://everhour.com/integrations/slack · https://support.everhour.com/article/55-connecting-everhour-with-slack |
| **Asana** | Yes | Turn messages into tasks, act on tasks from Slack, `/asana create`, Rules can post a message to a channel or a person on a trigger. No approvals-from-Slack feature found. | https://asana.com/apps/slack · https://help.asana.com/s/article/slack-and-asana |
| **ClickUp** | Yes (each user authorises) | `/clickup new` opens a modal (name, list, assignees, status, priority, tags, due date); message → task or comment via "more actions"; link previews (unfurl) of tasks, Docs, comments. Guests/limited members cannot use it. | https://help.clickup.com/hc/en-us/articles/6304996919447-Create-and-edit-tasks-from-Slack · https://help.clickup.com/hc/en-us/articles/6305046290583-Preview-tasks-Docs-and-comments-in-Slack |
| **Timetastic** | Yes (admin) | Morning summary "who is off today"; leave request arrives as DM, **approve/decline with one click**; `/timetastic` to check who is off. No Slack status sync found. | https://timetastic.co.uk/features/slack-tools · https://help.timetastic.co.uk/en/articles/13193372-timetastic-slack-integrations |
| **absence.io** | Yes | Approvers accept/decline absence requests inside Slack; broadcasts into any channel. | https://absenceio.zendesk.com/hc/en-us/articles/115004173053-New-Slack-Integration-and-Import |
| **Personio** | Yes (status partly dated) | Updates into channels and **automatic Slack status for time off**. Community posts say the Slack/Teams app vanished from the marketplace and request/approve-from-Slack material is from 2022; treat approval in Slack as unconfirmed. | https://support.personio.de/hc/en-us/articles/360018734057-Slack · https://community.personio.com/integrations-workflows-75/slack-and-ms-teams-integrations-not-appearing-in-the-marketplace-1530 |
| **TimeTac** | Yes | Shows employees' current status (tasks, breaks, absences) in Slack; requires Slack Enterprise plan. | https://www.timetac.com/en/integration-api/slack/ |
| **Productive** | Yes | Approved absence → Slack status automatically. | https://help.productive.io/en/articles/16306189-sync-your-absence-status-with-slack |
| **Reclaim.ai** | Yes (paid add-on) | Status Sync: Slack status follows meetings, focus, away; auto Do-Not-Disturb during Focus Time; `/reclaim agenda`; Home tab agenda; daily digest with meetings awaiting RSVP; daily/weekly digests; conflict alerts; per-calendar privacy controls for what feeds the status. | https://help.reclaim.ai/en/articles/3643248-slack-integration-overview · https://reclaim.ai/integrations/slack |
| **Session** (focus timer) | Yes (Pro) | Sets Slack status on start and restores it; mutes Slack; on Mac can quit Slack at start ("Slack notifications don't respect DND on Mac"). | https://www.stayinsession.com/ |
| **Timely** | Not verified in this research. | — |

**Pattern summary.** The market splits into four Slack jobs: (a) **command line for the timer** (Toggl, Harvest), (b) **reminders as DMs** (Toggl, Harvest), (c) **team digest into a channel**, including "who has logged nothing" (Everhour) and "who is off" (Timetastic), (d) **one-click approvals** for leave (Timetastic, absence.io), plus (e) **status sync** absent/meeting/focus (Personio, Productive, Reclaim, Session). Nobody does all five; time trackers rarely do (d) and (e), HR tools rarely do (a). Clockify and Clockodo — two of alfa_os's sources — have nothing native, so alfa_os would add real value here.

### 1.2 Slack technology, as it applies to a serverless Mac app

**Socket Mode — the key enabler.** The app calls `apps.connections.open` with an **app-level token** (`xapp-…`, scope `connections:write`) and receives a temporary WebSocket URL; events, slash commands and interactive payloads (button clicks) then arrive over that socket. **No public HTTP endpoint is needed.** Limits: up to 10 concurrent connections, payloads may go to any of them, URLs expire and must be reconnected quickly, granular-permission apps only, and **Socket Mode apps cannot be listed in the Slack Marketplace.**
https://docs.slack.dev/apis/events-api/using-socket-mode/ · https://docs.slack.dev/reference/methods/apps.connections.open · https://api.slack.com/scopes/connections:write

Consequence for alfa_os: slash commands and approval buttons only work **while some alfa_os instance is online** holding the socket. A Mac that sleeps = buttons that time out. Design for it: every Slack button must also be doable in the app, and Slack messages should say "wird bearbeitet, sobald alfa_os läuft" if the socket is down — or post only from the Mac, with buttons as deep links (`alfa://…`) instead of server-side actions.

**Interactivity contract.** Button clicks send a `block_actions` payload; the app must **acknowledge within 3 seconds** or the user sees an error. Slow work: acknowledge, then use `response_url` (up to 5 times within 30 minutes) or `chat.update`. Over HTTP the Request URL must be HTTPS with a valid certificate — another reason for Socket Mode.
https://api.slack.com/interactivity/handling · https://docs.slack.dev/reference/interaction-payloads/block_actions-payload/ · https://docs.slack.dev/reference/block-kit/block-elements/button-element/

**OAuth without a client secret.** Slack's **PKCE** is generally available (changelog 2026-03-30): enabling it marks the app as a public client (one-way switch), token exchange via `oauth.v2.access` with `code_verifier`, only `S256`; custom URI scheme redirects (`alfa://`) require PKCE and always get rotating tokens; **refresh tokens of PKCE apps expire after 30 days**; desktop/localhost redirects **cannot request bot scopes** (user scopes only).
https://docs.slack.dev/authentication/using-pkce/ · https://docs.slack.dev/changelog/2026/03/30/pkce/

Consequence: a distributed alfa_os can safely do **user-token** things (set my status, post as me, DND). Bot-scoped things (a bot user, Socket Mode app token) need either a per-company **internal app** that the company's admin creates from an alfa_os-supplied manifest and whose tokens go into the Keychain, or a server. The manifest route fits "one app for many companies": the pack/settings carry the manifest, the company owns the Slack app.

**Status.** `users.profile.set` with `status_text`, `status_emoji`, `status_expiration` (Unix time, 0 = none); clear by setting both strings empty. Scope **`users.profile:write`** (not `users:write`). Special rate limit: **max 10 profile updates per user per minute**. Changing *other* users' profiles needs a paid plan and admin token. DND: `dnd.setSnooze` / `dnd.endSnooze` (`dnd:write`).
https://docs.slack.dev/reference/methods/users.profile.set/ · https://docs.slack.dev/apis/web-api/user-presence-and-status

**Posting.** `chat.postMessage` (Block Kit `blocks`), `chat.postEphemeral` (only one user sees it), `chat.scheduleMessage` (Slack holds and sends later — useful when the Mac will be asleep at digest time), `chat.update` to replace a card after a decision. **Incoming webhooks**: one URL per channel, post-only, no interactivity, 1 msg/s.
https://docs.slack.dev/apis/web-api/rate-limits

**Rate limits.** Tiers per method per workspace: T1 1+/min, T2 20+/min, T3 50+/min, T4 100+/min. `chat.postMessage`: about **1 message per second per channel** plus workspace limit, short bursts allowed. HTTP 429 with `Retry-After`. Since 2025-05-29, **non-Marketplace commercially distributed apps** get `conversations.history`/`replies` at **Tier 1 with max 15 messages per request** — internal customer-built apps are exempt. Another argument for the "company creates its own internal app from our manifest" route if alfa_os ever reads channel history.
https://docs.slack.dev/apis/web-api/rate-limits · https://docs.slack.dev/changelog/2025/05/29/rate-limit-changes-for-non-marketplace-apps

---

## 2. Microsoft Teams

**Office 365 Connectors / Incoming Webhooks are gone.** Final deprecation (Microsoft blog update 2026-04-14): rollout of disabling **18–22 May 2026**, after which "Office 365 Connectors will no longer function". Replacement: **Workflows** (Power Automate) webhooks. Limits: posts appear as the default **Workflows/Flow bot** (no custom name/icon); MessageCard payloads render but their HttpPost buttons don't — **interactive elements need Adaptive Cards**; private channels via Workflows app rolled out April 2026.
https://devblogs.microsoft.com/microsoft365dev/retirement-of-office-365-connectors-within-microsoft-teams/

**Adaptive Cards interactivity needs a bot.** `Action.Execute` (Universal Actions) sends an `adaptiveCard/action` invoke to **your bot**, which can return a replacement card; `Action.Submit` is legacy. A webhook-posted card can only use `Action.OpenUrl`, `ShowCard`, `ToggleVisibility`. Workaround without own bot: Power Automate "Post an Adaptive Card and wait for a response". Teams bots go through Azure Bot Service and need an HTTPS messaging endpoint — **there is no Socket-Mode equivalent**. For a serverless app: Teams = post cards via Workflows webhook with `Action.OpenUrl` deep links back into alfa_os.
https://learn.microsoft.com/en-us/microsoftteams/platform/task-modules-and-cards/cards/universal-actions-for-adaptive-cards/overview · https://learn.microsoft.com/en-us/microsoftteams/platform/task-modules-and-cards/cards/universal-actions-for-adaptive-cards/work-with-universal-actions-for-adaptive-cards

**Presence via Graph (delegated, works from a desktop app with MSAL/PKCE).**
- `POST /users/{id}/presence/setUserPreferredPresence` — delegated **`Presence.ReadWrite`** (work/school only). Combos: Available, Busy, DoNotDisturb, BeRightBack, Away, Offline/OffWork. `expirationDuration` ISO 8601 (default 1 day for DND/Busy, 7 days otherwise). Only takes effect if a presence session exists (Teams signed in or `setPresence`), else user shows Offline.
- `setPresence` creates an app presence session that decays (Available → AvailableInactive after 5 min → Away after another 5) unless refreshed; one report says custom `expirationDuration` was ignored.
- `setStatusMessage` sets the text status (analogue of Slack status text).
https://learn.microsoft.com/en-us/graph/api/presence-setuserpreferredpresence · https://learn.microsoft.com/en-us/graph/api/presence-setpresence · https://learn.microsoft.com/en-us/answers/questions/1462160/setpresence-graph-api-not-considering-expirationdu

---

## 3. Notification design

### 3.1 macOS UserNotifications — what the platform gives
- **Categories and actions**: `UNNotificationCategory` with `UNNotificationAction` buttons (options: foreground, destructive, authentication-required), `UNTextInputNotificationAction` for typed replies (e.g. "Beschreibung für 1:20 h Lücke?"), icons via `UNNotificationActionIcon`. Response handled in `UNUserNotificationCenterDelegate` even if the app is in background. https://developer.apple.com/documentation/usernotifications/unnotificationcategory/init(identifier:actions:intentidentifiers:hiddenpreviewsbodyplaceholder:categorysummaryformat:options:) · https://developer.apple.com/videos/play/wwdc2021/10091/
- **Interruption levels** (macOS 12+): `passive` (no sound, no screen wake — digests), `active` (default), `timeSensitive` (breaks through Focus/summary if the user allows the app's Time Sensitive notifications; needs the Time Sensitive capability enabled in the app), `critical` (needs an Apple-granted entitlement; not for this domain). https://developer.apple.com/documentation/usernotifications/unnotificationinterruptionlevel · https://developer.apple.com/design/human-interface-guidelines/managing-notifications
- **Grouping**: `threadIdentifier` groups a stack (e.g. per project or per approval queue); `categorySummaryFormat` texts the stack; `relevanceScore` picks the featured item in a summary. The scheduled Notification Summary is an iOS/iPadOS feature; on macOS the analogue is grouping plus (with Apple Intelligence) summarised stacks — alfa_os should batch itself rather than rely on it. https://developer.apple.com/documentation/usernotifications/unnotificationcontent/relevancescore
- **Focus filters** (App Intents `SetFocusFilterIntent`, macOS 13+): when the user enters e.g. "Arbeit" or "Fokus", the system calls the intent with parameters the app declares (e.g. "nur Freigaben", "nur dieses Projekt", "Erinnerungen stumm"). One forum report says `perform` is never called on macOS 26.5 — test on the target OS. Reading whether the user is focused (`INFocusStatusCenter`) needs the communication-notifications entitlement on macOS. https://developer.apple.com/documentation/appintents/focus · https://developer.apple.com/forums/thread/826766 · https://developer.apple.com/forums/thread/856012
- **Apple HIG**: use Time Sensitive only for things that need attention now; let people choose; never market via notifications. https://developer.apple.com/design/human-interface-guidelines/managing-notifications

### 3.2 Evidence on real-time vs digest
- **Fitz, Kushlev et al. 2019** (Computers in Human Behavior 101:84–94, randomised field study, N=237): delivering notifications **batched three times a day** made people feel more attentive, productive, in better mood, more in control, less stressed; **hourly batching gave few benefits**; **no notifications at all raised anxiety and FoMO**. Effect mediated by perceived attention quality. https://static1.squarespace.com/static/57a40c19414fb54f51f8095f/t/614a55faa7b89e25f4e48ad1/1632261627146/2019+Fitz+Batching.pdf · https://scholars.duke.edu/publication/1402953
- **Mark, Gudith, Klocke, CHI 2008** "The cost of interrupted work": interrupted people work faster with equal quality but report more stress, frustration, time pressure. The widely quoted "**23 min 15 s** to resume" comes from Mark's field observations (interview, Fast Company), not this lab paper. https://www.ics.uci.edu/~gmark/chi08-mark.pdf · https://www.fastcompany.com/944128/worker-interrupted-cost-task-switching

Design rule that follows: **default = 2–3 fixed digest slots per day + real-time only for what expires** (approval with a deadline today, running timer forgotten, rest-period breach imminent). Not hourly, not zero.

### 3.3 Notification catalogue for a time/team area (what competitors do)
- **Missing time / no entries**: Clockify Targets & Reminders (paid) emails users who fall short of or exceed a target (work capacity from schedule or custom hours; default 8/40/160), sent the next day / first day of next week / month; **no reminder on approved time off or holidays**; managers can be recipients. Separate "you forgot to start the timer" reminder and idle detection in desktop/extension. https://clockify.me/help/administration/targets-reminders · https://clockify.me/help/de/track-time-and-expenses/idle-detection-reminders · Everhour's "no tracked time today" list (above) · Toggl DM reminders.
- **Timer running too long / idle**: Clockify idle detection; Harvest has no long-timer alert (gap).
- **Overtime and rest periods (German ArbZG — belongs in a pack, not code)**: max 8 h/day, extendable to 10 h if 6-month (24-week) average stays at 8 h; breaks ≥30 min after >6 h, ≥45 min after >9 h, splittable into ≥15-min blocks, never >6 h without break; **11 h uninterrupted rest** between workdays (10 h in some sectors with compensation). Recommended tooling: warn employee and manager on breach, propose breaks, document compensation. https://www.gewerbeaufsicht.bayern.de/arbeitsschutz/sozialer_arbeitsschutz/arbeitszeitrecht/index.htm · https://www.haufe.de/wissen/arbeitsschutz/arbeitszeitgesetz · https://omr.com/de/reviews/contenthub/arbeitszeitgesetz-zeiterfassung (Clockodo markets ArbZG compliance; no specific Clockodo warning feature documented.)
- **Approval reminders**: Timetastic/absence.io push the request to the approver as DM with buttons; Toggl reminds to *submit* timesheets. Escalation (approver → deputy → admin after N days) was not found as a documented feature in these tools — open field.
- **Deadline/milestone**: Asana Rules post on triggers; ClickUp/Asana own their due-date notifications — alfa_os should not duplicate them, only aggregate (e.g. "3 Aufgaben mit Frist heute" in the digest).
- **Absence awareness**: Timetastic morning "who is off today"; Reclaim daily digest.

### 3.4 Quiet hours and escalation — design notes
- Quiet hours derive from the person's **working hours** (already in Graph `mailboxSettings.workingHours`, Google working hours, or alfa_os settings), not a separate setting; anything outside is queued to the next digest slot.
- Escalation chain as data: step = (recipient role, channel, delay, condition still true). E.g. leave request: approver in-app → after 24 h Slack DM → after 48 h deputy. Each step re-checks the condition (already approved? drop).
- Deduplicate across channels: one event = one card; reading it in alfa_os marks the Slack message updated (`chat.update`) rather than posting again.
- Every notification carries "Warum sehe ich das?" + one-click "seltener / nie" per category (the platform's per-app toggles are too coarse).

---

## 4. Calendar

### 4.1 Access
- **EventKit (macOS 14+)**: `requestFullAccessToEvents()` (read+write) or `requestWriteOnlyAccessToEvents()` (only add events, cannot read); old `requestAccess(to:)` is deprecated and fails silently when linked against new SDKs. Info.plist keys `NSCalendarsFullAccessUsageDescription` / `NSCalendarsWriteOnlyAccessUsageDescription`; sandboxed apps need `com.apple.security.personal-information.calendars`. Changes arrive via `EKEventStoreChanged` notification. EventKit already sees Google, Exchange, iCloud accounts configured in macOS — cheapest path, no OAuth. https://developer.apple.com/documentation/technotes/tn3152-migrating-to-the-latest-calendar-access-levels · https://developer.apple.com/documentation/eventkit/accessing-the-event-store
- **Google Calendar API**: special `eventType`s `outOfOffice` (with `outOfOfficeProperties`: `autoDeclineMode`, `declineMessage`; opaque; not all-day), `focusTime` (`focusTimeProperties`, chat status, auto-decline), `workingLocation`. List with `eventTypes` filter. Push via `events.watch` needs a **public HTTPS endpoint with valid certificate**, channels expire and must be renewed manually, delivery "not 100% reliable" → a serverless app polls with `syncToken` incremental sync instead. https://developers.google.com/workspace/calendar/api/guides/calendar-status · https://developers.google.com/calendar/api/guides/push · https://developers.google.com/calendar/api/guides/sync
- **Microsoft Graph**: `calendarView/delta` (start/end required, follow `@odata.nextLink`, store `@odata.deltaLink`); `calendar/getSchedule` returns free/busy for up to 20 users/rooms (`availabilityView` 0 free, 1 tentative, 2 busy, 3 OOF, 4 working elsewhere); `mailboxSettings/automaticRepliesSetting` reads/writes Outlook out-of-office (status, scheduled start/end, internal/external reply). Change notifications need a public webhook → use delta polling. https://learn.microsoft.com/en-us/graph/delta-query-events · https://learn.microsoft.com/en-us/graph/api/calendar-getschedule · https://learn.microsoft.com/en-us/graph/api/resources/mailboxsettings

### 4.2 Events → time entries
- **Clockify**: calendar column next to tracked time; "Copy as time entry" opens a prefilled form (description, project, tags, billable); view-only access; no all-day events; external events stay private to the user (manager/admin cannot see them). https://clockify.me/help/getting-started/integrate-google-outlook-with-your-clockify-account
- **Timing (Mac)**: timeline shows activities and calendar events; assign an event to a project in one click; **prompts to record time after a video/voice call**. https://timingapp.com/features?lang=en
- **Timely**: Google Calendar and Office 365 events land in the private Memory timeline next to app activity. https://www.timely.com/help/handbook/autosheet/memory-101/
- **Session**: writes finished focus sessions as Apple Calendar events (Pro), which Timing can then pick up. https://www.stayinsession.com/

### 4.3 Timeboxing tools (planning the calendar from tasks)
- **Reclaim**: automatic scheduling of tasks/habits/focus time, defends focus blocks, Slack status + DND sync. **Motion**: fully automatic placement of tasks by deadline/priority, reshuffles live. **Sunsama**: guided manual daily planning ritual + weekly review. **Akiflow**: manual drag-to-time-block inbox of tasks from many sources. Positioning per comparisons: Sunsama/Akiflow manual, Motion/Reclaim automated. https://reclaim.ai/integrations/slack · https://akiflow.com/blog/motion-vs-sunsama · https://dev.to/pickuma/motion-vs-akiflow-vs-sunsama-ai-calendar-planners-compared-in-2026-525h
- Relevance for alfa_os: the planned block **is** the time-entry draft — when the block ends, propose "so gelaufen?" with the block prefilled (matches the "Automatik legt nur vor" principle).

### 4.4 Absences into calendars, team availability
- Write approved absences as **Google `outOfOffice` events** (auto-decline built in) or Outlook events with `showAs: oof` plus optional `automaticRepliesSetting` — then Slack/Teams status tools (Reclaim, Teams itself) pick it up for free.
- Timetastic, Personio etc. offer read-only ICS feeds of team absences; alfa_os can do the same locally by writing to a dedicated "Abwesenheiten Team" calendar via EventKit.
- Team availability view = getSchedule (Graph) / freeBusy (Google) + absence source (Clockodo absences, Personio) + working hours.

---

## 5. Pomodoro and focus

- **Technique (Cirillo, late 1980s)**: 25-min work interval ("pomodoro"), short break ~5 min (sources say 3–5, some 5–10), after **four** pomodoros a long break of 15–30 min. Break lengths vary across secondary sources; 25/5/×4/15–30 is the consensus. https://en.wikipedia.org/wiki/Pomodoro_Technique · https://todoist.com/productivity-methods/pomodoro-technique
- **Toggl Track**: Pomodoro mode in desktop preferences — interval length, track breaks or not, break length, auto-start focus/break, optional stop of the running entry at interval end; "Continue" after a break restarts the last entry. Pomodoro **sits on top of the time entry** — the cleanest model. https://support.toggl.com/en-us/article/toggl-track-desktop-app-for-macos-1669b8x/ · https://docs.toggl.com/pomodoro-timer-in-toggl
- **Session**: intention field, categories, app/website blocking, Slack status, events (session_start/end/pause/break/overtime) trigger Apple Shortcuts named after the event → "Set Focus" turns on a macOS Focus; URL scheme, AppleScript; log export CSV/JSON (intention, category, duration, notes); calendar events after a session. https://stayinsession.com/learn/apple-focus-with-session-shortcuts · https://www.stayinsession.com/learn/export-data
- **Flow** (Mac/iOS): commitment mode, blocking (Pro), calendar sync (Pro). **Focused Work**: custom sequences, Flowmodoro, Shortcuts can turn on Focus. **TomatoBar**: open-source menu-bar timer, JSON logs, URL scheme. **Timing**: built-in 25-min timer on top of automatic tracking. (Be Focused and Tyme not covered by found sources; Tyme is a Mac/iOS time tracker with timers and Apple-native integrations — not verified here.) https://timingapp.com/blog/best-pomodoro-apps-for-mac/
- **macOS Focus integration**: third-party apps cannot toggle Focus directly; the documented routes are (1) the app exposes App Intents/Shortcuts actions and the user builds an automation with "Set Focus", (2) a **Focus filter** so that when the user's Focus turns on, alfa_os adapts (e.g. starts a focus timer, mutes reminders). Slack status/DND can be set directly via API.
- **Focus session → time entry**: options seen: (a) the session *is* the running entry (Toggl), (b) session written to calendar, picked up by tracker (Session → Timing), (c) session log export. Best: (a) with breaks as separate, non-billable sub-segments, and the intention text as the entry description.

---

## 6. Mail as a time source; private automatic tracking

- **Timely Memory**: opt-in background app records apps, documents, sites into a **private timeline** (colleagues/managers see only what the user logs to the timesheet); integrations add calendar events and **Gmail subject + snippet** of emails worked on; rules to ignore/rewrite activities before upload; no screenshots, no mouse tracking; incognito windows not tracked (except Firefox). Data goes to Timely's cloud. https://timely.com/privacy · https://www.timely.com/help/handbook/autosheet/memory-for-mac/
- **Timing (macOS)**: tracks every app, document (full path), website (URL), chat app and even AI-chat conversation; data **stored locally, never leaves the Mac unless sync is enabled**; private tabs discarded; exclusion list; rules by drag (option-drag creates a rule); AI summaries; MCP server so AI agents can sort activities and create rules; team admins see **only aggregate times on team projects**; idle detection; prompt after calls; Web API, AppleScript, export. Email subjects not explicitly listed (Mail.app windows appear as app/document activity). https://timingapp.com/features?lang=en · https://timingapp.com/blog/time-tracking-apps-privacy/
- **Clockify Auto tracker**: records programs and websites used > 10 s (threshold adjustable), **stored locally, visible only to the user**, URLs tracked by default (can be disabled); **not available in the Mac App Store build** (Apple terms); needs browser automation permission; stops on sleep. https://clockify.me/help/track-time-and-expenses/auto-tracker
- **Mail as source for alfa_os** (it already has mail): sent mails and threads per customer/project are strong evidence of work ("14:05 Angebot an Müller gesendet"). Privacy-preserving pattern taken from Timely/Timing: evidence stays on the Mac in a private timeline, only user-confirmed entries go to Clockodo/Clockify; subject/recipient used for project matching, body never leaves the device.

---

## Was ein Klassenbester haben muss

**Slack / Teams**
- [ ] Status-Sync aus einer Quelle: Abwesenheit (Clockodo/Personio), Termin (Kalender), Fokus (Timer) → Slack `users.profile.set` mit Ablaufzeit + DND, Teams `setUserPreferredPresence` + Statusnachricht. Emoji und Text kommen aus Einstellungen/Pack.
- [ ] Persönliche Aktionen mit Nutzer-Token per PKCE (kein Server, kein Client-Secret); Token in den Schlüsselbund; 30-Tage-Refresh beachten.
- [ ] Bot-Funktionen (Slash-Befehl, Freigabe-Knöpfe) über eine firmeneigene Slack-App aus mitgeliefertem Manifest + Socket Mode; ehrlich anzeigen, dass sie nur antworten, solange ein alfa_os läuft.
- [ ] Jeder Slack-/Teams-Knopf hat ein Gegenstück in der App; Teams-Karten nur mit Deep-Links (Workflows-Webhook, keine Connectors mehr seit Mai 2026).
- [ ] Team-Digest in einen Kanal: wer ist heute weg, wer hat gestern nichts erfasst, offene Freigaben — einmal morgens, per `chat.scheduleMessage`, falls der Mac schläft.
- [ ] Nach einer Entscheidung wird die Karte ersetzt (`chat.update`), nicht neu gepostet.

**Benachrichtigungen**
- [ ] Standard: 2–3 feste Sammelzeitpunkte pro Tag (Fitz 2019), echtzeit nur für Ablaufendes; nicht stündlich, nicht null.
- [ ] Kategorien mit Aktionen direkt in der Mitteilung: „Lücke füllen“ (Texteingabe), „Timer stoppen um …“, „Freigeben/Ablehnen“, „Später“.
- [ ] Unterbrechungsstufen richtig: passiv für Digest, Time Sensitive nur für Ruhezeit-/Pausenverstoß in Minuten, abgelaufene Freigabefrist, vergessener Timer.
- [ ] Fokus-Filter: im Fokus nur Freigaben oder gar nichts; Ruhezeiten aus den Arbeitszeiten, nicht aus einer Extra-Einstellung.
- [ ] „Fehlende Zeit“: Soll aus Arbeitszeitmodell minus Abwesenheit/Feiertag; keine Erinnerung an freien Tagen; Vorschlag aus Kalender/Mail/Aktivität gleich mitliefern.
- [ ] Arbeitszeitregeln (Höchstarbeitszeit, Pausen, 11 h Ruhezeit) als Pack, nicht im Code; Warnung vorher („in 20 min 6 h ohne Pause“), nicht nur hinterher.
- [ ] Eskalationskette als Daten (Rolle, Kanal, Verzögerung, Bedingung), jede Stufe prüft neu.
- [ ] Ein Ereignis = eine Meldung über alle Kanäle; gelesen an einem Ort = erledigt überall.
- [ ] „Warum sehe ich das?“ und „seltener/nie“ pro Kategorie.

**Kalender**
- [ ] EventKit zuerst (sieht Google/Exchange/iCloud ohne OAuth); Graph/Google per Delta-/syncToken-Abfrage, keine Webhooks.
- [ ] Termin → Zeiteintrag mit einem Klick, nach Ende vorgeschlagen; nach Calls nachfragen (wie Timing).
- [ ] Genehmigte Abwesenheit wird Abwesenheitstermin (Google `outOfOffice`, Outlook `oof` + Autoantwort), damit Status überall folgt.
- [ ] Teamverfügbarkeit: Frei/Belegt + Abwesenheiten + Arbeitszeiten in einer Ansicht.
- [ ] Geplanter Zeitblock = Entwurf des Zeiteintrags.

**Fokus**
- [ ] Pomodoro als Schicht auf dem laufenden Eintrag (25/5, langer Break nach 4 — Werte als Einstellung); Pausen als eigene, nicht abrechenbare Abschnitte.
- [ ] Start setzt Slack-Status/DND und bietet einen Kurzbefehl/Fokus-Filter an; Ende fragt „so verbucht?“.

**Automatische Erfassung**
- [ ] Privat zuerst: Aktivität, Mail-Betreff/Empfänger und Termine bleiben auf dem Mac; nur bestätigte Einträge gehen nach Clockodo/Clockify; Vorgesetzte sehen nur Summen.
- [ ] Ausschlussliste, private Tabs verwerfen, Leerlauferkennung, Regeln per Ziehen.
- [ ] Herkunft an jedem Vorschlag („aus Mail 14:05“, „aus Termin“, „aus Aktivität Xcode“).
