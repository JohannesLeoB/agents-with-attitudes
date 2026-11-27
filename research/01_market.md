# Time tracking market: feature-depth matrix (as of Nov 2026)

Scope: 30+ time tracking, timesheet, attendance, resource-planning and timeboxing products, compared feature by feature so we can design a macOS time module that beats all of them.
Method: official pricing and feature pages where they could be fetched (Clockify, Toggl, Harvest, Clockodo, Kimai, ZEP, clockin, Crewmeister, awork, Papershift, Craftnote, Timing, Tyme, Timely, TimeCamp, Tempo, Everhour, Float, Runn, Hubstaff, Jibble), plus help centers, developer docs, changelogs and review sites (OMR, Capterra, G2, GetApp, trusted.de).

Caveats:
- Personio's and MOCO's own pricing pages could not be fetched (rate limit or 404), so their prices come from third-party listings.
- Prices are per user per month, net, at annual billing unless noted. They change often.
- **"?"** means the claim comes only from a third-party source, or could not be confirmed.
- **(K)** marks background knowledge that is plausible but was not re-verified in this run.

---

## 1. Big comparison matrix

Legend:
- ● = native, ◐ = partial, add-on, higher tier only or via an integration, – = none or not found, ? = unverified.

Column abbreviations:
- **Tmr** = timer/stopwatch.
- **Grid** = manual entry plus a day/week grid.
- **Cal** = calendar view or import of calendar events.
- **Auto** = automatic activity capture.
- **Kiosk** = shared terminal or kiosk device.
- **NFC** = NFC, RFID or chip badge.
- **Geo** = GPS stamp or geofence.
- **Mac** = native Mac app or menu bar.
- **Watch** = Apple Watch, widgets, Live Activities.
- **Appr** = timesheet approval.
- **Lock** = locking entries or periods.
- **Abs** = absences (vacation and sick, with approval).
- **Acct** = target hours, time account and overtime balance.
- **ArbZG** = German break, maximum-hours and rest checks.
- **Bud** = budgets in hours or money.
- **Inv** = invoicing.
- **DATEV** = DATEV or payroll export.
- **API** = REST API; WH = webhooks.

| Product | Segment | From (€/$ per user/mo) | Free tier | Tmr | Grid | Cal | Auto | Kiosk | NFC | Geo | Mac | Watch | Appr | Lock | Abs | Acct | ArbZG | Bud | Inv | DATEV | API / WH |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Clockodo | DE SMB, agencies | Basic €3.80 / Pro €9.50 / Pro Plus €11.40 | 1 user | ● | ● | ◐ | – | ● terminal | ? | – | ● desktop | – | ◐ absences | ● | ● | ● | ● warnings | ● incl. interval budgets | ◐ hands off to invoicing tools | ● payroll and DATEV (third party) | ● REST v2–v4, WH, **MCP** |
| Clockify | global SMB | $3.99 / 5.49 / 7.99 / 11.99; kiosk seats $0.79+ | ● up to 5 users | ● | ● | ● | ● auto tracker | ● PIN, QR, photo | – | ● GPS (Pro) | ● | ◐ | ● Standard+ | ● | ● | ● attendance and overtime | – | ● Pro | ● | – | ● 20 req/s, WH |
| Toggl Track | global SMB, freelancers | $9 / $16 (Premium) | ● 3 users | ● | ● | ● GCal/Outlook auto-entries | ● Timeline and Autotracker | – | – | – | ● | ● Watch, Live Activity, widgets | ● Premium | ● | ◐ add-on $2 | – | – | ● estimates, fixed fee | – (K) | – | ● v9, WH (2–3 per plan), MCP/CLI |
| Harvest | agencies, global | $9 Teams / $14 Ent. + usage fees | 1 seat, 2 projects | ● | ● | ◐ (K) | – | – | – | – | ● menu bar (K) | ◐ (K) | ● Enterprise | ● auto-lock | – | – | – | ● (K) | ● strong, Stripe | – | ● v2, no native WH? |
| Timely (Memory) | agencies, knowledge work | $9 / 16 / 22 | – (14-day trial) | ● | ● | ● | ● **Memory and AutoSheet AI** | – | – | – | ● | – | – | – | – | ◐ capacity | – | ● incl. recurring budgets | – | – | ● API, MCP |
| Everhour | PM-tool users (Asana, ClickUp…) | $8.50 Team (minimum 5 seats) | ● 5 seats | ● inside PM tools | ● | – | – | – | – | – | ◐ | – | ● | ● | ● | – | – | ● with alerts | ● | – | ● |
| Tempo Timesheets | Jira teams | $10 flat up to 10 users, then $5.99 down to $0.28 | trial | ● | ● | ● GCal/O365 | ● AI suggestions | – | – | – | ◐ | – | ● team and project level | ● period close | ◐ holiday schemes | ◐ workload schemes | – | ◐ (Tempo Budgets) | – | – | ● API, WH |
| TimeCamp | global SMB | $3.99 / 6.99 / 9.99 | ● unlimited users | ● | ● | ● (Premium) | ● keyword rules | ◐ Enterprise | – | ● GPS free, geofence Enterprise | ● | – | ● Ultimate | ? | ● | ● overtime | – | ● | ● | – | ● API in all plans |
| Kimai | open source, self-host or cloud | cloud €2.99 / 3.99 | ● self-host | ● | ● | ◐ | – | ● kiosk (Pro) | – | – | – web | – | ◐ plugin | ● lock on export | ◐ plugin | ◐ contract plugin | – | ● | ● incl. **XRechnung/ZUGFeRD** | – | ● JSON API |
| MOCO | DE agencies (PSA) | Core €15 / Pro €21 / Unlimited €24 ? | – (30-day trial) | ● | ● | ● from calendar | – | – | – | – | – web | – | ◐ | ● (K) | ● | ● target/actual | ◐ "visual control of legal requirements" | ● | ● offers, invoices, dunning (K) | ● accounting export | ● API, WH, Zapier, Make |
| Personio Attendance | DE/EU HR suite | quote only (≈€5–20/employee ?) | – | ● | ● | – | – | ◐ (K) | – | – | – | – | ● | ◐ | ● | ● | ● 2 break rules (alert, block or auto-add) | – | – | ● payroll | ● API v2 attendance and absence, WH |
| Factorial | EU HR suite | from $8/employee ? | – | ● | ● | – | – | ● QR, face | – | ● geofence radius | – | – | ● | ? | ● | ● bank of hours | ◐ | – | – | ◐ | ● (K) |
| Papershift | shift-based SMB | bundles €57.60–129.60/mo + €39 base | – | ● | ● | – | – | ● tablet (K) | – | ? | – | – | ◐ | ? | ● | ◐ target hours | ● break logic | – | – | ● DATEV/LODAS (Professional) | ● docs |
| TimeTac | DACH SMB/mid | quote | – | ● | ● | – | ● background | ● terminal, fingerprint, chip, **time cube** | ● | ● GPS and geofence, offline | ● desktop | – | ● | ? | ● | ● flex, annual accounts, traffic light | ◐ | – | – | ● DATEV, Payroll Connect | ● |
| clockin | DE trades, field service | €3.90 / 6.70 / 13.50 (+€10 under 5 users) | – | ● | ● | ◐ iCal | – | ● tablet terminal, Datafox | ◐ Datafox | ● GPS, location stamping | – | – | ◐ | ● monthly close | ● | ● | ● warnings (Pro) | – | ◐ module from €19 | ● DATEV (payslips, timesheets, master data) | ● (Expert) |
| Crewmeister | DE micro/SMB | €0.75–3 ? (two price columns) | – | ● | ● | – | – | ● terminal | ? | ● GPS | – | – | ◐ | ? | ● | ● overtime account | ? | – | – | ◐ DATEV add-on €0.60 | ? |
| HERO | DE trades ERP | ≈€49–119+/mo ? | – | ● app | ● | – | – | – | – | ? | – | – | ◐ | ? | ● | ● working-time account | ◐ (no automatic breaks per a review) | ◐ project | ● full trades ERP | ● Lexware | ◐ |
| Craftnote | DE trades, site docs | €14.90 / 29.90 / 49.90 + time module €49.90/mo | – | ● site clock | ● | – | – | – | – | ◐ vehicle GPS | – | – | ◐ | ? | ◐ time module | ◐ overtime | – | – | ● Büro Plus | ◐ DATEV for invoices | ◐ WH, Make |
| awork | DE agencies PM | €5 / 15 / 23 | – | ● | ● | ● (K) | – | – | – | – | ● (K) | – | – | ? | ● Standard+ | – | – | ◐ retainers | – | – | ● REST (Enterprise) |
| ZEP | DE professional services | Track €9 / Control €19 / Ops €29 / Biz €39; Clock €4.50 | – | ● | ● | – | ● AI chat booking | ● RFID terminal €15/mo | ● RFID | – | – | – | ● | ● | ● | ● overtime | ◐ | ● planned vs actual | ● incl. XRechnung | ● DATEV, LODAS | ● REST and SOAP |
| Projektron BCS | DE enterprise PM/ERP | from ≈€60/mo or licence ? | – | ● | ● | ● suggests from appointments | – | – | – | – | – | – | ● | ● | ● | ● | ◐ | ● | ● | ● | ● |
| Timing (macOS) | Mac individuals, small teams | $10/mo Pro; Connect $168/yr | 30-day trial | ● | ● retroactive | ● calendar, reminders, meeting detection | ● **best-in-class Mac capture**, rules, AI | – | – | – | ● native and menu bar | ◐ iOS Screen Time import, web timer | – | – | – | – | – | – | ◐ billing status, GrandTotal | – | ● Web API, Zapier, **MCP** |
| Tyme (Apple) | Apple freelancers, small teams | subscription (K) | 14-day trial | ● parallel timers | ● | ● edit as calendar | – | – | – | ● geofence clock-in | ● | ● Watch complication, widgets, Siri | – | – | – | ● over/under time | ● ArbZG-compliant timesheets | ● | ◐ Lexware, sevdesk, GrandTotal | – | ● plugin API, AppleScript, MCP |
| Hours (iOS) | iOS individuals | – | – | ● | ● | – | – | – | – | – | – | ● Watch | – | – | – | – | – | – | – | – | – |
| Toggl Plan | planning | $9+ ? | ● Solo | – | – | ● timeline | – | – | – | – | – | – | – | – | ◐ | – | – | – | – | – | ◐ |
| Float | resource scheduling | $7 / $12 per scheduled person | – (guests free) | ◐ Pro | ● logged time | ● | – | – | – | – | – | – | – | – | ● time off | ● capacity | – | ● margin | – | – | ● API |
| Runn | resource planning | $7 / $11 per resource, minimum 20 | – | – | ● timesheets (Standard) | ● | – | – | – | – | – | – | – | – | ● | ● capacity | – | ● rate cards, planned vs actual | – | – | ● API |
| Teamdeck | resources, timesheets, leave | ≈$2–3.60 ? | – | ● | ● | ● | ◐ ? | – | – | – | – | – | ● leave | – | ● | ● | – | – | – | – | ◐ |
| Jibble | attendance, frontline | free; paid ≈$2–11 ? | ● unlimited users | ● | ● | – | ● desktop | ● kiosk and **face recognition** | – | ● GPS, geofence (2 free) | ● | – | ● | ? | ● accruals | ● overtime alerts | – | – | – | ◐ CSV/XLS | ● API |
| Hubstaff | remote teams, monitoring | $4.99 / 7.50 / 10 / 25 | trial | ● | ● | – | ● **screenshots, activity %** | – | – | ● job sites, geofence | ● | – | ● (K) | ? | ● Grow+ | ● daily limits | – | ● | ● payments | ◐ payroll | ● |
| BambooHR Time | US HR suite | bundled | – | ● | ● | – | – | ● physical clocks | – | ● geolocation | – | – | ● one click | – | ● | ● 50-state overtime rules | – | – | – | ● payroll | ● (K) |
| Deel Time | global payroll | included in contract | – | ● | ● | – | – | – | – | – | – | – | ● | – | ● | ● thresholds, multipliers | ◐ country configs | – | – | ● Deel payroll | ● |
| Google Calendar Time Insights | personal analytics | Workspace Business+ | – | – | – | ● | ◐ meetings only | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| MS Viva / Outlook | focus booking | M365 | – | – | – | ● | – | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| Sunsama | timeboxing | ≈$16–20 | trial | ● focus | – | ● 2-way timeboxing | – | – | – | – | ● | – | – | – | – | – | – | ◐ estimates | – | – | ◐ |
| Akiflow | timeboxing, inbox | ≈$19–34 | trial | – | – | ● 2-way | – | – | – | – | ● | – | – | – | – | – | – | – | – | – | ● MCP (2026) |

---

## 2. Per-product notes

### Clockodo (DE, Kiel)

**Who it is for:** German SMBs, agencies, law firms, consultancies. Rated about 4.7 on OMR with more than 1,000 reviews.

**Pricing (official):**
- Two product lines:
  - Working time only: Basic €4 (yearly €3.80), Basic Plus €6.
  - Project time: Pro €10 (€9.50), Pro Plus €12 (€11.40).
- Free for 1 user, but without locking, absences, team rights or logo-free PDFs.
- 14-day trial; individual quote above 20 users.

**Entities:** customers → projects → subprojects; services ("Leistungen"); lump sums (material, travel); teams; roles; hourly rates.

**Tracking:**
- Stopwatch plus manual entry; live or retroactive.
- Browser, desktop, mobile (offline) and a terminal (tablet with PIN, per a third-party source).
- **AI voice time entry**, AI-improved descriptions, AI invoice texts.

**Working time:**
- ArbZG rules with warnings for employee and employer, adjustable for collective agreements.
- Automatic break deduction, target hours, time account ("Stundenkonto") with a live plus/minus balance, overtime reduction.
- Edited entries are flagged; locking of entries.

**Absences:** entitlements, public holidays, approval workflow, leave calendar.

**Projects:** budgets, **interval budgets** (budget per month or period), budget warnings (Pro Plus), rates, lump sums, customer and project reports.

**Other:**
- PDF and CSV reports, digital signature, import/export, backup (automatic only on Plus tiers).
- Open API (v2 to v4) and webhooks (Pro: 1 webhook with 3 events; Plus: unlimited).
- **Official MCP server** (mcp.clockodo.com), SSO, time zones and currencies.

**Complaints:**
- Functional rather than pleasing UI; too many clicks per entry; dashboard at times cluttered.
- Setup and documentation unclear; rounding not configurable enough; backups cost extra.
- New features only in the top tier; occasional browser hangs.
- Missing reminders when a clock runs too long; no built-in invoicing.

**Sources:**
- https://www.clockodo.com/de/preise/
- https://www.clockodo.com/de/arbeitszeiterfassung/
- https://www.clockodo.com/en/api/
- https://support.clockodo.com/en/help-center/how-do-i-create-webhooks-in-clockodo
- https://www.clockodo.com/en/blog/clockodo-mcp-server-connecting-ai-agents-to-clockodo/
- https://omr.com/de/reviews/product/clockodo
- https://www.business-on.de/clockodo-erfahrungen.html
- https://www.getapp.de/software/113751/clockodo
- https://www.fastlancer.org/fastlancer-blog/beste-zeiterfassung-kmu/

### Clockify (CAKE.com)

**Who it is for:** budget-conscious teams worldwide. Free plan for up to 5 users (the FAQ says 4 invited people).

**Pricing:**
- Basic $3.99, Standard $5.49, Pro $7.99, Enterprise $11.99 (annual).
- **Kiosk-only "limited seats"** from $0.79: a cheap seat for frontline staff without email.

**Feature depth (official table):**
- Timer, manual entry, timesheet, calendar, auto tracker, pomodoro, idle detection, favorites, split time, required fields, add time for others.
- Kiosk with PIN, QR, photo capture and multiple kiosks; breaks.
- Time off with policies and requests; targets and reminders; lock timesheets.
- Custom fields; **force timer** (no manual entry allowed); GPS; activity monitoring.
- Billable rates with **historical rates**, task rates, rounding; attendance and overtime report.
- Labor cost and profit, budgets and estimates, forecasting, alerts.
- Expenses, invoicing with recurring invoices, scheduling and recurring assignments.
- Approvals with a manager role; data regions (EU, UK, US, AU); SSO, SCIM, audit log.

**API:** 20 req/s on paid plans (50 on Enterprise), up to 100 webhooks.

**Complaints:** feature gating across 4 tiers; UI dense; mobile weaker (K).

**Sources:**
- https://clockify.me/pricing
- https://clockify.me/learn/resources/paid-features-explained/
- https://fitsmallbusiness.com/clockify-review/

### Toggl Track

**Pricing:**
- Free (3 users), Starter $9/12, Premium $16/24, Enterprise on quote.
- Add-ons: Time Off $2, Capacity $5–6.

**Tracking:**
- Manual and real-time timer, focus mode, duration-only, split logs.
- **Timeline** records all desktop activity (Windows and Mac); **Autotracker** starts timers by keyword triggers; idle detection; browser-extension auto-track.
- Calendar view with Google and Outlook integration. **Auto-track calendar events** creates entries within about 5 minutes of event start; past or all-day events are skipped.
- 2026 "Toggl 2.0" planner: drag tasks from a backlog onto the day, resize, press play.

**Team and billing:**
- Approvals (Premium), lock logs.
- Billable rates (Starter), role and member rates (Premium).
- Fixed-fee projects, profitability and labor-cost reports, budget alerts, SSO.

**Apple:**
- Toggl's own iOS app has the Watch app, Live Activity, Dynamic Island, widgets and Siri Shortcuts.
- The third-party **Timery** adds a richer widget, Live Activity and Watch experience on top of the Toggl API.

**API:**
- API v9 plus webhooks API; rate-limited since 2025 (Free 30 requests/h, Starter 240/h, Premium 600/h).
- Webhooks: 2 (Starter) or 3 (Premium) per workspace.
- MCP/CLI.

**Complaints:**
- Mobile app much weaker than desktop; tier gating; unintuitive for non-technical users.
- Slow support; sync issues; reports limited to 1 year.
- The 2025 API limits angered power users.

**Sources:**
- https://toggl.com/track/pricing/
- https://support.toggl.com/integrating-calendar-view-with-google-and-outlook-calendars
- https://community.toggl.com/t/all-the-ways-to-auto-track-your-time/567
- https://support.toggl.com/api-webhook-limits
- https://engineering.toggl.com/docs/track/
- https://www.capterra.com/p/247745/Toggl/reviews/?page=4
- https://clockify.me/reviews/toggl-track-review
- https://www.macstories.net/reviews/timerys-updated-widgets-enable-starting-and-stopping-timers-pagination-and-more/
- https://toggl.com/apps/mobile/ios

### Harvest

**Pricing:**
- Free (1 seat, 2 projects), Teams $9/11, Enterprise $14/17.50.
- **New 2026 usage-based fees** for extra invoices, projects, clients and tasks; amounts not shown on the pricing page.

**Strengths:**
- Time → invoice flow (QuickBooks, Xero, Stripe); expenses; estimates.
- Team capacity and utilization reports; billable and cost rates.
- Approvals with **auto-lock on a schedule**, Enterprise only.
- Required notes; activity log; Forecast (planning) integration.

**API:** v2 with time entries and approvals endpoints. Native webhooks are reportedly missing (unverified).

**Complaints:** "too limited", missing PM features; notifications not configurable; the price change is criticised.

**Sources:**
- https://www.getharvest.com/pricing
- https://help.getharvest.com/api-v2/timesheets-api/timesheets/time-entries/
- https://support.getharvest.com/hc/en-us/articles/360048181832
- https://www.g2.com/products/Harvest/reviews
- https://www.avaza.com/?p=27837

### Timely (formerly Memory.ai)

**Pricing:** Starter $9, Premium $16, Unlimited $22, Enterprise. No free plan.

**Core:**
- **Memory tracker**: a background app that logs titles and timestamps of active apps, documents, sites and meetings into a private timeline.
- **AutoSheet** (Sept 2025): AI drafts the timesheet; the user reviews and submits. Only approved entries are shared with the team.

**Other:**
- Planning (planned time), capacity (Premium+), budgets with milestones and recurring budgets.
- Sync integrations (Jira, Asana, Linear, QuickBooks…), API, MCP access.
- ISO 27001, EU data residency.

**Gaps:** no approvals, no attendance or labor-law features.

**Complaints:** price; no free tier; manual-only without the tracker.

**Sources:**
- https://www.timely.com/pricing
- https://www.timely.com/help/handbook/autosheet/memory-101/
- https://www.timely.com/changelog/2025-09-15-autosheet-ai-launch/
- https://www.jibble.io/?p=12650
- https://thedigitalprojectmanager.com/tools/timely-review/

### Everhour

**Pricing:** Free (5 seats), Team $8.50 (minimum 5 seats).

**Positioning:** a timer embedded inside Asana, ClickUp, Trello, Jira, GitHub and Notion.

**Features:**
- Budgets in hours or money with alert thresholds; weekly timesheet submit and approve.
- Lock time by rule; time off; resource schedule; invoices; expenses.

**Complaints:** no supervisor role for approvals; free tier is narrow.

**Sources:**
- https://everhour.com/pricing
- https://thedigitalprojectmanager.com/tools/everhour-review/
- https://www.getapp.com/project-management-planning-software/a/everhour/reviews/bc85ce0ba8/

### Tempo Timesheets (Jira)

**Pricing:** tiered per Jira user ($10 flat up to 10 users, $5.99 for 11–100, down to $0.28). The licence must match the Jira user count, which is criticised as paying for non-trackers.

**Features:**
- Worklogs on issues; timesheet, calendar and list views.
- Team- and project-level approvals; once a period is approved it is closed for logging.
- Tempo accounts (billing buckets), work attributes (custom fields), holiday and workload schemes.
- AI suggestions; Google/O365 calendar and IDE integrations (GitHub, GitLab, JetBrains, VS Code).
- Capacity planner; API and webhooks.

**Sources:**
- https://www.tempo.io/pricing/jira-time-tracking
- https://toggl.com/blog/tempo-alternatives
- https://community.atlassian.com/forums/Jira-questions/Looking-for-Tempo-alternative-because-of-the-way-of-pricing/qaq-p/1964328

### TimeCamp

**Pricing:** Free (unlimited users), Starter $3.99, Premium $6.99, Ultimate $9.99, Enterprise.

**Features:**
- Automatic tracking with **keyword rules** on the free tier; GPS free.
- Attendance, time off and overtime (Starter).
- Apps, URLs, window titles and activity levels; **private time** (Premium).
- Screenshots, approvals, remote-work detection (Ultimate); kiosk and geofencing (Enterprise only).
- Budgets and alerts; invoicing; pivot table; data warehouse and BI.

**Sources:**
- https://www.timecamp.com/pricing/
- https://clockify.me/reviews/timecamp-review

### Kimai (open source, AGPL)

**Pricing:** self-host free; cloud €2.99 (Standard) / €3.99 (Professional). Professional adds working-hour account, holidays, vacation, sick leave, expenses, custom fields, tasks, customer portal, kiosk and SAML.

**Entities:** customer (with currency and contacts) → project (order number, budget) → activity (global or per project); teams restrict visibility; tags.

**Modes:**
- Normal; time-clock (punch in/out only); duration-only.
- Parallel records allowed or not.

**Locking:** exported records get locked.

**Invoicing:** templates (PDF, DOCX) and **e-invoices: XRechnung 3.0, ZUGFeRD/Factur-X, CII, UBL**.

**Plugins:**
- Working contract plugin: per-weekday expected hours, overtime, vacation from overtime, half days, absence approval, monthly PDF.
- Customer portal (secret URL).

**Other:** LDAP/AD, SAML, TOTP 2FA, JSON API.

**Sources:**
- https://www.kimai.org/en/features
- https://www.kimai.org/en/pricing
- https://kimai.org/store/controlling.html
- https://kimai.org/documentation/plugin-contract.html

### MOCO (DE, Zürich/Hamburg)

**Pricing (third-party):** Core €15, Pro €19–21, Unlimited €24. 30-day trial.

**What it is:** agency PSA covering:
- leads and offers;
- project and working time (stopwatch per project and service; time can come from calendar events; browser widget);
- target/actual time account and vacation account;
- capacity and resource planning;
- invoices in corporate design with email sending, forecasts and delivery notes;
- expenses with OCR;
- CRM light with CardDAV;
- accounting export, API, webhooks, Zapier and Make.

**Notable:** a blog post on "visual control of legal requirements" in time tracking (ArbZG hints).

**Complaints:** mobile app lacks desktop functions; price rises.

**Sources:**
- https://www.mocoapp.com/funktionen
- https://mocoapp.com/en/features/2-time-tracking/content/57-time-tracking
- https://www.mocoapp.com/en/blog/828-time-tracking-visual-control-of-legal-requirements
- https://trusted.de/moco-kosten
- https://www.capterra.com/p/201708/MOCO/pricing/
- https://omr.com/de/reviews/product/moco

### Personio (Attendance and Absence)

**Pricing:** quote only, per employee per month; Core plus apps. Time and attendance appears in "Core Pro" (Capterra).

**Attendance:**
- Work schedules; up to **2 break rules per schedule**, each with one mode: alert, block saving, or auto-add the missing break. Not retroactive; not applied to imports.
- Overtime from schedules, with **overtime limits and alerts**; absence types can be excluded from overtime.
- Projects in attendance (v2 API).

**Absence:** hourly absences, half days, approvals, accruals (K).

**API:** v2 Attendances and Absences GA; create, update and delete webhooks for attendance periods and absence periods; webhook event log.

**Gaps and complaints:**
- Attendance and absence are designed as separate features.
- 11-hour rest period not mappable (community question unanswered).
- Cannot restrict edits of entries older than N days.
- Reviewers call it "only hours per day, no activities"; buggy at times.
- Mobile app rated 2.5 stars on the App Store; slow support.

**Sources:**
- https://dev.classmethod.jp/en/articles/personio-attendance-timeoff/
- https://community.personio.com/attendances-absences-87/display-of-regulations-from-the-arbzg-1828
- https://developer.personio.de/changelog/attendance-and-absence-webhooks-ga
- https://developer.personio.de/docs
- https://omr.com/de/reviews/product/personio/all/3
- https://www.capterra.com.de/reviews/158622/personio
- https://www.capterra.com/p/158622/Personio/pricing/

### Factorial

**Pricing:** from about $8 per employee, modular.

**Clock-in:** mobile app, **QR code**, **facial recognition**, geolocation with a configurable radius (coordinates only at clock-in/out).

**Working time:**
- Shifts (automatic, bulk, rotating).
- Overtime compensation as time off; "bank of hours" counter with visibility control; manager authorisation for overtime.

**Sources:**
- https://factorialhr.com/time-tracking-software
- https://help.factorialhr.com/time-tracking
- https://factorialhr.com/pricing-plans
- https://www.capterra.com/p/168685/Factorial-HR-Software/

### Papershift

**Pricing:** sold as bundles (€57.60 / 86.40 / 129.60 per month on yearly billing) plus €39/month base support.

**Plans:**
- Core: time clock via phone, tablet or browser; employee-specific break rules; individual target hours; absences.
- Premium: extended break logic and shift planning.
- Professional: automatic shift filling, absence rules and blocking periods, **DATEV/LODAS export** with flexible settlement periods, GoBD-compliant change log, bulk import and export.

**Complaints:** complex setup (break rules); schedules hard to print.

**Sources:**
- https://www.papershift.com/preise
- https://www.fastlancer.org/fastlancer-blog/papershift-review/
- https://omr.com/de/reviews/product/papershift/all

### TimeTac (AT)

**Positioning:** attendance-first.

**Capture:**
- Terminals (fingerprint or chip), **NFC**, and the **"Zeiterfassungswürfel"**: a physical cube you turn to switch activity.
- Automatic background tracking; desktop app; mobile with **GPS and geofencing, also offline**.

**Working time:** models for flex, shift, part time and home office; cumulative flex accounts with a rule set and **traffic-light logic**; annual working-time accounts.

**Also:** shift planning, absence management, project time, digital personnel file, DATEV and Payroll Connect, API. Pricing on quote.

**Sources:**
- https://www.timetac.com/de/funktionen/
- https://www.timetac.com/de/preise/
- https://new.timetac.com/de/zeiterfassung-software/
- https://www.hrworks.de/partner/integrationen/timetac/
- https://www.business-on.de/timetac-erfahrungen.html

### clockin (DE, trades and field service)

**Pricing:** Starter €3.90, Pro €6.70, Expert €13.50 on 12-month terms; €10/month platform fee under 5 users.

**Paid modules:**
- Projects & Documentation from €39/month.
- Shift planning from €24.
- Quotes & invoices from €19.
- Warehouse from €12.
- AI phone assistant €29–149.
- AI video documentation and AI meeting notes.

**Time capture:**
- Browser, app and tablet terminal; clock in/out, breaks, **trips**, retroactive entries.
- **Activity stamping** (switch activity with one tap).
- Location stamping; GPS; travel details (transport, route, cost).
- Work schedules with automatic break deduction.
- Corrections with **history and a reason**.
- **Monthly closing**; **crew stamping ("Kolonne")**: one device for the whole crew.

**HR:** absences with substitution; iCal sync; tasks with push notifications.

**Office:** time and leave account reports; **ArbZG warnings**; security log; 26 languages; **voice input**.

**Integrations:** deep DATEV (payslip download, timesheets, master-data sync, tax-advisor link); Lexware, sevdesk and others; Datafox terminals (NFC); Personio; Entra SSO.

**Sources:**
- https://www.clockin.de/preise
- https://www.clockin.de/en/time-tracking-large-businesses
- https://trusted.de/clockin
- https://omr.com/de/reviews/contenthub/zeiterfassung-app-handwerk

### Crewmeister (DE)

**Pricing:** ultra-cheap tiers Go, Easy and Pro (€1.50 / 2 / 3, second column €0.75 / 1 / 1.50; meaning unclear); shift planner from €2; DATEV from €0.60.

**Features:**
- App, browser and terminal; GPS; project time.
- Vacation planner with sick leave; overtime account.
- **Surcharges** (night, Sunday, holiday) in Pro; per-team permissions.

**Reviews:** praised as very intuitive (758+ OMR reviews).

**Sources:**
- https://crewmeister.com/de/preise/
- https://omr.com/de/reviews/product/crewmeister
- https://www.ordio.com/alternativen/crewmeister-vergleich

### HERO (trades ERP)

**What it is:** full trades software (quotes, invoices, project folder, "Baustellenplaner" planning board). Time tracking via app, synced to the project folder; working-time account and holiday planning in the employee file; Lexware Office payment sync.

**Pricing:** "from" prices only, roughly €49 to €119+ per month per user; sources conflict.

**Complaint:** missing automatic break deduction (per a review).

**Sources:**
- https://www.softguide.de/programm/hero
- https://www.gruenderkueche.de/empfehlungen/hero-handwerker-app-test/
- https://www.lexware.de/partner/hero/
- https://omr.com/de/reviews/product/hero-handwerkersoftware

### Craftnote (trades, site communication)

**Packages:**
- Baustelle €14.90: project chat, digital time clock on phone, photo and PDF docs.
- Büro €29.90: project-based time tracking, CSV/XLSX export, webhooks and Make.
- Büro Plus €49.90: quotes and invoices, dunning, GoBD numbering, DATEV export.

**Add-ons:**
- Zeit-Modul €49.90/month: vacation requests, absences on the planning board, overtime, leave balances.
- Vehicle GPS €24.90 per tracker: automatic mileage log.

**Terms:** one-year contracts with three months' notice.

**Sources:**
- https://craftnote.de/preise/
- https://omr.com/de/reviews/product/craftnote/pricing

### awork (DE)

**Pricing:** Basic from €5, Standard €15, Professional €23, Enterprise.

**What it is:** a PM tool with time tracking in all plans; personal planner and timeline (Basic); workload view and team structure (Standard+); absences (Standard+); retainer budgets; global time evaluations (Professional); REST API (Enterprise); awork AI add-on from €15.

**Gaps:** no invoicing.

**Sources:**
- https://www.awork.com/de/preise
- https://www.fastlancer.org/fastlancer-blog/awork-review/
- https://quasa.io/de/media/awork-kostet-weniger-moco-bringt-die-rechnung-gleich-mit

### ZEP (DE)

**Pricing:**
- Clock (time only) €4.50; Track €9; Control €19; Operations €29; Business €39.
- Add-ons: resource planning +€5, tickets +€4, **RFID terminal rental €15 per terminal per month**.

**Features:**
- Project and working time; absences and overtime; travel expenses.
- **AI chat with automatic booking**.
- Project controlling (target vs actual, live margin); planning with **overbooking protection**.
- Quotes and invoices incl. XRechnung; supplier management.
- DATEV (invoices, payroll, documents), Personio, Jira; REST and SOAP; offline apps.

**Sources:**
- https://www.zep.de/preise
- https://zep.de/en/use-cases/project-time-tracking
- https://www.taxandbytes.de/tools/projektmanagement/zep/preise

### Projektron BCS (brief)

**What it is:** an enterprise PM/ERP suite (Scrum, PRINCE2, Gantt, tickets, CRM, invoicing). Its time booking **suggests entries from the day's appointments, tasks and tickets**. Steep learning curve. Licence or cloud, from about €60/month.

**Sources:**
- https://www.capterra.com/p/173655/Projektron-BCS/reviews/?page=3
- https://trusted.de/projektron-bcs
- https://www.taxandbytes.de/tools/projektmanagement/projektron-bcs/preise

### Timing (macOS)

**Pricing:** Professional $10/month; Expert (2 Macs); Connect $168/year (teams, MCP, API, two-way sync).

**Capture:**
- Automatic tracking of apps, documents (file paths), URLs; 8+ browsers.
- **AI chats identified per conversation** (ChatGPT, Claude, Cursor); idle detection.
- Calls and meetings; **prompt to log time after a call**; calendar and reminders; iOS Screen Time import.

**Organising:**
- Drag-and-drop timeline that merges blocks.
- **Rules created by Option-drag**; exclusion list.
- AI summaries, AI grouping and suggested entries ("Entry-O-Matic").

**Other:**
- Productivity score in the menu bar.
- Billing status (billable, billed, paid); rounding at report time without changing data; GrandTotal plug-in.
- Teams see only aggregate project times (privacy by design); local-first with optional sync; incognito discarded.
- Linear, ClickUp and Clio two-way sync; Web API; Zapier; **MCP**.

**Gaps:** not a native iOS tracker; no attendance, approvals or law features.

**Sources:**
- https://timingapp.com/
- https://timingapp.com/pricing
- https://timingapp.com/blog/google-calendar-time-insights.md

### Tyme (Apple-native, DE)

**Platforms:** Mac, iPhone, iPad, Watch, with sync.

**Tracking:**
- **Multiple parallel timers**; global hotkeys.
- Billable and non-billable tasks; **mileage as a task type**; expenses.
- **Automatic break recording**; **geofence auto clock-in/out**.

**Reminders:** forgotten timer, deadline, daily hours reached, focus breaks, missing bookings.

**Reports and export:**
- Over/under time and planned times; calendar integration (edit entries as calendar events).
- PDF, CSV and JSON export, with **ArbZG-compliant timesheets**.
- Invoices in Lexware Office, sevdesk, GrandTotal, WISO.

**Teams:** admin and member roles; budgets; rates.

**Apple and automation:** Watch complication; widgets; Siri Shortcuts ("how much did I work today"); AppleScript; plugin API; MCP server.

**Sources:**
- https://www.tyme-app.com/en/

### Hours (iOS)

**What it is:** Apple Design Award winner (Tapity), later sold to Five Pack Creative. Known for its visual timeline and one-tap switching on iPhone and Watch. Status today is unclear.

**Sources:**
- https://techcrunch.com/2014/07/17/apple-design-award-winner-tapity-launches-hours-a-time-tracking-app
- https://dallasinnovates.com/?p=13210

### Toggl Plan, Float, Runn, Teamdeck (resource planning)

**Float:**
- $7 (Starter) / $12 (Pro) per scheduled person; guests free.
- Scheduling, capacity, time off, placeholders, project scoping with role suggestions.
- Pro adds time tracking (logged vs scheduled), rate cards with multiple currencies, cost estimation, live dashboards.

**Runn:**
- Lite $7, Standard $11 per resource (minimum 20); free trial.
- Tentative projects, placeholders, capacity and utilization charts, skills and tags, project financials.
- Timesheets (Standard); planned vs actual; budgets by phase; Harvest and Clockify sync.

**Teamdeck:** scheduling, timesheets and leave in one calendar; cheap.

**Toggl Plan:** timeline and board planning, no time tracking.

**Sources:**
- https://www.float.com/pricing
- https://www.runn.io/pricing
- https://thedigitalprojectmanager.com/tools/runn-review/
- https://www.capterra.com/p/226070/teamdeck/
- https://www.capterra.com/p/140685/Teamweek/pricing/
- https://thedigitalprojectmanager.com/tools/toggl-vs-float/

### Jibble

**Pricing:** free for unlimited users, including GPS, **face recognition and selfie**, PIN, and 2 geofences.

**Features:**
- Kiosk; offline clock-in.
- Overtime calculation and alerts; approvals by pay period; leave with accruals.
- Projects; CSV/XLS payroll export; Slack and Teams bots; QuickBooks, Xero, Deel.

**Complaint:** face recognition unreliable.

**Sources:**
- https://www.jibble.io/pricing
- https://fitsmallbusiness.com/jibble-review/
- https://www.getapp.com/time-tracking-software/a/jibble

### Hubstaff

**Pricing:** Starter $4.99, Grow $7.50, Team $10, Enterprise $25.

**Features:**
- Activity % from keyboard and mouse; screenshots (up to 3 per 10 min, blur option).
- App and URL tracking; GPS, job sites and geofences; work orders.
- Time off, invoices and payments (Grow); scheduling, expenses and **daily limits** (Team).

**Criticism:** surveillance (Privacy International); employee resentment.

**Sources:**
- https://hubstaff.com/pricing
- https://hubstaff.com/hubstaff-pricing-guide
- https://privacyinternational.org/examples/hubstaff
- https://tech.co/news/employee-monitoring-software-divides-opinion

### BambooHR and Deel (brief)

**BambooHR:**
- Time tracking via web, mobile with geolocation, and physical clocks.
- **Automatic overtime for all 50 US states**, shift differentials.
- One-click approvals from the notification email; reminders; payroll-hours report.

**Deel:**
- Capture → approve → sync to payroll for any worker type.
- Daily and weekly thresholds, multipliers, public holidays; country-specific compliance configs (DE, FR, ES…); included in the contract.

**Sources:**
- https://www.bamboohr.com/platform/time-and-attendance/time-tracking
- https://www.bamboohr.com/blog/bamboohr-time-tracking
- https://www.deel.com/solutions/payroll/time-tracking/
- https://www.deel.com/blog/introducing-time-tracker/

### Calendar-based tracking (Google, Microsoft)

**Google Calendar Time Insights** (Workspace business tiers only):
- Sidebar bar of focus vs meetings vs unanswered, against a 3-period average.
- Breakdown by meeting type or by **color labels** (custom categories since 2022); "people you meet with".
- Counts only accepted, busy events with at least one other guest, under 8 hours.

**Microsoft:**
- No native project timesheet. Project Online timesheets were reportedly retired Sept 2026.
- Viva Insights only books focus and break time.
- Third parties (ClickTime, TimeSolv, Timewatch) turn Outlook events into suggested entries.

**Sources:**
- https://support.google.com/calendar/answer/10738043?hl=en
- https://workspaceupdates.googleblog.com/2022/08/color-categorization-time-insights-google-calendar.html?m=0
- https://www.lucensoftware.com/blog/best-time-tracking-software-microsoft
- https://support.microsoft.com/lt-lt/viva/insights/time-management-features-in-viva-insights
- https://www.clicktime.com/integrations/outlook

### Sunsama and Akiflow (timeboxing UX)

**Sunsama:**
- Guided **daily planning ritual**: pick tasks, estimate, drag into calendar blocks.
- Two-way Google and Outlook sync; focus mode; **daily shutdown ritual**; weekly objectives; actual vs estimate.
- Tasks pulled from Gmail, Slack, Asana, Notion, GitHub…

**Akiflow:**
- Universal inbox (Gmail stars, Slack, Jira…) → manual drag time-blocking; two-way calendar with conflict detection.
- Hosted MCP server (June 2026).
- Complaint: laggy mobile.

**Sources:**
- https://clickup.com/blog/sunsama-review/
- https://www.sunsama.com/llms.txt
- https://www.morgen.so/de/blog-posts/akiflow-review
- https://www.usecarly.com/blog/akiflow-review/
- https://reclaim.ai/blog/akiflow-vs-reclaim

---

## 3. German legal frame (ArbZG), relevant to rule checks

Statute (K, settled law):
- §3: maximum 8 h/day, extendable to 10 h if the average stays at 8 h over 6 months or 24 weeks.
- §4: breaks of 30 min for more than 6 h and 45 min for more than 9 h, splittable into blocks of at least 15 min; no stretch longer than 6 h without a break.
- §5: 11 h uninterrupted rest.
- §§9–11: Sunday and public-holiday work, with compensatory rest days.
- §16(2): record hours beyond 8 h/day; keep records 2 years.
- BAG 13.9.2022 (1 ABR 22/21) and EuGH 2019 (CCOO): employers must record working time.

Reform status (Nov 2026):
- BMAS Referentenentwurf (June 2026): **electronic recording of start, end and duration on the same day**, form not prescribed.
- Planned exemption for small firms (≤10 employees reported); collective agreements may allow non-electronic recording; staggered transition periods.
- Also planned: a shift toward a **weekly maximum** instead of a daily one.
- Political revision is expected in autumn 2026; entry into force late 2026 or 2027.

What the tools implement:
- Personio: break rules with alert, block or auto-add.
- Clockodo and clockin: ArbZG warnings.
- Papershift: break logic.
- Tyme: ArbZG-compliant timesheets.
- **None found that models the 11 h rest check, the 6-month 10 h averaging, and Sunday compensatory rest together.**

Sources:
- https://www.haufe.de/oeffentlicher-dienst/personal-tarifrecht/gesetz-zur-erfassung-der-arbeitszeit_144_592420.html
- https://www.freshfields.com/de/unser-denken/briefings/2026/06/ruckschritt-bei-der-arbeitszeitreform
- https://www.handwerksblatt.de/themen-specials/arbeitszeit-erfassen-aber-wie/neues-arbeitszeitgesetz-das-steht-drin
- https://www.sage.com/de-de/blog/arbeitszeitreform-2026-in-deutschland-elektronische-zeiterfassung-trifft-flexible-wochenarbeitszeit/

---

## 4. Union of features ("everything any tool does")

**Entities:**
- Organisation, workspace; client (with currency and contacts), project, subproject or phase.
- Task or issue; service, activity or "Leistung"; lump sums (material, travel).
- Tags; custom fields on entries and on users; work attributes (Tempo); billing accounts (Tempo accounts).
- Cost center; team, department, roles, permissions.
- Placeholder people and skills (Runn, Float); job sites and locations; vehicles.
- Rate cards: user, role, project, task, customer, **historical**, multi-currency; cost rates vs bill rates.

**Capture:**
- Timer (single or parallel); manual entry, duration-only, start/end; split entry; favorites and templates; required fields; force-timer mode.
- Retroactive entry; corrections with history and a reason; add time for others; crew or bulk stamping ("Kolonne").
- Activity stamping (one-tap switch); idle detection with keep/discard; pomodoro or focus mode.
- Automatic capture of apps, docs, URLs, window titles and AI chats; keyword or rule-based auto-start.
- AI-drafted timesheets (AutoSheet, Entry-O-Matic, Tempo AI suggestions, ZEP AI chat); **voice entry** (Clockodo, clockin).
- Calendar import: auto-create entries from events, two-click conversion; meeting detection with "log the call?" prompt; Screen Time import.
- PM-tool embedded timers (Everhour, Tempo, browser extensions in 80+ tools).
- Kiosk with PIN, QR, photo or face; terminals (RFID, NFC, fingerprint); the TimeTac cube.
- GPS stamp; geofence enforcement and auto clock-in; offline mode.
- Mobile, desktop, menu bar, web, browser extension, Slack/Teams bots.
- Apple Watch with complication; widgets; Live Activities and Dynamic Island; Siri Shortcuts; global hotkeys; AppleScript.
- Trips and mileage; expenses with OCR.

**Views:**
- Day, week grid; month; calendar day/week with drag-resize; timeline of raw activity.
- List; team activity (who's working now); map of locations; planner or backlog → day (timeboxing).
- Capacity and utilization heatmaps; planned vs actual.

**Control:**
- Submit and approve weekly or per pay period; team- or project-level approvals; manager or supervisor role; one-click approval from email.
- Locking: manual, by period, auto-lock schedule, lock on export or invoice, monthly close.
- Audit log; GoBD change log; required notes; "only approved entries visible to the team"; private time.
- Reminders: missing time, timer running too long, daily target reached, deadline.

**HR and working time:**
- Work schedules: weekly hours, per-weekday targets, part time, flex, shifts (rotating, automatic filling), annual accounts.
- Time account with live plus/minus; overtime limits and alerts; overtime → time-off compensation; bank of hours; surcharges (night, Sunday, holiday); shift differentials.
- Absences:
  - vacation, sick, special leave, hourly, half day;
  - accruals and entitlement, carry-over (K);
  - substitution; blocking periods; approval workflows;
  - team leave calendar; public-holiday calendars per region.
- Break rules: auto-deduct, alert, block, auto-add.
- Labor-law warnings (ArbZG), US state overtime, country configs.
- Monthly PDF signed by employee (digital signature).

**Money and projects:**
- Budgets in hours or money: per project, task or phase, **interval or recurring budgets**, retainers, milestones.
- Estimates; alerts at thresholds; overbooking protection.
- Billable flag; rounding at report time; billing status (unbilled, billed, paid).
- Fixed-fee projects; profitability and labor cost; forecasting.
- Invoices incl. recurring, e-invoice (XRechnung, ZUGFeRD), dunning; payments (Stripe); hand-off to Lexware, sevdesk, QuickBooks, Xero, DATEV.

**Reports and exports:**
- Reports by any dimension; pivot; scheduled email reports; shareable links; customer portal.
- CSV, XLSX, PDF, DOCX, JSON, HTML.
- DATEV/LODAS payroll and DATEV accounting; BI or data-warehouse export.

**Platform:**
- REST and SOAP APIs, webhooks (per-object create/update/delete), **MCP servers** (Clockodo, Timing, Tyme, Timely, Toggl, Akiflow).
- Zapier and Make; SSO, SCIM, 2FA; data regions; self-hosting (Kimai).

---

## 5. Top differentiators worth copying (15)

1. **Draft, don't ask** (Timely AutoSheet, Timing Entry-O-Matic, Projektron suggestions): the system proposes the day's entries from activity, calendar, mail and tasks; the user confirms with one click or a gesture.
2. **Rules by demonstration** (Timing Option-drag): drag a raw activity onto a project once, and a rule is created for the future.
3. **Calendar is a first-class surface** (Toggl auto-entries from events, Tyme "edit entries as calendar events"): time entries and events live in one drag-resizable day/week canvas.
4. **Prompt after a call or meeting** (Timing): "log 42 min to X?" at the moment memory is fresh.
5. **Live time account in the menu bar** (Clockodo Stundenkonto, Timing menu bar): today's target vs actual and the plus/minus balance, always visible.
6. **Interval and recurring budgets with alerts** (Clockodo, Timely, Everhour), plus overbooking protection (ZEP).
7. **Activity stamping and crew stamping** (clockin): one-tap switch of activity; the foreman books the whole crew. Matches trades and carpentry.
8. **ArbZG check that is configurable by severity** (Personio: alert, block or auto-add break; clockin and Clockodo warnings). Ours should cover breaks, 10 h, 11 h rest, the 6-month average and Sunday compensatory rest, and none found covers all of these.
9. **Corrections with history and reason, plus monthly close** (clockin, Harvest auto-lock): audit-proof without stopping people from fixing mistakes.
10. **Geofence auto clock-in and automatic break recording** (Tyme): zero-click attendance on a Mac or iPhone at the workshop.
11. **Billing status and rounding only in reports** (Timing): raw data stays untouched; rounding is a view.
12. **Kiosk-only cheap seats** (Clockify $0.79): a shared Mac or iPad terminal with PIN or QR for workshop staff.
13. **Privacy by design** (Timing team sees aggregates only; Timely private timeline, only approved entries shared): the counter-position to Hubstaff surveillance.
14. **MCP and agent access** (Clockodo, Timing, Tyme, Timely, Toggl): the assistant can read, sort and book time. This fits alfa_os' assistant tools.
15. **Apple surface completeness** (Tyme, Timery): Watch complication, widgets, Live Activity, Siri "how much today", global hotkeys, parallel timers. Plus e-invoice and DATEV hand-off instead of building accounting (Kimai XRechnung, clockin DATEV depth).

---

## 6. Top complaints to avoid

- **Forgetting to start or stop the timer**: the number one complaint across Reddit and freelancer threads. Catching up at week's end is painful, and people quit after a few misses. Running-too-long timers are asked for in Clockodo reviews.
- **Too many clicks per entry**; functional, joyless UI (Clockodo); dense UIs (Clockify, Toggl for non-tech users).
- **Mobile is a second-class citizen**: Toggl, MOCO and Personio (2.5 stars) mobile apps lack desktop functions.
- **Feature gating across 4–5 tiers**; new features only in the top tier; per-Jira-user licensing (Tempo); usage fees (Harvest 2026); API rate limits introduced afterwards (Toggl 2025).
- **Surveillance** (screenshots, keystroke activity %) breeds distrust; unreliable face recognition (Jibble).
- **Attendance and absence as separate silos** (Personio); no 11 h rest check; edits to old entries not restrictable.
- **Setup complexity**: break rules (Papershift); clients and projects (Clockodo); learning curve (Projektron); unclear docs.
- **No invoicing, or invoicing only in the top package** (clockin, awork, Craftnote); missing automatic break deduction (HERO).
- **Sync failures** between desktop and web (Toggl); browser hangs (Clockodo); short report ranges (Toggl 1 year; Clockify Free 1 month).
- **Slow support** (Toggl, Personio); rigid contracts (Craftnote: one year, three months' notice).
