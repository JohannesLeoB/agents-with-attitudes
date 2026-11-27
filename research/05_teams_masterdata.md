# 05 — Teams, roles and master data across time-tracking and work tools

Research date: 2026-11-27. Scope: organisational model and master data (not endpoints or rate limits, see earlier reports).
Marking: **[V]** = read in an official help/API page during this research. **[S]** = taken from a search-result summary of official pages (page itself not fully read). **[U]** = unverified (prior knowledge, third-party source or inference). Check [U] items before building against them.

---

## 1. Comparison table

| Tool | Team concept | Nesting / multi-membership | Built-in roles | Who approves time / absence | Project number field | Cost-center concept | Per-member rate / budget |
|---|---|---|---|---|---|---|---|
| **Clockodo** | Company account > Teams; plus *Access groups* (rights bundles) [V] | Flat. One team per user (user review) [U]. Access groups: many per user [V] | Owner, Manager, Co-worker (worker) [S]; extra functions: Team leader, Absence manager [V]; fine rights per customer/project/service via access groups [V] | Team leader: change requests, absences; Absence manager: leave requests of assigned users [V] | `number` on projects and customers (string, optional, user-defined) [S] | None native [U] (services and customers act as the dimension) | Rates per customer/project/service/user (hourly rates managed in web) [S]; per-user rates [U] |
| **Clockify** | Workspace > User groups [V] | Flat groups; user in several groups [V] | Owner, Admin, Project manager, Team manager, Regular user (Member) [V] | Project manager: timesheets of own projects; Team manager: timesheets and time off of team (if enabled) [V] | None (no project code) [U]; custom fields on projects [U] | None [U] | Per-member billable/cost rate in project Access tab [S]; project templates (paid) [S] |
| **Toggl Track** | Organization > Workspaces > Groups (+ Teams with Team lead) [V] | Groups flat; users in many groups [U] | Organization admin, Workspace admin, Member, Project manager (per project), Project lead, Analyst (Premium), Team lead (add-on to a team) [V] | Team lead: edit team entries, approve time off (Time-Off module) [V]; timesheet approval role not confirmed [U] | No visible code; hidden `external_reference` on projects/clients/tasks for integrations [S] | None [U] | `project_users` with `manager`, `rate`, `labor_cost` [S]; project templates (`template_id`) [S] |
| **Harvest** | Account > People; managers get "assigned people" [S] | No teams object; manager→people assignment [S] | Member, Project Manager, People Admin, Accounting, Executive Manager, Administrator; custom roles derived from these [S] | Administrators all; managers for assigned people and managed projects; approval locks the week [S] | `code` on projects (optional, user-defined, API-writable) [V] | None [U] (tags on projects [V]) | `user_assignments` with hourly rate and budget (budget_by `person`) [V] |
| **MOCO** | Account > Teams (departments/locations) [V]; labels for temporary groups [V] | One team per person [V] | No fixed roles: rights per area, user roles defined in settings or per person [V] | Team lead (1st and 2nd) preselected for leave, expenses, time approval [V] | `identifier` ("P-123"), auto from number ranges, required only when ranges are manual; API-writable [S] | No explicit cost center in project API [S]; custom properties on projects [S] | Contracts = staff on project with hourly rate and budget [S]; billing_variant project/task/user [S] |
| **Kimai** | Teams (any number) [V] | User in several teams; several team leads per team [V] | User, Teamlead, Administrator, System-Admin; custom roles `ROLE_*` [V] | `approve_other_absence` for team leads/supervisors; monthly timesheet approval permission (`approve_times_contract`) [V] | Customer `number`, activity number exist [S]; project order number [U]; meta/custom fields via API [S] | None native [U] | Rates per customer/project/activity/user [U] |
| **Asana** | Organization > Teams > Projects (portfolios above) [S] | User in many teams [U] | Super admin, Admin, Member, Guest; project: Admin, Editor, Commenter, Viewer; custom roles (Enterprise) [S] | Timesheets & Budgets add-on: Draft/Submit/Approve/Reject flow [S]; reviewer assignment not confirmed [U] | None (no project number) [U]; custom fields [U] | None [U] | Budgets in add-on [S]; no per-member rate [U] |
| **ClickUp** | Workspace > Spaces > Folders > Lists > Tasks; "Teams" (user groups) [U] | Users in many teams [U] | Owner (one), Admin, Member, Limited member, Guest; custom roles (Enterprise) [S] | Timesheet approvals (approver; locks after approval) [S]; plan Business Plus+ [U] | Custom Task IDs per Space (auto prefix) [U] | None [U] | Billable rates per user/workspace [U] |
| **awork** | Workspace > Teams/departments [S] | User in several teams [U] | General permission role (one per user) + project roles that only add rights [S]; external users via awork Connect [S] | Not found [U] | Project `key` [U] | None [U] | Types of work with hourly rates [U] |
| **Personio** | Company > Offices/Departments/Teams; supervisor per employee [U] | Department + team per employee [U] | Configurable employee roles (permission sets) [S] | Configurable approval workflows (absence, attendance, profile changes) [S]; substitute approver [U] | Projects + subprojects (parent) via v2 API [S]; no number [U] | Cost centers as employee attribute (Kostenstellen) [U] | Project members endpoint [S]; no rates [U] |
| **Factorial** | Company > Legal entities > Workplaces > Teams [S] | User in several teams [U] | Admin, Manager, Employee + custom permission groups with scopes (entity/company) [S] | Team managers review/approve hours (permission) [S] | Projects + subprojects [S]; code [U] | Cost centers exist [U] | Rates by role, override per project/phase/client/employee [S]; budget types [S] |
| **Everhour** | Team > Team groups; member types employee/contractor [V] | One group per member (implied) [U] | Owner, Admin (customisable per area), Supervisor, Member, Limited member [S] | Admins/supervisors approve timesheets [U] | Projects synced from host tool; IDs prefixed by source (e.g. `as:` for Asana) [U] | None [U] | Member rates, project budgets [S] |
| **Jira + Tempo** | Jira project (KEY) + Tempo Teams; Tempo Accounts [S] | User in several Tempo teams [U]; team linked to many Jira projects [S] | Jira project permissions; Tempo: Team lead, team member roles, Team admin [S] | Tempo team lead approves team timesheets (team-based only) [S] | Jira project KEY (user-defined) [U]; Tempo account key [U] | **Tempo Accounts + Categories + Customers** = cost center model [S] | Tempo Cost Tracker / rates [U] |
| **monday.com** | Account > Workspaces > Boards; Teams [S] | User in several teams [U] | Admin, Member, Viewer, Guest; custom roles (Enterprise) [S] | No native approval (apps) [U] | Item ID auto; Auto-number column [U] | None [U] | None native [U] |
| **HERO** | Company > Mitarbeiter; Rollen- und Rechteverwaltung [S] | Not found [U] | Role/rights management [S] | Not found [U] | `project_nr` in GraphQL API [S] | Kostenstellen in accounting module [S] | Not found [U] |

---

## 2. Per tool

### Clockodo
- **Team:** "Teams" section, `+ Team`; optional team leader; leader need not be a member; leader becomes *supervisor* in team members' personnel data [V/S]. User reviews say one team per employee [U]. Separate *Access groups* bundle rights per customer, project or service; a lock icon shows whether a right comes from role or group [V].
- **Roles:** Owner, Manager, Co-worker; several administrators possible [S]. Functions on top: *Team leader* (sees team reports, time balances, absences, approves change requests; own change request for a member is approved at once; editing entries needs "Edit reports" right) and *Absence manager* (sees and approves leave requests of assigned users, mail notice, limited co-worker report) [V].
- **Master data:** Customers > Projects > Subprojects; Services (Leistungen) global, can be restricted per customer/project/subproject (none selected = all allowed) [S]. Project create needs `name`, `customers_id`; `number`, `active`, `billable_default` optional [S]. Customer has `number` too [S]. Subprojects can be completed individually [S]. Deactivate (`active=false`) rather than delete [S].
- **Team view:** co-worker reports, absence calendar, "Team requests" [S].
- Sources: https://support.clockodo.com/en/help-center/what-are-the-responsibilities-and-rights-of-absence-managers-and-team-leaders · https://www.clockodo.com/en/blog/new-feature-access-groups/ · https://www.clockodo.com/en/blog/team-leader/ · https://support.clockodo.com/en/help-center/how-do-i-create-a-team · https://www.clockodo.com/en/blog/restrict-services-per-customer-project-and-subproject/ · https://www.clockodo.com/en/blog/sub-projects-for-precise-project-management/ · https://docs.clockodo.com/

### Clockify
- **Team:** Workspace; *User groups* (Basic+) for bulk project access and report filters; a user can be in several groups; group added to a project's Access tab grants access to all members [V]. Team managers are assigned per user or per group [S].
- **Roles:** Owner (one, transferable; SSO, delete workspace), Admin (users, roles, groups, rates; no billing), Project manager (paid; own projects' time, details, tasks, access, approves those timesheets), Team manager (Standard+; team time, edit if enabled, approves timesheets and time off), Regular user (own time; sees public projects' entries unless "Hide time from users") [V].
- **Master data:** Client (optional, one per project), Project (name, client, color, billable, note, status, public/private), Tasks, Tags. Only admins create projects by default (setting) [S]. Rates: workspace, project, per member (Access tab), no client rate [S]. Templates paid [S]. Archive then delete [S]. No project code [U].
- **Team view:** Team Dashboard with "team activity" table: running timer per person, else last activity; sort by latest activity; can be disabled [S]. Time off module with approvals [S].
- Sources: https://clockify.me/help/administration/user-roles-and-permissions/who-can-do-what · https://clockify.me/help/administration/user-groups · https://clockify.me/help/projects/billable-rates · https://clockify.me/help/reports/dashboard · https://clockify.me/asana-time-tracking

### Toggl Track
- **Team:** Organization (billing, users, groups) > Workspaces (data). Groups in Admin Console for bulk assignment to projects/reports/workspaces [V]. Team lead is a role "on top" for a team [V].
- **Roles:** Organization admin, Workspace admin, Member, Project manager (per project; creator becomes manager), Project lead and Analyst (Premium), Team lead; custom roles Enterprise via Toggl CS [V/S]. Rates and labor costs only for admins or if granted per user [V]. Members may create projects/clients/tags if workspace allows [V].
- **Master data:** Client > Project > Task; Tags. Project users (`manager`, `rate`, `labor_cost`); templates (`template_id`); `external_reference` on projects, clients, tasks (hidden, set via payload, for integrations) [S]. No visible project number [U].
- **Team view:** Workspace Activity tab (most active members 7 days, last 20 entries) [S]; Time-Off module (sales) [V].
- Sources: https://support.toggl.com/access-rights-and-privileges · https://support.toggl.com/manage-your-teams-time-more-efficiently · https://community.toggl.com/t/projects-endpoints-get-workspace-projects/370 · https://engineering.toggl.com/docs/track/api/projects/

### Harvest
- **Team:** no team object; *Manager → assigned people* (Make people assignments for Managers) [S].
- **Roles:** Member, Project Manager (no rates, no approval), People Admin (people, no projects/rates/reports), Accounting (invoices, rates, reports), Executive Manager (almost all but rates edit/settings/billing), Administrator; custom roles from built-ins, closest built-in auto-picked [S].
- **Approval:** Administrators all timesheets; managers for assigned people and managed projects; approval locks the week [S].
- **Master data:** Client > Project > Task assignments + User assignments. Project create requires `client_id`, `name`, `is_billable`, `bill_by`, `budget_by`; optional `code`, dates, notes, `tags`, budget fields; `is_active` false = archived [V]. Budget by project/task/person, cost budgets [V]. Creating projects requires Admin or Manager with managed projects [V].
- **Integration hook:** time entry `external_reference {id, group_id, permalink}` (task id, project/board id, link back) [S]; Harvest Button platform for embedding timers [S].
- Sources: https://support.getharvest.com/hc/en-us/articles/44171549176077 · https://support.getharvest.com/hc/en-us/articles/360048181832 · https://help.getharvest.com/api-v2/projects-api/projects/projects/ · https://help.getharvest.com/api-v2/timesheets-api/timesheets/time-entries/ · https://www.github.com/harvesthq/platform/blob/master/button.md

### MOCO
- **Team:** Teams in side navigation; one team per person; meant for departments/locations; labels for skills/temporary groups; team cannot be deleted while it has members [V]. First and second team lead (= Vertretung) preselected for leave requests, expense claims, time approval [V].
- **Rights:** no fixed roles; rights per area (Reports, Contacts, People, Purchases, Sales, Projects, Billing, Planning, Absences) with restricted levels like "own team" or "projects I lead"; reusable user roles in settings [V]. External staff marked "External", no leave balance [V].
- **Master data:** Project create requires `name`, `currency`, `start_date`, `finish_date`, `fixed_price`, `retainer`, `leader_id`, `customer_id`; optional `identifier` (auto via number ranges, mandatory when manual), `co_leader_id`, `billing_variant`, `budget`, `tags`, `custom_properties`; archive/unarchive endpoints; project tasks (Leistungen) and contracts (staff with hourly rate and budget) [S].
- **Personio:** absences Personio → MOCO daily (MOCO absence management disabled), working times MOCO → Personio as approved attendances (Attendances API v2 from Sept 2026), user matching by e-mail [S].
- Sources: https://www.mocoapp.com/en/features/23-personnel/content/48-personnel · https://everii-group.github.io/mocoapp-api-docs/sections/projects · https://www.mocoapp.com/en/integrations/2-moco-personio · https://www.mocoapp.com/en/blog/1099-personio-transfer-working-and-break-times-in-detail

### Kimai
- **Team:** any number of teams; user in several; several team leads; teams restrict customers/projects/activities (unassigned = visible to all; project inherits customer's team) [V]. Supervisor per user for absences [V].
- **Roles:** User, Teamlead, Administrator, System-Admin; custom `ROLE_*`; permission matrix with "team lead only" vs "team member" scopes; `view_all_data` disables team limits [V].
- **Approval:** `approve_times_contract` (monthly timesheets), `approve_other_absence`, `view_team_absence` [V].
- **Master data:** Customer > Project > Activity (global or project activity); numbers on customers and activities [S]; meta fields writable via API [S].
- Sources: https://www.kimai.org/documentation/permissions.html · https://www.kimai.org/documentation/teams.html · https://www.kimai.org/documentation/plugin-custom-fields.html

### Asana
- **Team:** Organization > Teams > Projects (portfolios) [S]; team admins [S].
- **Roles:** Super admin, Admin, Member, Guest; project access Admin/Editor/Commenter/Viewer; custom roles from base roles (super admin, guest locked) [S].
- **Time:** native estimated/actual time fields with timer; Timesheets & Budgets add-on with Draft/Submit or Draft/Submit/Approve/Reject; timesheet approval status API [S].
- Sources: https://help.asana.com/s/article/what-are-the-different-admin-roles-in-asana · https://help.asana.com/s/article/role-based-access-control-with-custom-roles · https://help.asana.com/s/article/timesheets-and-budgets-add-on · https://forum.asana.com/t/new-timesheet-approval-status-api/1132120

### ClickUp
- Hierarchy Workspace > Space > Folder > List > Task [U]. Roles: Owner (one), Admin, Member, Limited member, Guest; custom roles inheriting Admin/Member/Guest (Enterprise) [S]. Timesheet approvals (locked after approval), Timesheets Hub with timesheet permissions [S]. Custom Task IDs [U].
- Sources: https://help.clickup.com/hc/en-us/articles/6310033667223-User-roles · https://help.clickup.com/hc/en-us/articles/6309195687959-Custom-Permissions · https://help.clickup.com/hc/en-us/articles/27090646766231-Timesheet-approvals · https://help.clickup.com/hc/en-us/articles/21302696626967-Timesheets-Hub

### awork
- Two-level permissions: one general permission role per user (workspace) + project roles that can only add rights, never restrict [S]. Time permissions: view/edit/delete time of all projects should stay restrictive in the general role [S]. Admins only add users [S]. External users via awork Connect [S]. Personio integration exists [S]. Project number/key not confirmed [U].
- Sources: https://support.awork.com/en/articles/5382825-permission-management · https://developers.awork.com/permissions · https://support.awork.com/en/articles/6626110-personio-integration

### Personio
- Projects and subprojects for attendance time; assignment rules; new employees not auto-added to rule-based projects; exclusion possible [S]. v2 `/v2/projects` (create, list by name/status/parent, delete) and `/v2/projects/{id}/members`; v1 deprecated, final date 31 Jan 2027 [S]. Approval workflows for absences, attendances, profile changes [S]. Departments, teams, supervisors, cost centers as HR master data [U]; substitute approver [U].
- Sources: https://support.personio.de/hc/en-us/articles/360001981757 · https://developer.personio.de/reference/post_v2-projects · https://developer.personio.de/changelog/deprecation-of-attendances-and-projects-v1-endpoints · https://support.personio.de/hc/en-us/articles/360000905085-Set-up-approval-workflows

### Factorial
- Legal entities, teams, permission groups with scopes (own team, legal entity, whole company) [S]. Projects with unlimited subprojects (Enterprise/Finance plans), employees track only assigned projects; budgets: none / fixed price (project or per phase) / time & materials; rates by role, overridable per project, phase, client, employee [S].
- Sources: https://help.factorialhr.com/en_US/about-permissions · https://help.factorialhr.com/en_US/teams-permissions · https://help.factorialhr.com/en_US/project-management-permissions · https://help.factorialhr.com/en_US/budget-types-in-projects- · https://factorialhr.com/product-launches/capture-profitability-with-flexible-hourly-rates

### Everhour
- Roles: Owner, Admin (per-area view/edit limits), Supervisor (sees/edits time of others only on shared projects), Member, Limited member [S]. Team groups + member types (employee/contractor) as report filters [V]. Projects come from host tool (Asana, ClickUp, Jira…), all non-personal projects synced, periodic + manual resync, no selective sync, access mirrors host tool one-way [S].
- Sources: https://support.everhour.com/article/126-everhour-roles-and-permissions · https://support.everhour.com/article/520-team-groups · https://support.everhour.com/article/44-connecting-everhour-with-asana · https://support.everhour.com/article/497-connected-projects

### Jira + Tempo
- Tempo Teams: team lead views team worklogs, plans, submits and approves team timesheets; teams required for approval; teams linked to Jira projects; setup: team admin rights, create teams, assign leads, team permissions, "Log work for others", Team custom field [S]. Permissions follow Jira project permission schemes since Tempo 8.1 [S]. Tempo Accounts: linked to Jira projects, one default per project, Categories (cost center / work type), Customers (one per account), Account as worklog attribute that can override issue account [S].
- Sources: https://help.tempo.io/timesheets-dc/latest/about-tempo-team-leads-tempo-server · https://help.tempo.io/timesheets/latest/setting-up-tempo-teams · https://help.tempo.io/professionalservices/latest/set-up-tempo-accounts · https://help.tempo.io/timesheets-dc/latest/using-accounts-as-work-attribute-and-linking-it-to

### monday.com
- Admin, Member, Viewer, Guest; custom roles Enterprise; board/column/workspace/dashboard permissions; teams and departments on users [S]. Time tracking column, no native approval [U].
- Sources: https://support.monday.com/hc/en-us/articles/360019222479-Permissions-on-monday-com · https://support.monday.com/hc/en-us/articles/360003457320-Account-permissions · https://developer.monday.com/api-reference/reference/account-roles

### HERO Software
- Craft ERP: projects, customers, employees, Plantafel (people, vehicles, machines), app time tracking, roles and rights management, Kontenrahmen and Kostenstellen, DATEV export [S]. GraphQL API with `project_nr`; API key via support; Lead API (REST) creates projects [S].
- Sources: https://hero-software.de/api-doku/graphql-guide · https://hero-software.de/api-doku/lead-api · https://www.softguide.de/programm/hero

---

## 3. Integration patterns observed

1. **Host tool owns projects, tracker mirrors (Everhour in Asana/ClickUp/Jira, Tempo in Jira):** project/task list synced from the PM tool, access rights mirrored one-way, periodic + manual resync, timer and time field rendered inside the task. Tracker adds only money (rates, budgets, invoices) and approval [S].
2. **Browser-extension timer button (Toggl, Clockify, Harvest in Asana/Trello/Jira):** button injected into the task page; reads task name, project, tags; user confirms; matching project picked by name or created [S]. No sync of master data — the time entry just carries text or a reference.
3. **External reference on the time entry (Harvest):** `external_reference {id = task, group_id = project/board, permalink}` and filter by it; the entry links back to the task [S]. Toggl has `external_reference` on projects/clients/tasks [S]. This is the cleanest ID mapping seen.
4. **Trigger automation (Zapier/Knit for Clockodo, Clockify ↔ Asana):** "new Asana project → create project", "new workspace → create customer"; one-way, by name, no task mapping [S].
5. **HR ↔ tracker split (MOCO ↔ Personio, Clockodo ↔ Personio, awork ↔ Personio):** HR owns absences and people; tracker owns working/project time and sends approved attendances back; persons matched by e-mail; tracker's own absence management switched off to avoid double entry [S].
6. **Account/cost dimension beside the project (Tempo Accounts):** project defaults an account, worklog may override [S].

---

## 4. Open / unverified points worth checking before building
- Clockodo: one team per user, owner/manager/worker in current API (`users.role`), substitutes.
- Clockify/Toggl: absence of a project code field; Toggl timesheet approval role.
- Personio: cost centers and substitute approvers in API.
- awork: project key field; time approval.
- Everhour: project ID prefixes for sources; supervisor money access (sources conflict).
- ClickUp/monday: native approval scope and plans.
