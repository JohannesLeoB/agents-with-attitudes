# 07 – Work-Management-Werkzeuge: Aufgabenmodell, Abhängigkeiten, Kanban, Auslastung, APIs, Fokus

Stand: Recherche 27.11.2026, Websuche und Abruf offizieller Doku. Jede Aussage trägt ihre Quelle. **[v]** = direkt aus offizieller Doku gelesen; **[s]** = aus Suchauszug oder Dritt-/Herstellermarketing, nicht im Volltext geprüft; **[w]** = Allgemeinwissen, ohne Beleg in dieser Recherche, nachprüfen. Mehrere Asana-Help-Seiten sind JavaScript-Seiten und ließen sich nicht im Volltext abrufen; dort stammen die Aussagen aus Suchauszügen der verlinkten Seite.

---

## 1. Aufgabenmodell je Werkzeug

### Asana
- **Hierarchie:** Workspace/Organisation → Team → Projekt (mit Abschnitten/Sections) → Aufgabe → Unteraufgabe; darüber Portfolios und Goals. Webhooks und Events kennen genau diese Ressourcen: Workspace, Team, Portfolio, Goal, Project, Section, Task, Story, Attachment, Tag, Time Tracking Entry [v] https://developers.asana.com/docs/webhooks-guide
- **Mehrfach-Ablage (Multi-Homing):** dieselbe Aufgabe in mehreren Projekten; Assignee, Fälligkeit und Beschreibung bleiben in allen gleich [s] https://help.asana.com/s/article/multi-home-tasks-to-avoid-information-silos. Laut Forum höchstens 20 Projekte je Aufgabe [s] https://forum.asana.com/t/multi-home-questions/180930
- **Assignee:** nur einer je Aufgabe; Mitwirkende sind „Collaborators“ (Follower) [s] https://forum.asana.com/t/multi-homed-tasks/296715/2
- **Zeiterfassung eingebaut:** Objekt `TimeTrackingEntry` mit `duration_minutes`, `entered_on` (Tag), `created_by`, `assignee` (wem die Zeit zugerechnet wird), `attributable_to` (Projekt, auf dessen Budget die Zeit zählt; bei nur einem Projekt dieses), `approval_status` (DRAFT/SUBMITTED/APPROVED/REJECTED), `billable_status` (billable/nonBillable/notApplicable), `categories[]`, `description` [v] https://developers.asana.com/reference/time-tracking-entries. Wichtig für uns: **Asana bildet Freigabe und Abrechenbarkeit pro Eintrag ab, und eine mehrfach abgelegte Aufgabe braucht eine Zuordnung, auf welches Projekt die Zeit zählt.**
- **Schätzung/Aufwand:** Workload misst Aufwand in Stunden, Punkten oder Prozent, verteilt gleichmäßig über die Tage einer Aufgabe [s] https://asana.com/inside-asana/workload-effort

### ClickUp
- **Hierarchie:** Workspace → Space → Folder (optional, auch Subfolder) → List → Task → Subtask (verschachtelbar) → Checklist [s] https://help.clickup.com/hc/en-us/articles/13856392825367-Intro-to-the-Hierarchy, https://help.clickup.com/hc/en-us/articles/36811534175383-What-are-Subfolders
- Jede Aufgabe hat genau eine Heimat-Liste, kann aber in weitere Listen gelegt werden („Tasks in Multiple Lists“) [s] https://help.clickup.com/hc/en-us/articles/13856392825367-Intro-to-the-Hierarchy
- Mehrere Assignees, Watchers, Custom Fields, Status je Liste/Space, Zeitschätzung und eingebaute Zeiterfassung mit globalem Timer [s] https://clickup.com/features/project-time-tracking
- API: Terminologie v2 „Team“ = v3 „Workspace“ [v] https://developer.clickup.com/docs/general-v2-v3-api

### monday.com
- **Hierarchie:** Account → Workspace → Board → Group → Item → Subitem; Daten liegen in typisierten Spalten (Status, People, Date, Timeline, Dependency, Time Tracking, Number …).
- People-Spalte nimmt mehrere Personen und ganze Teams [s] https://support.monday.com/hc/en-us/articles/360002281539-The-People-Column
- **Time-Tracking-Spalte:** Timer pro Item; nur eine Person kann zur selben Zeit auf einem Item tracken – Umweg über ein Subitem je Person [s] https://community.monday.com/t/time-tracking-and-people-columns-incompatibility/118. Lesbar über API (`running`, `started_at`, `history[]` mit Sitzungen, Nutzer, Kennzeichen für manuelle Einträge), aber **Timerwerte lassen sich per API weder setzen noch löschen; Start/Stopp nur in UI oder Automation** [v] https://developer.monday.com/api-reference/reference/time-tracking
- Abhängigkeitsspalte: höchstens eine pro Board [s] https://www.lilachbullock.com/monday-gantt-chart/

### Notion
- Aufgaben sind Seiten in einer Datenbank; Sub-Items (Eltern-Relation) und Abhängigkeiten („Blocked by/Blocking“) werden in den Datenbankeinstellungen eingeschaltet [s] https://www.notion.com/help/tasks-and-dependencies
- Timeline braucht eine Date-Eigenschaft, Balken per Ziehen verschieben/verlängern, Zoom von Stunden bis Jahren [s] https://www.notion.com/help/guides/timeline-view-unlocks-high-output-planning-for-your-team
- Keine eingebaute Zeiterfassung [w].

### Linear
- **Hierarchie:** Workspace → Team (eigene Workflow-Status, Cycles, Labels; Sub-Teams erben) → Issue → Sub-Issue; quer dazu Projects (mit Milestones) und Initiatives (mit Sub-Initiatives; ein Projekt kann in mehreren Initiatives stehen) [s] https://linear.app/docs/conceptual-model
- Relationen: blocking/blocked-by, related, duplicate [s] https://linear.app/docs/issue-property
- Estimates beschreiben Größe/Komplexität (Punkte), nicht Stunden; Cycles sind Sprints je Team [s] https://linear.app/docs/conceptual-model
- Keine eingebaute Zeiterfassung [w].

### Wrike
- Space → Folder/Project → Task → Subtask; Custom Item Types, Custom Workflows [w].
- Abhängigkeiten mit Lead/Lag, abhängige aktive Aufgaben verschieben sich automatisch [s] https://www.wrike.com/blog/build-task-dependencies-to-schedule-projects/
- Kritischer Pfad im Gantt rot markiert, nur Business/Enterprise [s] https://help.wrike.com/hc/en-us/articles/209604189-Critical-Path

### Smartsheet
- Sheet (Zeilen = Aufgaben, Einrückung = Hierarchie) → Workspace; Projekt-Einstellungen machen aus Spalten Start/Ende/Dauer/Vorgänger/% fertig.
- Wenn Abhängigkeiten aktiv sind, sind Formeln in Start, Ende, Dauer, % Complete und Predecessors gesperrt [s] https://help.smartsheet.com/articles/765727-enabling-dependencies-using-predecessors

### Microsoft Project / Planner
- Planner Basic: Plan → Bucket → Aufgabe → Checkliste, Labels; Premium (auf Project-for-the-web-Basis) ergänzt kritischen Pfad, Goals, eigene Kalender, Aufgabenverlauf; Grenze 3.000 Aufgaben je Premium-Plan gegenüber 9.000 in Basic [s] https://support.microsoft.com/en-us/planner/compare-microsoft-planner-basic-vs-premium-plans
- Abhängigkeiten in allen vier Typen, seit 2024 mit Vorlauf/Verzögerung (Lead/Lag) [s] https://techcommunity.microsoft.com/blog/projectblog/advanced-task-dependencies-in-project-for-the-web/3770480, https://techcommunity.microsoft.com/blog/projectblog/introducing-lead--lag-in-task-dependencies/4031854; Prozent-Lag („SS+50 %“) wie im Desktop-Project fehlt laut Nutzer [s] ebd. (Antworten)

### awork
- Projekt → Aufgabenliste → Aufgabe → Unteraufgabe; Liste, Kanban, Timeline (Gantt); Abhängigkeiten, wiederkehrende Aufgaben; verknüpfte Aufgaben wandern bei Verschiebung mit [s] https://www.fastlancer.org/fastlancer-blog/awork-review/, https://omr.com/de/reviews/product/awork/all
- Jede Stunde (Timer oder manuell) hängt an Aufgabe und Projekt; Planner zeigt Auslastung je Person auf der Zeitachse [s] https://www.fastlancer.org/fastlancer-blog/awork-review/

### factro
- Projekt → Paket → Aufgabe (Projektstrukturplan), Kanban, Gantt, To-do; Datum in linker Tabelle, dann Lage/Länge per Ziehen; Abhängigkeit über kleinen Pfeil neben der Aufgabe; Zeiterfassung und Auslastung vorhanden, Stoppuhr wird als fehlend bemängelt [s] https://trusted.de/factro

### Projektron BCS
- Projektstrukturplan mit Arbeitspaketen, kritischer Pfad, interaktives Gantt mit automatischer Optimierung, ressourcentreue Terminplanung; Verschieben eines Arbeitspakets passt Struktur, Daten und zugehörige Aufgaben an [s] https://projektron.de/en/bcs/project-management-software/project-planning
- Zeiterfassung: Einzel-, Tages-, Wochenbuchung und Stoppuhr; Ressourcenplanung kommt vor der Zeiterfassung; Platzhalter-Mitarbeiter mit Kapazität, später durch echte Personen ersetzt [s] https://www.softguide.de/programm/projektron-bcs-die-webbasierte-projektmanagement-software

### Jira
- Site → Project → Epic → Issue (Story/Task/Bug) → Sub-task; Issue-Links „blocks/is blocked by“; Timeline zeigt sie [s] https://confluence.atlassian.com/jirasoftware/plan-your-work-in-advanced-roadmaps-1688898832.html
- **Worklogs** eingebaut: `POST /rest/api/3/issue/{key}/worklog` mit `timeSpentSeconds`, `started`, Kommentar; `adjustEstimate` = new/leave/manual/auto steuert die Restschätzung [s] https://developer.atlassian.com/cloud/jira/platform/rest/v3/api-group-issue-worklogs/

### Querschnitt: Status, Datum, Wiederholung
- Status: ClickUp und Linear Status je Liste/Team mit Kategorien (offen/aktiv/fertig/abgebrochen); monday Status ist eine Spalte mit freien Labels; Asana nutzt Sections plus Erledigt-Haken plus Custom-Field-Status [w].
- Start- und Fälligkeitsdatum haben alle; Uhrzeit bei Fälligkeit bei ClickUp, Asana, Planner [w].
- Wiederkehrende Aufgaben: awork [s] (s.o.), Planner Basic laut Community nur Basic [s] https://learn.microsoft.com/en-au/answers/questions/5588583/, Asana/ClickUp/Wrike [w].

---

## 2. Abhängigkeiten

| Werkzeug | Typen | Lag/Lead | Verschiebt Nachfolger | Kritischer Pfad | Baseline | Quelle |
|---|---|---|---|---|---|---|
| Asana | FS (Standard), SS, FF, SF | kein eigenes Lag-Feld; Abstand bleibt beim Verschieben erhalten | Auto-Shift, überspringt Wochenenden, wirkt in beide Richtungen, erledigte Aufgaben bleiben | [w] nein nativ | [w] | [s] https://help.asana.com/s/article/dependency-types, https://help.asana.com/s/article/auto-shifting-dates-for-dependent-tasks, https://forum.asana.com/t/dependencies-with-lags/1153817 |
| ClickUp | „Waiting on“/„Blocking“ (FS-Logik) + Links | – | Option „Reschedule dependencies“: Ziehen eines Balkens verschiebt die Kette; nur sichtbare (nicht gefilterte) Aufgaben werden verschoben; Puffer wird nicht berücksichtigt | ja, plus Slack Time (Gantt → Customize → Layout) | [w] | [s] https://help.clickup.com/hc/en-us/articles/6304547785367-Reschedule-Dependencies, https://help.clickup.com/hc/en-us/articles/6310440099479-Critical-Path-Slack-Time, https://feedback.clickup.com/feature-requests/p/take-slack-time-into-account-when-rescheduling-dependancies |
| monday | FS, SS, FF, SF (Typ per API nicht lesbar) | Lead/Lag | Modi Strict / Flexible / No action | widersprüchliche Angaben | Baseline-Snapshot-Spalte | [v] https://developer.monday.com/api-reference/docs/working-with-dependency-column, [s] https://www.lilachbullock.com/monday-gantt-chart/ |
| Notion | Blocked by/Blocking | – | drei Modi: nur bei Überlappung schieben / schieben und Abstand halten / nie; Option Wochenenden | – | – | [s] https://www.notion.com/help/tasks-and-dependencies |
| Linear | blocks/blocked by | – | nein (Hinweis, kein Termin-Planer) | – | – | [s] https://linear.app/docs/issue-property |
| Wrike | alle vier | Lead/Lag | aktive Nachfolger verschieben sich | ja, plus Total/Free Float (Float-Spalte umstritten) | [w] ja | [s] https://www.wrike.com/blog/build-task-dependencies-to-schedule-projects/, https://help.wrike.com/hc/ru/community/posts/26327675747479 |
| Smartsheet | FS, FF, SS, SF | Wochen, Arbeitstage, Teil-Arbeitstage, Stunden, Minuten | sofort, sobald Abhängigkeiten aktiv | aus Abhängigkeiten | [w] ja | [s] https://help.smartsheet.com/articles/765727-enabling-dependencies-using-predecessors |
| MS Project web / Planner Premium | alle vier | Lead/Lag (seit 2024) | ja | ja (Plan 3/5, betrachterabhängig) | ja (Advanced PM) | [s] https://techcommunity.microsoft.com/blog/projectblog/critical-path-in-project-for-the-web/2827667, https://support.microsoft.com/en-US/project/project-for-the-web-and-project-online-desktop-client |
| Jira | blocks | – | Timeline zeigt, plant nicht | Plans: Abhängigkeitskarte | – | [s] https://confluence.atlassian.com/jirasoftware/plan-your-work-in-advanced-roadmaps-1688898832.html |
| awork / factro / BCS | FS-Pfeile; BCS Netzplan | – | awork: wandert mit; BCS: automatische Optimierung | BCS ja | BCS [w] | s.o. |

**Zeichnen per Ziehen:** ClickUp: über den Balken fahren, Anfasser (Punkt) an Anfang/Ende auf eine andere Aufgabe ziehen, loslassen [s] https://help.clickup.com/hc/en-us/articles/40982447293207-How-to-use-Gantt-charts-for-project-planning. factro: kleiner Pfeil neben der Aufgabe [s] https://trusted.de/factro. Asana-Timeline: Anfasser am Balkenende auf den Nachfolger ziehen [s] https://help.asana.com/s/article/managing-tasks-and-dependencies-with-timeline. Welche Kante (Start oder Ende) man greift, bestimmt in Smartsheet/MS Project den Typ [w].

**Warnen statt blockieren:** Linear und Notion zeigen nur; Abhängigkeiten verhindern nicht, dass eine blockierte Aufgabe bearbeitet oder erledigt wird [s] https://www.simonesmerilli.com/business/notion-date-dependencies. monday-Modus „No action“ zeichnet nur Linien, Konflikte bleiben stehen [s] https://support.monday.com/hc/en-us/articles/360007402599. ClickUp warnt beim Schließen einer wartenden Aufgabe [w].

**Meilensteine:** Aufgaben mit Dauer 0 (Raute) in Asana, ClickUp, monday, Wrike, Smartsheet, MS Project [w]; in Linear sind Milestones Abschnitte eines Projekts, keine Termin-Rauten [s] https://linear.app/docs/conceptual-model.

**Fallstricke, die man vermeiden kann:** ClickUp teilt verborgene Wochenenden falsch und bricht den kritischen Pfad, wenn Ketten Lücken haben [s] https://help.clickup.com/hc/en-us/articles/6310440099479; ClickUp verschiebt Nachfolger auch dann, wenn Puffer da wäre (Wunschliste) [s] https://feedback.clickup.com/feature-requests/p/only-reschedule-dependencies-when-there-is-no-slack-time-between-them; Smartsheet FF/SF-Rechenfehler um einen Tag (behoben) [s] https://community.smartsheet.com/discussion/97727.

---

## 3. Kanban

- **WIP-Grenzen:** Jira: Board-Einstellungen → Spalten, je Spalte Min/Max, erst „Issue Count“ als Constraint wählen; Überschreitung färbt die Spalte rot (Cloud), **nur Warnung, kein Block**; keine gemeinsame Grenze über mehrere Spalten, keine je Swimlane [s] https://community.atlassian.com/t5/Jira-questions/Applying-WIP-limits-on-Jira-columns/qaq-p/2724923, https://jira.atlassian.com/browse/JSWCLOUD-21297, https://community.atlassian.com/t5/Jira-questions/How-can-we-implement-WIP-limits-at-a-Swimlane-level-in-a-column/qaq-p/1173675. Erweiterung „Jira Helper“ bringt Spaltengruppen und Swimlane-Grenzen [s] https://jira-helper.github.io/jira-helper/docs/features/wip-limits/column-limits. ClickUp: WIP-Grenze je Status-Spalte [w].
- **Swimlanes:** Jira nach Query, Assignee, Epic, Story [w]; ClickUp/monday gruppieren nach beliebigem Feld [w].
- **Kartenbilder:** Asana: Rechtsklick → Titelbild hinzufügen; Wahl „neuestes Bild / kein Bild / anderes“ [s] https://help.asana.com/s/article/board-view; Nutzer wollen „kein Bild“ als Standard, weil Bildkarten zu viel Platz nehmen [s] https://forum.asana.com/t/do-not-default-the-card-with-an-image-cover-when-a-screenshot-is-pasted/24000.
- **Ziehen ändert Status:** Spalte = Status (Jira, ClickUp, Linear) oder = beliebige Gruppierung (monday-Status-Spalte, Asana-Section); Ziehen schreibt das Feld [w]. **Automationen beim Verschieben:** Asana-Regel „Aufgabe in Abschnitt verschoben“ [s] https://help.asana.com/s/article/rule-triggers; monday „wenn Status sich auf X ändert → Zeiterfassung starten / Person benachrichtigen / Datum setzen / in Gruppe verschieben“ [s] https://support.monday.com/hc/en-us/articles/360011528299-Status-change-automations.

---

## 4. Auslastung / Kapazität

| Werkzeug | Aufwandsmaß | Kapazität | Abwesenheit | Überlast | Umplanen | Quelle |
|---|---|---|---|---|---|---|
| Asana | Stunden, Punkte, % je Aufgabe; gleichmäßig über Werktage der Aufgabe verteilt | Wochenmaximum je Person | nächste Abwesenheit sichtbar | Balken rot | Aufgabe ziehen = neu zuweisen/neu terminieren | [s] https://asana.com/inside-asana/workload-effort, https://help.asana.com/s/article/portfolio-workload-and-universal-workload, https://help.asana.com/s/article/capacity-planning |
| ClickUp | Zeitschätzung, Aufgabenanzahl, Sprint-Punkte | Workspace-Arbeitsplan (z. B. Mo–Fr, 8 h/Tag, 40 h/Woche), je Person überschreibbar, „Reset“ zurück auf Standard | in Hilfe nicht belegt | Farbe | Ziehen | [s] https://help.clickup.com/hc/en-us/articles/30799771936279-Set-capacity-limits-in-Workload-view, https://help.clickup.com/hc/en-us/articles/30799838221335 |
| monday | Number/Formula/Time-Estimation-Spalte | „Work schedule“ aus Arbeitszeiten des Nutzers (Admin pflegt); 20 h ÷ 5 Tage = 4 h/Tag | rote Streifen für Feiertag/Offsite/frei; rotes Ausrufezeichen, wenn Aufgabe auf freien Tag fällt | Farbe | Ziehen | [s] https://support.monday.com/hc/en-us/articles/360010699760-The-Workload-View, https://support.monday.com/hc/en-us/articles/360010166559 |
| monday Enterprise Resource | h/Tag, h/Woche, Tage/Monat, FTE | | | | | [s] https://support.monday.com/hc/en-us/articles/24114492777618 |
| Wrike | Effort in Stunden je Tag | | | | Ziehen auf unterausgelastete Person | [s] Wrike-Marketingseiten aus Suchauszug, keine Einzel-URL gesichert – nachprüfen |
| Jira Plans | Team-Kapazität aus Vergangenheitsschnitt, je Sprint änderbar | | Time-off-Import per API | | | [s] https://confluence.atlassian.com/jirasoftware/plan-your-work-in-advanced-roadmaps-1688898832.html |
| awork | Stunden | 40-h-Linie je Person, berücksichtigt Termine | | Linie „reißt“ | | [s] https://www.fastlancer.org/fastlancer-blog/awork-review/ |
| BCS | | Platzhalter-Personen mit Kapazität | | | | [s] https://www.softguide.de/programm/projektron-bcs-die-webbasierte-projektmanagement-software |

**Bekannte Rechenfehler, die wir besser machen können:**
- ClickUp: Wer Mo–Do 8 h arbeitet (32 h), bekommt 32 ÷ 5 = 6,4 h/Tag – **Teilzeit nach Wochentagen fehlt** [s] https://feedback.clickup.com/feature-requests/p/set-workload-capacity-per-day
- ClickUp: Auslastung nach ursprünglicher Schätzung statt Restaufwand (10 h geblockt, obwohl 2 h übrig) [s] https://feedback.clickup.com/feature-requests/p/dynamic-workload-calculation-based-on-time-remaining-net-effort
- monday: Aufwand wird über die ganze Laufzeit verteilt, Tageswerte wirken zu niedrig [s] https://community.monday.com/t/workload-calculation/115961

---

## 5. Anhänge, Bilder, Kommentare, Erwähnungen, Freigaben

- **Asana Proofing:** Markierungen auf Bild/PDF (PDF, PNG, JPG, GIF, BMP); jede Markierung wird eine Unteraufgabe der Aufgabe; ab Advanced [s] https://help.asana.com/s/article/proofing
- **Asana Approvals:** Aufgabentyp Freigabe mit „Approve“, „Request changes“, „Reject“; Kommentar soll Grund nennen [s] https://help.asana.com/s/article/giving-feedback-and-approvals
- **Wrike Proof:** Feedback direkt am Asset, Freigaben neben Dateien, Bericht über Freigabedauer [s] https://www.wrike.com/features/online-proofing/
- Kommentare mit @-Erwähnung, Reaktionen, zugewiesene Kommentare (ClickUp), Anhänge aus Dateisystem/Drive in allen Werkzeugen [w]. Webhooks liefern Kommentar-Ereignisse (ClickUp `taskCommentPosted`, Linear „Issue comments“, Asana „Story“) [v] https://developer.clickup.com/docs/webhooks, https://linear.app/developers/webhooks, https://developers.asana.com/docs/webhooks-guide
- Asana fasst „Stories“ binnen einer Stunde zusammen; Events können auf nicht mehr existierende Stories zeigen [v] https://developers.asana.com/docs/webhooks-guide

---

## 6. Automationen

- **Grundform** überall: Auslöser → (Bedingung) → Aktion(en). monday: jede eigene Automation hat Trigger, Bedingung, Aktion(en) [s] https://support.monday.com/hc/en-us/articles/360012254440. Asana: Bedingungen und Verzweigungen in Regeln [s] https://help.asana.com/s/article/conditions-and-branching-in-rules
- **Grenzen Asana:** bis 50 Automationen je Projekt, bis 20 Auslöser und 20 Aktionen je Regel; Reihenfolge der Aktionen nicht wählbar [s] https://help.asana.com/s/article/rules, https://forum.asana.com/t/rules-allow-to-set-multiple-actions-based-on-one-trigger/63543
- **Grenze monday:** eine Bedingung braucht immer einen Auslöser; „wenn Status A sich ändert und Status B ist X“ greift nur, wenn B vorher gesetzt war [s] https://community.monday.com/t/when-status-change-to-something-and-another-status-is-something-else-is-not-working/17174
- **Typischer Satz** (aus Asana-Aktionen, monday-Rezepten, ClickUp-Webhook-Ereignissen abgeleitet):
  - Auslöser: Aufgabe angelegt, Status/Section geändert, Feld geändert, Assignee geändert, Fälligkeit naht/überschritten, Unteraufgaben alle erledigt, Kommentar/Anhang hinzugefügt, Formular eingereicht, Zeit erfasst/Schätzung geändert (ClickUp `taskTimeTrackedUpdated`, `taskTimeEstimateUpdated`) [v] https://developer.clickup.com/docs/webhooks
  - Aktionen: zuweisen, Status setzen, verschieben (Liste/Gruppe/Projekt), Datum setzen, Unteraufgaben aus Vorlage anlegen, Kommentar schreiben, benachrichtigen, Feld setzen, **Timer starten/stoppen** (monday „start time tracking“) [s] https://support.monday.com/hc/en-us/articles/360011528299-Status-change-automations, https://help.asana.com/s/article/rule-actions

---

## 7. APIs und Sync ohne eigenen Server

### Asana (REST)
- **Limits:** 150 Anfragen/Minute (Free), 1.500/Minute (bezahlt), Suche 60/Minute; gleichzeitig 50 GET und 15 schreibende; zusätzlich Kostenbudget je Minute; 429 mit `Retry-After`; abgelehnte Anfragen zählen mit [v] https://developers.asana.com/docs/rate-limits
- **Events + Sync-Token (ideal für Desktop-App ohne Server):** erster Aufruf ohne Token → 412 mit Start-Token; danach jeweils Token der Vorantwort; Token verfallen spätestens nach 24 h (unter Last früher); 412 = neu crawlen; Zustellung „at most once“, kann Einzelnes verlieren; Änderungen steigen nach oben (Projekt-Abo meldet Aufgaben/Unteraufgaben) [v] https://developers.asana.com/reference/events
- **Webhooks:** Handshake mit `X-Hook-Secret`, Signatur `X-Hook-Signature`; Herzschlag alle 8 h; Antwort binnen 10 s, sonst Wiederholung mit Backoff bis 24 h, danach gelöscht; Team-, Portfolio-, Goal- und Workspace-Webhooks brauchen Filter; 1.000 Webhooks je Ressource, 10.000 je Token; Asana empfiehlt ein **Polling als Rückfall** [v] https://developers.asana.com/docs/webhooks-guide. Für eine Desktop-App ohne öffentliche URL taugen Webhooks nicht; Events-Polling schon.
- **Zeit:** `TimeTrackingEntry` lesen; Scope `time_tracking_categories:read` für Kategorien [v] https://developers.asana.com/reference/time-tracking-entries; Webhook-Ressource „Time Tracking Entry“ vorhanden [v] https://developers.asana.com/docs/webhooks-guide
- Portfolios und Goals sind eigene Ressourcen mit Webhook-Aktionen (Goal: added/removed/deleted/undeleted/changed; Portfolio: added/removed/deleted) [v] ebd.

### ClickUp (REST v2, teilweise v3)
- **Limits je Token:** 100/Minute (Free, Unlimited, Business), 1.000 (Business Plus), 10.000 (Enterprise); 429 mit Limit/Rest/Reset-Headern [v] https://developer.clickup.com/docs/rate-limits. Nutzer berichten von langen Sperren nach Überschreitung [s] https://feedback.clickup.com/feature-requests/p/api-reduce-15-hrs-suspension-after-hitting-rate-limit-of-100-min-in-business
- **Zeiteinträge:** `POST /api/v2/team/{team_id}/time_entries` (Dauer in ms, Task-ID, billable, Beschreibung); alter Endpunkt `/v2/task/{id}/time` ist Legacy [s] https://developer.clickup.com/reference/tracktime
- **Abhängigkeiten:** `POST /api/v2/task/{task_id}/dependency` mit genau einem von `depends_on` oder `dependency_of` [s] https://developer.clickup.com/reference/adddependency
- **Webhooks:** u. a. taskCreated/Updated/Deleted/StatusUpdated/AssigneeUpdated/DueDateUpdated/Moved/CommentPosted/TimeEstimateUpdated/TimeTrackedUpdated, list/folder/space/goal-Ereignisse, `*`; je Webhook eigenes Signatur-Geheimnis; Idempotenz-Schlüssel `{webhook_id}:{history_item_id}`; Webhook hängt am Ersteller, wird bei dessen Deaktivierung stumm [v] https://developer.clickup.com/docs/webhooks
- v3: „Team“ heißt „Workspace“, z. B. `/v3/workspaces/{id}/docs` [v] https://developer.clickup.com/docs/general-v2-v3-api

### monday.com (GraphQL)
- **Komplexitätsbudget/Minute:** App-Token je 5 Mio. Lesen und Schreiben; persönliches Token 10 Mio. zusammen (1 Mio. bei Trial/Free); Einzelabfrage ≤ 5 Mio. **Anfragen/Minute:** Enterprise 5.000, Pro 2.500, sonst 1.000; gleichzeitig 250/100/40. **Tageslimit:** Free 200, Standard 1.000, Pro 10.000, Enterprise 25.000 [v] https://developer.monday.com/api-reference/docs/rate-limits
- Time-Tracking-Spalte nur lesen (siehe 1.) [v] https://developer.monday.com/api-reference/reference/time-tracking; Abhängigkeitstyp nicht über API sichtbar [s] https://developer.monday.com/api-reference/docs/working-with-dependency-column
- Kein Sync-Token; Polling über `updated_at`/Activity Logs [w].

### Linear (GraphQL)
- Endpunkt `https://api.linear.app/graphql`, OAuth2 oder persönlicher Schlüssel; Linear rät von Polling je Issue ab, empfiehlt Webhooks; beim Polling nach zuletzt geändert sortieren und filtern [v] https://linear.app/developers/graphql
- **Limits:** API-Key 2.500 Anfragen/h und 3 Mio. Komplexitätspunkte/h je Nutzer; OAuth-App 5.000/h und 2 Mio.; Business ×2, Enterprise ×5; Einzelabfrage ≤ 10.000 Punkte [v] https://linear.app/developers/rate-limiting
- **Webhooks:** Issues, Anhänge, Kommentare, Labels, Reaktionen, Projects, Project Updates, Documents, Initiatives, Cycles, Customers, Users; Antwort binnen 5 s; 3 Wiederholungen nach 1 min, 1 h, 6 h; dann ggf. deaktiviert; HMAC-SHA256 im `Linear-Signature`-Header, Zeitstempel ±1 min prüfen; nur Admins legen an [v] https://linear.app/developers/webhooks
- Keine Zeiteinträge im Modell [w].

### Jira (REST)
- `GET /rest/api/3/worklog/updated?since=<ms>` liefert IDs und Zeitstempel geänderter Worklogs, Details per ID nachladen; letzte Minute wird ausgelassen; Seiten zu 1.000 [s] https://developer.atlassian.com/cloud/jira/platform/rest/v3/api-group-issue-worklogs/

### Folgerung für eine Desktop-App ohne eigenen Server
1. **Webhooks fallen aus** (brauchen öffentliche HTTPS-URL, Asana/Linear löschen bzw. deaktivieren bei Nichterreichbarkeit). Ausnahme nur mit einem Relais, das wir nach unseren Grundsätzen nicht betreiben.
2. **Inkrementelles Polling** je Quelle: Asana Events-Token (≤ 24 h gültig, sonst Vollabgleich), Jira `worklog/updated?since`, Linear „updatedAt > letzter Stand“, ClickUp `date_updated_gt` [w] mit Abgleichsfenster wegen Uhrzeitversatz; monday mit Komplexitätsbudget haushalten.
3. **Rückfall Vollabgleich** einplanen (Asana 412, verlorene Events), mit Vorschau und Undo.
4. **Limits respektieren:** `Retry-After` lesen, Schreiben bündeln, ClickUp 100/min ist knapp.
5. **Schreibrechte unterscheiden sich:** Zeit schreibbar bei ClickUp und Jira, lesbar bei Asana (Schreiben nicht geprüft), bei monday nur lesbar.

---

## 8. Fokus/Pomodoro und Kalender-Timeboxing

### Fokus-Timer
- **ClickUp:** kein eingebauter Pomodoro-Modus; globaler Timer manuell; Erweiterung PomoDone [s] https://clickup.com/learn/topic/productivity/tools/features/pomodoro-timer/, https://help.clickup.com/hc/en-us/articles/6306085760919-PomoDone
- **Toggl Track Pomodoro:** jeder Zyklus wird als erfasste Zeit gebucht; Fokuslänge, Pausenlänge, Zyklen bis zur langen Pause einstellbar [s] https://toggl.com/features/pomodoro-timer
- **Toggl Focus:** drei Arten – Stoppuhr aufwärts, Countdown, Pomodoro; Kalender- und Listenansicht; Aufgaben als Zeitblöcke auf den Kalender ziehen und geplant gegen tatsächlich vergleichen; ob Focus-Sitzungen in Toggl Track landen, war offen [s] https://community.toggl.com/t/toggl-focus-active-time-tracking/1998, https://toggl.com/use-cases/personal-productivity
- **Session (macOS):** Absicht vor der Sitzung, Kategorien, Reflexion danach; schreibt Sitzungen in den Apple-Kalender; Slack/Shortcuts [s] https://apps.apple.com/us/app/id1521432881, https://timingapp.com/blog/best-pomodoro-apps-for-mac.md
- **Forest:** Fokus-Sitzungen mit Tags, Statistik der Zeitverteilung, Abgleich mit Apple Health [s] https://apps.apple.com/us/app/id866450515
- **Timing (macOS):** erfasst automatisch Apps, Dokumente, Websites; Regel entsteht durch Ziehen einer Aktivität auf ein Projekt; fasst verwandte Blöcke zusammen [s] https://timingapp.com/automatic-time-tracking
- **Tyme (macOS):** Regeln starten Timer (Datei geöffnet, App gestartet), Pausen-Erinnerungen; echter Pomodoro-Modus nicht belegt [s] https://apps.apple.com/us/app/tyme-3/id1461456897

### Timeboxing im Kalender
- **Motion:** plant Aufgaben nach Frist, Dauer, Wichtigkeit um Termine und Arbeitszeiten herum, plant bei Änderung laufend neu [s] https://clickup.com/blog/motion-vs-reclaim/
- **Reclaim:** plant Fokuszeit, Aufgaben, Gewohnheiten flexibel über mehrere Kalender, löst Konflikte; Zeitauswertung nach Kategorien pro Tag/Woche, Firmen-/Team-Berichte [s] https://reclaim.ai/blog/motion-vs-reclaim, https://help.reclaim.ai/en/articles/4133660-viewing-and-interpreting-your-stats, https://reclaim.ai/features/time-tracking
- **Sunsama:** Tagesplanung mit Zeitblöcken; Timer und „actual time“ einer Aufgabe gehen als Einträge mit Start/Ende nach Toggl Track, heutige Einträge werden nachgeführt; Kanal → Toggl-Workspace/Projekt/Kunde/Tags [s] https://help.sunsama.com/docs/toggl-integration
- **Akiflow:** gesammelter Eingang, Aufgabe auf Kalender ziehen = Ereignis/Block [s] https://www.morgen.so/blog-posts/drag-and-drop-calendar
- **Amie:** Kalender und Aufgaben vereint mit Ziehen und Zeitblöcken (nur Konkurrenzquelle) [s] https://akiflow.com/blog/amie-vs-notion-calendar
- **Notion Calendar:** jede Datenbank mit Datum erscheint im Kalender; undatierte Seiten aus der Seitenleiste auf Tag/Uhrzeit ziehen [s] https://www.simonesmerilli.com/life/notion-calendar-database-integration

### Wie Blöcke zu Zeiteinträgen werden – drei Muster
1. **Timer im Block** (Sunsama, Toggl Focus): geplanter Block, tatsächliche Zeit per Timer, Eintrag mit echtem Start/Ende.
2. **Block = Eintrag nach Bestätigung** (Toggl Track Kalender, Session → Kalender): vergangene Blöcke werden mit einem Klick übernommen [w für Toggl-Track-Kalender].
3. **Automatik + Regel** (Timing, Tyme): Aktivitäten werden gesammelt, Regeln ordnen sie Projekten zu, der Mensch bestätigt.
Gemeinsam: **geplant und tatsächlich bleiben zwei Werte**; Abweichung ist die eigentliche Information (Toggl „planned vs. actual“) [s] https://toggl.com/use-cases/personal-productivity.

---

## Was ein Klassenbester haben muss

**Aufgabenmodell**
- [ ] Hierarchie Projekt → Abschnitt/Paket → Aufgabe → Unteraufgabe (beliebig tief) → Checkliste; Kostenstelle und Projekt als Buchungsziele daneben.
- [ ] Eine Aufgabe in mehreren Projekten/Listen, aber **pro Zeiteintrag eindeutig, auf welches Projekt er zählt** (wie Asana `attributable_to`).
- [ ] Mehrere Zuständige plus Beobachter; Zeit erfassen kann jeder Beteiligte **gleichzeitig** (monday kann das nicht).
- [ ] Status je Projekt mit Kategorien (offen/aktiv/fertig/abgebrochen); eigene Felder als Einstellung, nicht Code.
- [ ] Start, Ende, Dauer, Fälligkeit mit optionaler Uhrzeit; wiederkehrende Aufgaben.
- [ ] Schätzung in Stunden (und optional Punkten) und **Restaufwand**; geplant gegen tatsächlich in jeder Ansicht.

**Abhängigkeiten und Termine**
- [ ] Alle vier Typen FS/SS/FF/SF, Lag und Lead in Arbeitstagen und Stunden.
- [ ] Ziehen im Gantt: Anfasser an Start- oder Ende-Kante auf andere Aufgabe; gegriffene Kanten bestimmen den Typ.
- [ ] Drei Verschiebe-Modi wie Notion/monday: streng (Nachfolger folgen), nur bei Überlappung (Puffer wird verbraucht), nur zeigen. **Verschieben ist eine Geste mit Undo**, keine Rückfrage.
- [ ] Arbeitskalender mit Wochenenden, Feiertagen, Betriebsurlaub, auch bei verborgenen Wochenenden korrekt.
- [ ] Kritischer Pfad und Puffer (frei/gesamt) als Anzeige; Meilensteine mit Dauer 0.
- [ ] Baseline-Schnappschüsse und Abweichung je Aufgabe.
- [ ] Konflikte als Warnung am Werkstück (blockierte Aufgabe gestartet, Nachfolger vor Vorgänger), nicht als Sperre.

**Kanban**
- [ ] Spalten aus Status oder beliebigem Feld; Ziehen schreibt das Feld und löst Automationen aus.
- [ ] WIP-Grenzen min/max je Spalte, auch über Spaltengruppen und je Swimlane (Lücke bei Jira) – als Warnung.
- [ ] Swimlanes nach Person, Projekt, Gewerk, Priorität; Kartenbild optional, Standard „kein Bild“.

**Auslastung**
- [ ] Kapazität aus Arbeitsplan **je Wochentag** (Teilzeit Mo–Do korrekt), minus Abwesenheiten und Feiertage, minus Termine.
- [ ] Last aus Restaufwand, nicht Erstschätzung; Verteilung wählbar (gleichmäßig, vorne, hinten).
- [ ] Überlast farbig je Tag/Woche, Aufgaben auf freien Tagen markiert; Ziehen = neu zuweisen oder neu terminieren.
- [ ] Platzhalter-Rollen („Schreiner“, „Elektriker“) mit Kapazität, später durch Person oder Firma ersetzen (wie BCS) – wichtig fürs Koordinieren von Gewerken.

**Zusammenarbeit**
- [ ] Kommentare mit Erwähnung, Anhänge, Bilder; Markierungen auf Bild/PDF, jede Markierung wird Unteraufgabe.
- [ ] Freigaben mit Freigeben / Änderungen erbitten / Ablehnen und Begründung; Freigabestatus auch für Zeiteinträge (Entwurf → eingereicht → freigegeben/abgelehnt) und Abrechenbarkeit je Eintrag.

**Automationen**
- [ ] Auslöser → Bedingung → Aktionen mit Verzweigung und fester Reihenfolge; Auslöser auch „Zeit erfasst“ und „Schätzung überschritten“; Aktion „Timer starten/stoppen“.

**Anbindung (alfa_os verbindet, was andere besser können)**
- [ ] Import/Sync aus Asana, ClickUp, monday, Linear, Jira per inkrementellem Polling (Asana-Events-Token, Jira `worklog/updated`, `updatedAt`-Filter), Vollabgleich als Rückfall, Vorschau und Undo; Herkunft je Datensatz.
- [ ] `Retry-After` und Komplexitätsbudgets beachten; Schreiben nur, wo die Quelle es erlaubt (monday-Zeit nicht schreibbar).

**Fokus und Timeboxing**
- [ ] Ein Timer, wahlweise Stoppuhr, Countdown oder Pomodoro (Fokus/Pause/Zyklen), immer an Aufgabe und Buchungsziel; jeder Zyklus wird Zeiteintrag.
- [ ] Aufgaben in den Kalender ziehen = geplanter Block; vergangene Blöcke mit einer Geste zu Einträgen machen; geplant und tatsächlich getrennt speichern.
- [ ] Optional automatische Aktivitätserfassung (Apps, Dokumente) mit Regeln durch Ziehen, Mensch bestätigt.
- [ ] Planer, der Aufgaben in freie Kalenderzeit legt und bei Änderung neu vorschlägt (Motion/Reclaim) – legt nur vor, der Nutzer rückt zurecht.
