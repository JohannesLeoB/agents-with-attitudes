# 03 Domain rules: time tracking and absences for small German companies

Status of research: 27.11.2026. Not legal advice. Values marked (verify) were conflicting or unconfirmed across sources. The values themselves belong in a pack; the code only holds the mechanism (rule types, calendars, accounts, exports).

---

## 1. Duty to record working time (Arbeitszeiterfassungspflicht)

### Current law (in force)
- **EuGH 14.05.2019, C-55/18 (CCOO):** Member states must oblige employers to run an "objective, reliable and accessible" system recording daily working time.
- **BAG 13.09.2022, 1 ABR 22/21:** Applies now in Germany via § 3 Abs. 2 Nr. 1 ArbSchG. Every employer, every size. It covers start, end and duration (so overtime too). No prescribed form: paper, Excel and app are all allowed. The Betriebsrat has no right to *initiate* the introduction (it is a legal duty), but co-determines *how* it is done (§ 87 Abs. 1 Nr. 6/7 BetrVG).
- **§ 16 Abs. 2 ArbZG (old, still valid):** Record working time beyond 8 h per Werktag. Keep those records **2 years**.
- **No fines yet** for missing general recording (fines only for § 16 ArbZG and MiLoG). Courts use missing records against employers in overtime suits.

### ArbZG reform (Referentenentwurf BMAS 18.06.2026, NOT in force)
Status: ministry draft; Länder/association consultation and coordination between ministries still pending; no cabinet decision as of Sept–Nov 2026. In force at the earliest late 2026, more likely 2027. Coalition dispute over whether the weekly cap needs a Tarif link.
- **Electronic, daily** recording of start, end and duration. Technology-neutral (device, app, spreadsheet).
- **Delegation** to employees or third parties (supervisor, hirer) allowed. The employer stays responsible and must instruct.
- **Vertrauensarbeitszeit** stays allowed, but recording does not lapse. The employer must take measures so that it learns about violations of duration and timing rules.
- **Right of employees to information:** a copy of their own records on request (paper or electronic).
- **Transitional rules (form only, not the duty itself):** 1 year non-electronic for all; < 250 employees up to 2 years; < 50 up to 5 years.
- **Small businesses ≤ 10 employees:** paper allowed permanently; daily recording still required.
- **Tarif deviations:** non-electronic and not same-day records possible, but at the latest by the **7th calendar day** after the work. Employers without a Tarif can adopt this through a reference clause.
- **Weekly maximum instead of daily:** only through a Tarif opening clause (§ 7 ArbZG-E) with health-protection measures; 48 h/week in discussion; longer single days (12–13 h) possible.
- **Retention:** in Germany, for the whole duration of the work, at most 2 years in total; keep available at the place of work, on construction sites at the site; in German.
- **Fines** up to 30,000 € (§ 16 para. 2, 5, 6 ArbZG-E).
- MiLoG/AEntG duties (7 days) remain unaffected.

**For the app:** design for daily start/end/break plus duration now; recording by employees with employer approval; an employee export "copy of my records"; site-ready (offline on the phone, visible at the site). Store the company size as a setting (determines transition and paper exemption). The 7-day deadline is a pack value.

Sources:
- https://www.hwkno.de/artikel/neuer-referentenentwurf-zur-aenderung-des-arbeitszeitgesetzes-76,0,15961.html
- https://der-arbeitszeitrechner.de/arbeitszeitgesetz-2026-reform/
- https://www.clockin.de/blog/reform-des-arbeitszeitgesetzes---pflicht-zur-arbeitseiterfassung-in-2026
- https://www.vbu-net.de/referentenentwurf-eines-gesetzes-zur-aenderung-des-arbeitszeitgesetzes/
- https://www.bundesarbeitsgericht.de (1 ABR 22/21)
- https://curia.europa.eu (C-55/18)
- https://www.gesetze-im-internet.de/arbzg/

---

## 2. ArbZG: limits the app must check (current law)

| Rule | Value | Norm |
|---|---|---|
| Daily standard | 8 h per Werktag (Mon–Sat) | § 3 |
| Daily maximum | 10 h, if the average over 6 calendar months / 24 weeks is ≤ 8 h per Werktag | § 3 |
| Weekly implicit | 48 h (6 × 8), average | § 3 |
| Breaks | > 6 h to 9 h: 30 min; > 9 h: 45 min; split into blocks of ≥ 15 min; no more than 6 h at a stretch without a break | § 4 |
| Rest period | 11 h without interruption after the end of the working day | § 5 |
| Night time | 23–6 h (bakeries 22–5); night work = > 2 h of night time | § 2 |
| Night workers | 8 h, extendable to 10 h if the average over 1 calendar month / 4 weeks is ≤ 8 h | § 6 |
| Sunday/holiday | Work ban 0–24 h, with exceptions (§ 10); ≥ 15 Sundays off per year; replacement rest day within 2 weeks (Sunday) or 8 weeks (holiday) | §§ 9–11 |
| Deviations | Tarif/Betriebsvereinbarung (§ 7) | § 7 |
| Recording | > 8 h per day, 2 years | § 16 |

Exempt: executive employees (leitende Angestellte, § 18). Several employers: hours add up (§ 2 Abs. 1).

**Warnings in the app:** daily > 8 h (info) / > 10 h (violation); 6-month average > 8 h; missing break by threshold; rest period < 11 h; Sunday/holiday work without a replacement rest day; fewer than 15 free Sundays per year; more than 6 h without a break.

---

## 3. Youth employment protection (JArbSchG, under 18)
- 8 h/day, 40 h/week; 8.5 h if other days are shorter (§ 8).
- 5-day week (§ 15); Saturday and Sunday free with sector exceptions (§§ 16, 17).
- Breaks: > 4.5–6 h: 30 min; > 6 h: 60 min; blocks of ≥ 15 min; no more than 4.5 h without a break (§ 11).
- Rest period 12 h (§ 13); night rest 20–6 h, exceptions for age 16+ e.g. bakeries, hospitality (§ 14).
- Vocational school days count toward working time (§ 9).
- Holiday by age at the start of the year: under 16: 30, under 17: 27, under 18: 25 Werktage (§ 19).
- **App:** date of birth (as a field) triggers the youth profile until age 18.
- https://www.gesetze-im-internet.de/jarbschg/

---

## 4. Minimum wage and minijobs (MiLoG)
- Minimum wage: **13.90 €/h from 1.1.2026, 14.60 €/h from 1.1.2027.**
- Minijob limit is dynamic (10 h × minimum wage × 13/3): **603 €/month in 2026, 633 € in 2027.** Occasional overshoot at most twice a year up to double the limit. Midijob 603.01–2,000 € (2026).
- **§ 17 MiLoG:** For minijobbers (except private households) and the sectors in § 2a SchwarzArbG (including the **construction trades**, hospitality, building cleaning, trade-fair construction, freight, security, forestry, meat): record **start, end and duration** of daily work **by the end of the 7th calendar day** after the work; keep **2 years**, in German.
- MiLoDokV exemption above a regular monthly salary of about **4,461 €**, or **2,974 €** if paid for the last 12 months (2026 values, verify). Close family members are exempt.
- Hours check: monthly hours × hourly wage ≤ minijob limit; also, monthly pay / hours worked ≥ minimum wage (also catches "too many hours" in a fixed-wage minijob).
- Working-time accounts in MiLoG context: overtime credited to an account must be settled within **12 months** (§ 2 Abs. 2 MiLoG); the account may not exceed **50 %** of the contractual working time per month.
- Sources: https://www.bundesregierung.de/breg-de/schwerpunkte/wirksam-regieren/mindestlohn-steigt-2391010 · https://magazin.minijob-zentrale.de/minijob-mindestlohn-2026-2027/ · https://www.deutsche-rentenversicherung.de/BadenWuerttemberg/DE/Presse/Pressemitteilungen/2025/251222_Minijob.html · https://www.ihk.de/ostbrandenburg/zielgruppeneinstieg-gruender/arbeitsrecht/mindestlohn-nach-dem-mindestlohngesetz-1957854 · https://www.gesetze-im-internet.de/milog/__17.html

---

## 5. Overtime and time accounts
No statute regulates them; they come from the contract, Betriebsvereinbarung or Tarif. That is why everything here is a **setting or pack**:
- **Gleitzeit:** core time, frame time (e.g. 6–20 h), balance band (e.g. −20 / +40 h), settlement period (month, quarter, year), carry-over cap, expiry ("cut-off") of excess hours.
- **Traffic-light account (Ampelkonto):** green / yellow / red thresholds (e.g. ±20 / ±40 / beyond) → yellow: employee steers on their own; red: talk with the supervisor, measures. Purely configurable thresholds and messages.
- **Long-term account (Wertguthaben, §§ 7b–7f SGB IV):** money value, not hours; requires a written agreement, insolvency protection, is administered via payroll. The app shows it and hands it over; it does not manage it.
- **Overtime pay:** only if agreed; flat-rate clauses ("covered by salary") only valid if transparent (BAG). Proof of overtime: the employee must show that the overtime was ordered, approved or tolerated (BAG 4.5.2022, 5 AZR 359/21) → **approval status per entry** is a mechanism.
- **Recording vs. account:** recording = actual time; account = actual minus target (the target comes from the working-time model, minus holidays/absences).
- Construction (BRTV-Bau): Tarif working-time account with a caps of 150 h / −30 h, season rules (pack value, verify per Tarif).

---

## 6. Holidays (BUrlG)
- **Minimum:** 24 Werktage on a 6-day week = **20 working days on a 5-day week** (§ 3). Contract/Tarif usually 25–30.
- **Part-time / other distribution:** entitlement × working days per week / 6 (or /5 based on 20). Example 3-day week: 20 × 3/5 = 12 days. When the model changes during the year: calculate per section (EuGH/BAG: holiday already earned is not reduced).
- **Waiting period:** full entitlement after 6 months (§ 4).
- **Pro rata (§ 5):** 1/12 per full month if the waiting period is not met in the calendar year, or if the employee leaves before it is met, or **leaves in the first half of the year** after meeting it. Leaving in the second half: full statutory entitlement (contractual extra days pro rata if agreed). Fractions **≥ 0.5 rounded up** (§ 5 Abs. 2); smaller fractions stay as fractions (no rounding down to zero).
- **Previous employer:** no double claim (§ 6); a holiday certificate is issued on leaving.
- **Carry-over (§ 7 Abs. 3):** holiday must be taken in the calendar year; carry-over to **31.3.** of the following year only for urgent operational or personal reasons (contract can be more generous).
- **Expiry only after the employer's duty to cooperate:** (BAG 19.2.2019, 9 AZR 423/16 ff.) The employer must actually enable the employee to take it: concrete notice of the remaining days, request to take them, warning of expiry, in good time and verifiably. Without notice: no expiry; limitation (3 years) only starts at the end of the year in which the notice was given (BAG 20.12.2022, 9 AZR 266/20). **Long-term illness:** expiry 15 months after the end of the holiday year (BAG 9 AZR 401/19), but if the employee worked part of the year, only after notice.
  → **App:** a "notice of remaining holiday" record per employee/year with date and proof of delivery; warning if days remain and no notice was given; 31.3. deadline in the calendar.
- **Half days:** not provided for by law; allowed by agreement or company practice; whole days are the rule (§ 7 Abs. 2: give holiday in one piece). Setting: holiday unit (days / half days / hours, the latter for irregular models).
- **Illness during holiday:** days with a doctor's certificate are not counted (§ 9).
- **Severely disabled:** +5 working days (§ 208 SGB IX), pro rata.
- **Parental leave:** the employer *may* reduce by 1/12 per full month of parental leave (§ 17 BEEG), by declaration. **Maternity protection** counts as time worked (§ 24 MuSchG).
- **Compensation on leaving:** remaining holiday is paid out (§ 7 Abs. 4).
- **Heiligabend/Silvester:** not public holidays; free half or full days only by contract, Tarif or practice → setting per day (0 / 0.5 / 1, holiday deducted or not).
- Sources: https://www.gesetze-im-internet.de/burlg/ · https://cms.law/de/deu/legal-updates/verfall-und-verjaehrung-von-urlaubsanspruechen-sowie-urlaubsabgeltungsanspruechen-bei-unterlassenen-mitwirkungsobliegenheiten-des-arbeitgebers-updat · https://www.ihk.de/coburg/beratung-und-service/recht-und-steuern/arbeitsrecht/urlaubsanspruch-verjaehrung-5854286 · https://www.haufe.de/personal/arbeitsrecht/wann-verfaellt-der-urlaub-bei-dauerhafter-arbeitsunfaehigkeit_76_520248.html

---

## 7. Other absences

| Type | Rule | App mechanism |
|---|---|---|
| **Illness (EFZG)** | Continued pay 6 weeks per illness (§ 3), after a 4-week waiting period; repeat illness from the same cause: new entitlement after 6 months without it, or 12 months after the first; certificate from day 4 (§ 5), employer may require it earlier (setting). | Count sick days per case and per cause; warning at 6 weeks ("Krankengeld from day 43"); link to the case. |
| **eAU** | Since 1.1.2023 the employer retrieves the certificate electronically from the health insurer (§ 109 SGB IV); the employee still has to report sick and see a doctor. Not for private insurance, foreign doctors, rehab, or for minijobs in private households. | Absence "sick (eAU retrieval pending / retrieved)", retrieval runs through payroll software (DATEV/eAU module), not through the app. |
| **Sick child** (§ 45 SGB V) | 2026: 15 working days per child and parent, 30 for single parents (max 35/70). **From 2027 back to 10/20 (max 25/50)** unless extended. Paid by the employer only if § 616 BGB is not excluded; otherwise child sickness benefit from the insurer. Child under 12. | Absence type with an annual quota per child (pack value per year). |
| **§ 616 BGB** | Paid leave for a "relatively insignificant time" for personal reasons (own wedding, birth, death, move, doctor's appointment that cannot be moved). Can be excluded or concretised by contract. | Catalogue of special leave = pack/settings (event → days, paid yes/no). |
| **Maternity protection (MuSchG)** | 6 weeks before / 8 after birth (12 for premature, multiple, disabled child); **since 1.6.2025 graduated after miscarriage**: from week 13: 2 weeks, week 17: 6, week 20: 8 (verify). Bans on employment; maternity time counts toward holiday. | Absence type with automatic calculation from the due date (sensitive health data, see DSGVO). |
| **Parental leave (BEEG)** | Up to 3 years per child; request 7 weeks before (13 weeks for age 3–8); part-time 15–32 h/week possible. | Period absence; optional holiday reduction 1/12. |
| **Educational leave** | State law; all states except **Bavaria**; **Saxony** adopted a law in 2026 (from 2027, about 3 days); usually 5 days/year or 10 in 2 years; small-business exemptions vary by state (e.g. < 10 / < 20 employees); Saxony-Anhalt allows half days from 9/2026. | Pack table per state: days, reference period, small-business threshold, half days. |
| **Short-time work (Kurzarbeit, §§ 95 ff. SGB III)** | Requires a Betriebsvereinbarung or individual agreement; short-time work benefit 60/67 % of lost net pay; standard duration 12 months, **24 months until 31.12.2026** (4. KugBeV, for companies that started before 2026). Seasonal short-time work (Saison-KuG) in construction (Dec–Mar). | "Hours lost" per day = target minus actual; monthly export for the application; absence type "Kurzarbeit". |
| Others | Care leave (Pflegezeit / Familienpflegezeit), short-term care leave 10 days, Betriebsrat work, works meeting, vocational school, military service, civil protection | Catalogue of absence types in the pack. |

Sources: https://www.gesetze-im-internet.de/entgfg/ · https://www.bundesgesundheitsministerium.de/themen/praevention/kindergesundheit/faq-kinderkrankengeld.html · https://www.kita.de/wissen/kinderkrankengeld/ · https://gpr.bremen.de/sixcms/media.php/13/Rundschreiben%20Nr.%2005-2025.pdf · https://www.lto.de/recht/hintergruende/h/muttschutzgesetz-schwangerschaft-reform-schutzfristen-fehlgeburt · https://lsjv.rlp.de/fileadmin/lsjv/Themen/Arbeit/Bildungsfreistellung/Bildungsfreistellung_in_den_Laendern_2026-2025.pdf · https://www.personalwirtschaft.de/?p=200435 · https://www.ihk.de/dresden/servicenavigation/presse-publikationen/meldungen/bezugsdauer-fuer-kurzarbeitergeld-verlaengert-6411554 · https://www.gesetze-im-internet.de/kugbev_4/BJNR1520A0025.html

---

## 8. Public holidays
Nationwide (9): New Year, Good Friday, Easter Monday, 1 May, Ascension, Whit Monday, 3 October, 25/26 December. Plus by state:
- Epiphany 6.1.: BW, BY, ST
- International Women's Day 8.3.: BE, MV
- Corpus Christi: BW, BY, HE, NW, RP, SL; **SN only in certain municipalities in Landkreis Bautzen**, **TH only in predominantly Catholic municipalities**
- **Augsburger Friedensfest 8.8.: city of Augsburg only** (only municipal holiday in Germany)
- **Assumption 15.8.: SL; BY only in predominantly Catholic municipalities** (about 1,700 of 2,056; list from the Bavarian State Office for Statistics)
- World Children's Day 20.9.: TH
- Reformation Day 31.10.: BB, HB, HH, MV, NI, SN, ST, SH, TH
- All Saints 1.11.: BW, BY, NW, RP, SL
- Day of Repentance and Prayer: SN
- Easter Sunday / Whit Sunday: BB (statutory, relevant for surcharges)
- One-offs (e.g. Berlin 8.5.2025): must be possible as an entry
- **Place of work** counts (§ 3b EStG and holiday law), not the residence → holiday calendar per **work location / site** (state + municipality). Montage in another state: the holiday at the site applies.
- Holiday on a working day: target time drops to 0 (Entgeltausfallprinzip, § 2 EFZG); for part-timers only if the day is a working day for them.
- Sources: https://www.gesetze-bayern.de/Content/Document/BayFTG-1 · https://www.bund-verlag.de/dam/jcr:e7d30f14-bef3-41cc-b613-33f2a3b6566a/Sonn%2520und%2520Feiertagsarbeit%2520%25C3%259Cbersicht%2520Gesetzliche%2520Feiertage.pdf · https://www.feiertage-deutschland.de/2027/

---

## 9. Working-time models (all are settings)
- Fixed week (target per weekday, e.g. Mon–Thu 8.5 h, Fri 6 h)
- Part-time with fixed days (only Mon/Tue/Wed) or hours per week distributed freely
- Shift/roster (shift plan with start/end, rotation)
- Annual hours (target per year, monthly target derived or even)
- Trust-based working time (record time, no target/actual account or only for display)
- Minijob (monthly hours cap derived from the limit)
- Changes valid from a date (history of models!), since holiday and target depend on the model on each day.

---

## 10. Craft trades and construction sites
- **Travel time:** journey from the business to the site / customer = working time (BAG; "ordered" travel). Travel from home directly to the site: working time only for the part exceeding the normal commute (Tarif rules, e.g. BRTV-Bau, vary). Pure travel as a passenger: working time in the sense of pay if agreed or customary; ArbZG working time only if work is done (BAG 5 AZR 553/17 abroad: necessary travel time paid). → Entry types "Work", "Travel (driver)", "Travel (passenger)", "Loading/yard", each with "counts as ArbZG working time" and "billable" as pack/settings.
- **Montage / external work:** allowances (meal allowance, overnight) per tax rules; site holiday calendar.
- **Hourly work (Regie / Stundenlohnarbeiten), VOB/B § 15:** report start beforehand; hand in hourly sheets **daily or weekly** (according to custom); the client certifies and returns within **6 working days** (§ 15 Abs. 3); contents: who did what, when, where (staff, hours, material, equipment). Sheets not returned in time count as accepted (§ 15 Abs. 3 S. 5 VOB/B, verify, only if VOB/B agreed). Under the BGB, proof is up to the contractor. → **Signed hourly report** (client signature on the device, timestamp, PDF) is the core document for billing.
- **Time sheets in the craft trades:** hours per job/cost centre, activity, material; basis for costing and actual-cost calculation.
- **Construction diary (Bautagebuch):** usually the site manager's duty (HOAI/contract), not a legal duty for the contractor; contents: weather, staff on site, progress, obstructions, instructions. → The time entries feed the diary (who was on site), the diary itself belongs in the project area.
- **SOKA-BAU / ULAK (construction main trades):** holiday entitlement via the holiday fund, monthly reporting of gross wages / hours; does not apply to carpenters/joiners (Tischler) (except for some construction-related work). Pack topic "Bau".
- Sources: https://www.bauprofessor.de/stundenlohnzettel/ · https://lxgesetze.de/vob-b-2016/15 · https://www.handwerksblatt.de/themen-specials/handwerker-rechnung-was-sie-wissen-sollten-themen-special/stundenlohnzettel-anforderungen-an-die-stundenabrechnung-stundenzettel-urteil-werklohn-stundenverguetung-vob · https://www.ingenieur.de/fachmedien/hlh/verguetung-von-stundenlohnarbeiten-nach-der-vob-b/

---

## 11. GoBD, retention
- Time entries that feed into **invoices** (hourly billing, Regie) or **payroll** are tax-relevant records → GoBD: immutability (changes logged with old value, who, when), complete, in time, orderly, machine-readable on inspection (Z1–Z3 data access).
- Retention (§ 147 AO, § 257 HGB): booking vouchers / invoices **8 years** (since 1.1.2025, BEG IV); payroll account (§ 41 EStG) and wage-tax documents **6 years**; ArbZG/MiLoG records **2 years** (as a minimum, plus GoBD where they are vouchers). Runs from the end of the calendar year.
- → Mechanism: no physical delete of booked/billed entries; correction as a new version; "closed" status per month (after payroll export); deletion after the deadline (DSGVO).
- Sources: https://www.ihk.de/aschaffenburg/recht/steuern/aufbewahrung-von-geschaeftsunterlagen-6837046 · https://www.haufe.de/id/beitrag/aufbewahrungspflichten-lohnsteuer-HI726554.html

---

## 12. Data protection and works council
- **Legal basis:** Art. 6 Abs. 1 lit. c DSGVO (legal obligation to record) and Art. 88 DSGVO / § 26 BDSG (employment relationship; § 26 Abs. 1 BDSG partly in doubt after EuGH C-34/21 of 30.3.2023, so lit. b/c are used). Health data (sickness, maternity protection) = Art. 9 DSGVO → only "sick", never a diagnosis; access only for HR/payroll.
- **Data minimisation:** record start, end, break and job; **no GPS tracking in the background, no screen or activity monitoring**, no keystrokes. Location at most as a one-time "clock-in location" if needed and agreed, otherwise none. Purpose limitation: performance evaluation from time data needs its own basis.
- **Works council (§ 87 Abs. 1 BetrVG):** Nr. 2 (start/end of daily working time, breaks), Nr. 3 (overtime, short-time work), Nr. 5 (holiday principles, holiday plan), **Nr. 6 (technical devices that are suitable to monitor behaviour or performance — "suitable" is enough, any time-tracking software)**, Nr. 7 (health protection). → Introduction needs a Betriebsvereinbarung if a works council exists (from 5 employees possible). Settings: role model and visibility must be configurable to match the BV.
- **Who sees what (default suggestion):** employee: own entries, account, holiday; team lead: approval of team entries and absences, absences of the team without reason ("away"), no sick reason; HR/owner: everything incl. absence types; payroll firm/tax advisor: export only. Sick reason visible only to HR.
- **Rights:** access (Art. 15) = copy of own records (also in the ArbZG draft); deletion after retention period.
- Sources: https://www.gesetze-im-internet.de/betrvg/__87.html · https://www.gesetze-im-internet.de/bdsg_2018/__26.html

---

## 13. Payroll handover (DATEV) and surcharges

### DATEV
- **LODAS** (tax advisor, mainly for small businesses) and **Lohn und Gehalt (LuG)** both import **ASCII files** (text with header `[Allgemein]`, `[Satzbeschreibung]`, `[Bewegungsdaten]`) for master data and transaction data. Transaction data line: personnel number, date / accounting month, value, processing key (e.g. 1 = hours, 2 = amount, 10 = days, 71 = holiday days taken, 72 = sick days, forum example, verify against the interface manual LODAS_SSH.pdf / help document 1080789), **wage type number (Lohnart)**, cost centre.
- Transfer via **DATEV Lohnimportdatenservice** (API on the DATEV developer portal, certified partners) or a file that the tax advisor imports. Test import before sending is mandatory (only the header is validated).
- **Wage types are client-specific** (the tax advisor defines numbers, e.g. 100 hourly wage, 200 overtime 25 %, …) → **mapping table "time type → wage type" = setting per company**, filled by the tax advisor; pack can only provide suggestions.
- Also: personnel number, consultant number, client number = settings.
- Sources: https://developer.datev.de/datev/platform/en/schnittstellenvorgaben/ascii · https://www.datev.de/content/dam/markenassets/marktplatz/schnittstellen-prozessgrafiken/Prozessgrafik_Lohnimportdatenservice.pdf · https://www.datev-community.de/t5/Personalwirtschaft/ASCII-Bewegungsdaten-aus-Drittanbieter-Software-nach-LODAS/m-p/408631

### § 3b EStG tax-free surcharges (only for hours actually worked)
| Time | Max. tax-free % of base wage |
|---|---|
| Night work 20–6 h | 25 % |
| Night 0–4 h if work started before 0 h | 40 % |
| Sunday 0–24 h (+ 0–4 h next day if started before) | 50 % |
| Public holidays and 31.12. from 14 h | 125 % |
| 24.12. from 14 h, 25./26.12., 1.5. | 150 % |
- Base wage capped at **50 €/h** for tax; social-security-free only up to a base wage of **25 €/h** (§ 1 SvEV).
- Night surcharge can be added to Sunday/holiday surcharge; Sunday and holiday at once: only the holiday rate.
- Holiday of the place of work counts.
- Only for hours actually worked at those times (exact time-stamped start/end needed, not just durations).
- → Mechanism: split each entry into time bands (night / 0–4 / Sunday / holiday / special day) based on the location calendar; the rate actually paid comes from contract/Tarif (setting); the tax-free cap is a pack value; export per band as its own wage type.
- Source: https://www.gesetze-im-internet.de/estg/__3b.html

---

## 14. Austria and Switzerland (brief)

### Austria
- **AZG/ARG:** normal 8 h/day, 40 h/week; maximum **12 h/day, 60 h/week**, average 48 h over 17 weeks; break 30 min at > 6 h; rest 11 h; weekend rest 36 h.
- **Recording duty for all businesses** (Arbeitsinspektorat), daily hours and breaks; simplifications: fixed schedule → record deviations only; Gleitzeit → employee records, employer checks; self-determined / home → balance records (duration only). Break records can be omitted if fixed by agreement. Employee gets a free copy. Missing records: overtime claims do not lapse.
- **Holiday (UrlG):** 30 working days = 25 days on 5-day week; 36/30 after 25 years of service; counted in working days; limitation 2 years after the end of the holiday year; holiday year can be calendar or service year.
- 13 public holidays nationwide (Good Friday no longer).
- Sick pay 6 weeks full, rising with years of service up to 12 weeks, then partial.
- Sources: https://www.wko.at/oe/arbeitszeit/arbeitszeit-aufzeichnungspflicht · https://www.usp.gv.at/en/mitarbeiter/arbeitszeit.html

### Switzerland
- **ArG:** weekly maximum **45 h** (industry, offices, technical staff, large retail) / **50 h** (other, incl. trades); breaks **15 min > 5.5 h, 30 min > 7 h, 60 min > 9 h**; rest 11 h; night 23–6 h, Sunday ban, overtime (Überzeit) capped at 170 / 140 h per year.
- **Recording (Art. 73 ArGV 1):** daily and weekly hours, compensation time, overtime, breaks ≥ 30 min; keep **5 years**. **Waiver** (Art. 73a): GAV required + ≥ CHF 120,000 gross/year + large autonomy + individual written agreement. **Simplified** (Art. 73b): daily duration only, for employees who set ≥ 25 % of their time themselves; by agreement with representatives, or individually in businesses < 50 employees; annual workload conversation.
- **Holiday (OR 329a):** min. 4 weeks (5 weeks up to age 20).
- Public holidays: only 1 August nationwide; others by canton (up to 8 equal to Sundays).
- Sick pay by court scales (Bern/Basel/Zurich) or daily benefit insurance → pack.
- Sources: https://www.weka.ch/themen/personal/arbeitszeit-und-absenzen/arbeitszeiterfassung/article/arbeitszeiterfassung-die-gesetzlichen-pflichten/ · https://www.weka.ch/themen/personal/arbeitszeit-und-absenzen/arbeitszeiterfassung/article/arbeitszeit-schweiz-gesetz-pflichten-pausen-und-ueberstunden/

---

## 15. What is machine, settings, pack

### Machine (code, same for everyone)
- Time entry (start, end, breaks, type, job/cost centre, location, origin, approval status, version history)
- Absence (type, period, half/whole/hours, status, proof)
- Working-time model with history (target per day)
- Account calculation (target/actual, carry-over, caps, expiry) driven by parameters
- Holiday ledger (entitlement, pro rata, carry-over, expiry, notice record)
- Calendar engine (holiday rules: fixed date, Easter-dependent, municipality-specific; half days)
- Rule engine: generic rule types ("max per day", "average over period", "break after X h", "rest period", "deadline for recording", "quota per year") with values from the pack, and the severity (info / warning / violation)
- Time-band splitter (night/Sunday/holiday bands)
- Month close (lock after export), corrections as new versions
- Export framework (ASCII/CSV/PDF), signature capture for reports
- Role and visibility mechanism

### Settings (company and user)
- Country/state, work locations (state + municipality), company size, Tarif/BV yes/no, works council yes/no
- Working-time models per employee (incl. part-time days, minijob, trainee/youth, executive)
- Holiday entitlement (contractual), holiday unit, half days allowed, 24.12./31.12. rule, holiday year, carry-over deadline, extra rules
- Gleitzeit/traffic-light thresholds, settlement period, carry-over cap, expiry
- Overtime: paid / account / flat-rate, approval required
- Surcharge rates actually paid; wage-type mapping; DATEV consultant/client number; personnel numbers
- Certificate required from day X; § 616 excluded yes/no; special leave catalogue
- Roles and visibility; approval workflow; travel time rules; rounding (prohibited? only if favourable)
- Retention and deletion periods (with pack minimum)

### DE rules pack (domain knowledge, swappable, versioned by date of validity)
- ArbZG limits (8/10 h, averaging 6 months/24 weeks, breaks 30/45 min at 6/9 h, 15-min blocks, rest 11 h, night 23–6, night worker averaging 1 month, Sunday/holiday ban, 15 free Sundays, replacement rest day 2/8 weeks), record > 8 h for 2 years; plus the reform as a dated future version (electronic, daily, 7-day deadline, transition by company size, exemption ≤ 10)
- JArbSchG profile (8/40 h, 5-day week, breaks 30/60 at 4.5/6 h, rest 12 h, night 20–6, holiday 30/27/25)
- MiLoG: minimum wage history (13.90 € 2026, 14.60 € 2027), minijob limit formula and values (603/633 €), § 17 recording deadline 7 days, 2 years, sector list § 2a SchwarzArbG, MiLoDokV thresholds, account 12 months/50 %
- BUrlG: 24 Werktage/20 days, waiting 6 months, 1/12 rules, rounding ≥ 0.5, 31.3., notice duty, 15-month rule, + 5 days severely disabled, parental leave 1/12
- EFZG: 6 weeks, 4-week waiting, repeat illness 6/12 months, certificate day 4
- Sick child quotas per year (2026: 15/30, max 35/70; 2027: 10/20, max 25/50)
- MuSchG periods (6/8/12 weeks, miscarriage 2/6/8)
- BEEG deadlines
- Educational leave per state
- Short-time work benefit duration and rates
- Holiday calendars per state + municipal rules (Augsburg 8.8., Assumption BY municipalities, Corpus Christi SN/TH municipalities), with sources
- § 3b EStG bands and caps (25/40/50/125/150 %, 50 €/25 € base wage)
- Retention periods (8 / 6 / 2 years)
- Absence type catalogue with paid/unpaid and DATEV processing key suggestions
- Sector sub-packs: "Bau" (BRTV, SOKA-BAU, Saison-KuG, construction site documents, VOB/B § 15 hourly sheets with 6-day return), "Tischler/Holz" (Tarif per region, verify)

AT and CH get their own country packs with the same rule types (other values: AT 12/60 h, 25 days, recording simplifications; CH 45/50 h, breaks 15/30/60, 5 years retention, 73a/73b).
