# 11 Labour law for time tracking (DE, with AT/CH), as of 2026-11-27

Scope: the rules a time and absence system can compute or has to support. Statutory texts are at gesetze-im-internet.de (links below). Items marked **[verify]** come from secondary sources only or depend on per-client configuration. Payroll-relevant values (minimum wage, Minijob limit) are annual and belong in settings or a pack, not in code.

---

## 0. Status of the ArbZG reform (the main open question)

**Current law is unchanged.** As of late November 2026 the ArbZG of 1994 still applies: 8 h per working day, up to 10 h with an average, and the duty to record all working time follows from case law (BAG 13.9.2022, 1 ABR 22/21, via §3 Abs. 2 Nr. 1 ArbSchG and EuGH 14.5.2019 C-55/18 CCOO). The law requires no particular form, so paper and Excel remain lawful.

Timeline:

| Date | Event |
|---|---|
| Apr 2023 | Referentenentwurf (Heil): electronic recording on the same day, transition 1/2/5 years, ≤10 employees exempt. Shelved. |
| Apr/May 2025 | Coalition agreement CDU/CSU–SPD: weekly instead of daily maximum "in line with the EU Working Time Directive" via social-partner dialogue; electronic recording "unbureaucratic" with transition periods for SMEs; Vertrauensarbeitszeit without recording to remain possible within EU limits. |
| 6 May 2026 | Minister Bas announces a draft for June. |
| ~18 Jun 2026 | BMAS Referentenentwurf becomes known (unofficial). Contents below. |
| early Jul 2026 | Reports say the coalition committee took the ArbZG reform out of its reform package (vendor source **[verify]**). |
| Oct 2026 | Change of Federal Labour Minister: reports name Alexander Schweitzer (SPD) as minister from mid-October **[verify]**; SPD working groups demand full electronic recording. |
| 18 Nov 2026 | Cabinet adopts the **Arbeitsrechtspaket** ("Gesetz zur Änderung bestimmter arbeitsrechtlicher Vorschriften und zum Schutz der Unternehmensmitbestimmung"). It contains **neither a weekly maximum nor a recording rule**. ArbZG changes are limited to Sunday/holiday work for bakeries/confectioners and public libraries (libraries up to 6 h). It also covers sachgrundlose Befristung up to 4 years with 6 extensions for contracts concluded until 31.12.2030, Textform for Befristung, and easier dissolution of employment against severance above 1.75× BBG. Planned in force early 2027; Bundestag deliberation pending. |
| 25 Nov 2026 | Law-firm commentary (Kliemt): the weekly maximum and the recording rule are not formally abandoned; the tariff reservation is the main point of dispute; no timetable. |

**The June 2026 Referentenentwurf** (summary by HWK Oldenburg and Kliemt). Treat it as the likely shape of a future law, not as current law:
- **Weekly maximum only via tariff**: the daily limit stays. A collective agreement, or a works/service agreement based on one, may replace it with a weekly limit (48 h on average, per EU 2003/88). The tariff rule must carry health safeguards: fewer long consecutive days, extra rest after long phases, limits for certain groups, a say for employees on compensation. Employers without a tariff can use it only through a reference clause to an existing tariff rule.
- **§16 Abs. 2 (draft)**: record start, end and duration of daily working time **electronically on the same day**. No specific system is required (terminal, app or spreadsheet all count). Employees or third parties (supervisors, the hirer in temporary work) may do the recording; the employer stays responsible and must instruct them.
- **§16 Abs. 4 (draft), Vertrauensarbeitszeit**: allowed, but recording still applies, and the employer must take suitable measures to learn of breaches of maximum and rest times. For software this means a violation report even when nobody approves hours.
- **Exemption**: ≤10 employees permanently exempt from the *electronic* form (paper allowed). The same-day duty remains unless a tariff deviates.
- **Transition (form only, not timing)**: all employers 1 year after entry into force; <250 employees 2 years; <50 employees 5 years.
- **Retention**: ≥2 years, in German, available in Germany; foreign employers with staff in Germany are covered.
- **Fines**: up to €30,000 for breaches of §16 Abs. 2, 5, 6. One vendor cites €50,000 **[verify]**.
- Other parts: shorter rest periods in some sectors, more Sunday work, and leitende Angestellte exempted from fewer rules.
- **November status**: a DEHOGA report (17 Nov) says the newer draft dropped both the weekly maximum and the recording rule entirely. The cabinet text of 18 Nov confirms that neither is included.

**What this means for the software:** build to the strictest likely target, which is cheap to meet: same-day, electronic, start/end/duration, 2-year retention, and a violation report that also covers trust-based employees. Keep the maximum rule (daily 10 h vs. tariff-weekly 48 h average) as a **pack/settings switch**, and give the company-size transition date a setting with no hard-coded date.

Sources: https://www.hwkno.de/artikel/neuer-referentenentwurf-zur-aenderung-des-arbeitszeitgesetzes-76,0,15961.html · https://kliemt.blog/2026/11/25/arbeitszeitreform-2026-wo-bleibt-die-angekuendigte-flexibilisierung · https://www.bmas.de/DE/Service/Presse/Pressemitteilungen/2026/kabinett-beschliesst-arbeitsrechtspaket.html · https://www.bundesregierung.de/breg-de/aktuelles/arbeitsrechtspaket-kabinett-2461564 · https://gastgewerbe-magazin.de/arbeitsrechtspaket-was-sich-bei-befristungen-aendern-soll-und-was-bei-der-arbeitszeit-fehlt-74016 · https://www.der-paritaetische.de/alle-meldungen/referentenentwurf-zur-aenderung-des-arbeitszeitgesetzes-woechentliche-anstelle-von-werktaeglicher-arbeitszeit/ · https://www.beck-aktuell.de/heute-im-recht/rechtspolitik-gesetzgebung/arbeitsrecht-reform-kabinettsbeschluss-kuendigungen-befristungen-2026-11-18 · https://cms.law/de/deu/legal-updates/arbeitsrecht-2026-das-reformpaket-fuer-aufschwung-und-beschaeftigung · BAG 1 ABR 22/21: https://www.bundesarbeitsgericht.de/entscheidung/1-abr-22-21/ · EuGH C-55/18: https://curia.europa.eu/juris/liste.jsf?num=C-55/18

**Related: tax-free overtime premiums.** This was planned by the coalition but has **no law and no Bundestag draft as of Nov 2026**. Only §3b EStG (night, Sunday, holiday) applies. Austria, by contrast, has it (see §10).

---

## 1. ArbZG in detail (current law)

Text: https://www.gesetze-im-internet.de/arbzg/

**Scope (§2, §18)**: employees and trainees. Excluded: leitende Angestellte (§5 Abs. 3 BetrVG), chief physicians, heads of public authorities, people living with those in their care in a household, church liturgy. Under-18s fall under the JArbSchG instead. Software needs a per-person flag "ArbZG applies".

**Working time (§2 Abs. 1)**: from start to end of work, *without* breaks. Bereitschaftsdienst (on-call at the workplace) counts as working time; Rufbereitschaft (on call from home) counts only for the time actually worked. Travel time counts depending on the case. Commuting does not count. Under §2 Abs. 1 Satz 1 Hs. 2, time worked for several employers is added up, so a second job counts toward the limits.

**§3 daily maximum**: 8 h per *Werktag* (Mon–Sat, so a 48 h week). Up to 10 h if the average is 8 h per Werktag within **6 calendar months or 24 weeks**. The averaging window is a free choice (fixed or rolling) and should be a setting. Holidays, leave and sick days count as 0 h for averaging; BAG doctrine says they cannot serve as compensation days. Statutory ceiling therefore: 60 h per week in single weeks, 48 h average.

**§4 breaks**: 30 min if work is over 6 h and up to 9 h; 45 min if over 9 h. Breaks can be split into segments of at least 15 min. No one may work more than 6 h in a row without a break. Breaks must be fixed in advance (at least as a time window); a break that is only recorded afterwards is a point of contention. Checks: total break per day ≥ required; no block over 6 h; segments under 15 min do not count.

**§5 rest**: at least 11 h uninterrupted after the end of daily work. Exceptions:
- §5 Abs. 2: down to 10 h in hospitals and care, hospitality, transport, broadcasting, agriculture and animal husbandry, if each reduction is offset within 1 calendar month or 4 weeks by extending another rest to at least 12 h.
- §5 Abs. 3: in hospitals and care, interruptions by on-call duty can be offset at other times.
- §7 Abs. 1 Nr. 3 and Abs. 2 Nr. 1: tariff down to 9 h with compensation.
- Brief work during the rest period (a phone call, an e-mail) interrupts it in principle; the period restarts.

**§6 night work**: night time is 23–6 h (bakeries 22–5). Night work means more than 2 h of night time. A night worker is someone who works nights in rotating shifts or on at least 48 days per calendar year. For night workers the 8 h limit applies; it extends to 10 h only with an average of 8 h within **1 calendar month or 4 weeks**. Further rights: a health check before starting and every 3 years (every year from age 50), at the employer's cost; transfer to day work for health reasons or child care. §6 Abs. 5: adequate paid days off or a reasonable premium, unless a tariff rules otherwise. Payroll link: §3b EStG tax-free premiums (20:00–06:00 25 %, 00:00–04:00 40 % if work started before midnight; Sunday 50 %; holiday 125 %; 24/25/26 Dec and 1 May 150 %; 31 Dec from 14:00 and 24 Dec from 14:00 125 %; base wage cap €50/h).

**§9–§11 Sundays and holidays**: no work 0–24 h. Shifted start up to 6 h earlier or later is possible for shift operations and driving. §10 lists exception industries (emergency services, hospitals, hospitality, transport, energy, agriculture, media and others); §13 allows authority approvals. §11:
- at least **15 work-free Sundays** per year;
- daily limits (§3, §6) also apply on Sundays and holidays;
- **Ersatzruhetag** for Sunday work within **2 weeks** (the employment week counts as part of it), for holiday work on a weekday within **8 weeks**;
- the Sunday rest or Ersatzruhetag must be granted together with the 11 h rest (in practice 35 h).

The 2026 Arbeitsrechtspaket would make undercutting the 15 free Sundays a separate administrative offence, extend bakery hours beyond 3 h (reports range up to 8 h **[verify]**) and allow public libraries 6 h. §12 lets a tariff reduce free Sundays (hospitality to 10, others to 6 or 8).

**§7 tariff deviations**: daily over 10 h without compensation, only if Bereitschaftsdienst makes up a regular and significant part of the time. Requires written consent of the employee (opt-out §7 Abs. 7, revocable with 6 months' notice) and an average of 48 h over 12 months. The employer must keep a list of opted-out employees (§16 Abs. 2).

**§16 records**: §16 Abs. 1 requires the law and the applicable tariff and works agreements to be displayed or made accessible. §16 Abs. 2 (current wording) requires recording of time over 8 h per Werktag and of all Sunday and holiday work, kept ≥ **2 years**, plus the opt-out list. Since BAG 2022, *all* working time must be recorded (start, end, duration, as the BAG's reasoning on EuGH suggests). Fines §22: up to €30,000. Crimes §23: deliberate repeated violations or endangering health.

**Jugendarbeitsschutzgesetz** (https://www.gesetze-im-internet.de/jarbschg/):
- 8 h/day and 40 h/week; 8.5 h if other days of the week are shorter (§8);
- breaks of 30 min for 4.5–6 h and 60 min for over 6 h, segments ≥15 min, no more than 4.5 h without a break (§11);
- rest 12 h (§13); night rest 20–6 h, with exceptions for hospitality to 22 h, bakeries from 5 h, and agriculture (§14);
- 5-day week (§15); no Saturday or Sunday work with exceptions; 2 free Sundays a month (§16–17);
- vocational school: one school day a week with over 5 lessons counts as 8 h (§9);
- leave (§19): 30 Werktage (under 16), 27 (under 17), 25 (under 18); age on 1 January is decisive.

**Mutterschutzgesetz** (https://www.gesetze-im-internet.de/muschg_2018/):
- §4: no overtime above **8.5 h/day or 90 h per double week** (under 18: 8 h / 80 h); monthly average no higher than contractual hours; rest ≥11 h.
- §5: no work 20–6 h; 20–22 h only with consent, a doctor's note and an authority procedure.
- §6: Sunday and holiday work only with consent and an Ersatzruhetag.
- §3 Schutzfristen: 6 weeks before birth (waivable), 8 weeks after (12 for premature or multiple births, or child disability).
- Since **1.6.2025**, Mutterschutz after miscarriage from week 13 (2 weeks), week 17 (6 weeks) and week 20 (8 weeks), each optional for the woman.
- §24: Schutzfristen count as worked time for leave; leave not taken carries over to after Mutterschutz/Elternzeit.

---

## 2. Leave (BUrlG)

Text: https://www.gesetze-im-internet.de/burlg/

- **§3 minimum** 24 Werktage on a 6-day basis, which is 20 days on 5 days. General formula: `days = 24 × working days per week / 6` (BAG). For irregular rosters, compute on an annual basis.
- **§4 waiting period** 6 months for the full entitlement.
- **§5 Teilurlaub** 1/12 per full month: (a) when the waiting period is not met in the year, (b) when leaving before the waiting period ends, (c) when leaving in the first half of the year after the waiting period. Fractions of at least half a day are rounded up (§5 Abs. 2); smaller fractions are not rounded down to zero but granted pro rata (BAG). Leaving in the second half of the year after the waiting period gives the full minimum entitlement (contractual extra leave can be pro-rated by contract).
- **§6** no double entitlement; the employer must issue a Urlaubsbescheinigung on exit, and the system should be able to import or print it.
- **§7 Abs. 3** leave expires at year end. Carry-over to **31.3.** of the next year only for urgent operational or personal reasons (contracts often provide more).
- **Mitwirkungsobliegenheit**: expiry only if the employer asked the employee in good time, in a concrete and transparent way, to take the leave and warned of expiry (EuGH 6.11.2018 C-684/16 Max-Planck; BAG 19.2.2019 9 AZR 423/16). Without the notice, leave carries forward indefinitely and the **statute of limitations** (§195 BGB, 3 years) only starts at year end after the notice (EuGH 22.9.2022 C-120/21; BAG 20.12.2022 9 AZR 266/20). For long-term illness, expiry is 15 months after the end of the leave year, but only if the employer gave the notice in the year in question, at least for the part of leave the employee could still have taken before falling ill (BAG 20.12.2022 9 AZR 245/19; EuGH C-518/20, C-727/20). **Software duty:** per employee and leave year, store a dated, provable notice (residual days, deadline, consequence) and repeat it each year. Without it, the "expired" status must not be set.
- **§7 Abs. 4 Abgeltung**: pay for leave not taken on exit, inheritable (EuGH C-569/16). Statutory minimum leave cannot be waived while employed, even in a court settlement (BAG 3.6.2025 9 AZR 104/24).
- **Part-time change**: leave earned before a reduction in working days keeps its number of days, not its hours, and is not reduced (EuGH 22.4.2010 C-486/08; EuGH 13.6.2013 C-415/12 Brandes; BAG 10.2.2015 9 AZR 53/14). Recompute the entitlement per period: `days per period × months / 12`. A change in hours per day with the same number of days changes only Urlaubsentgelt.
- **§9 sickness during leave**: days with a medical certificate are not counted and go back to the account. Leave is not extended automatically.
- **§11 Urlaubsentgelt**: average earnings of the last 13 weeks (overtime pay excluded, regular premiums included).
- **Extra statutory leave**: severely disabled employees get +5 working days (§208 SGB IX, pro rata for part of the year); youth leave under §19 JArbSchG.
- **Elternzeit reduction**: §17 BEEG, 1/12 per full month of Elternzeit, by declaration, not during part-time work in Elternzeit.
- **Sonderurlaub**: §616 BGB paid leave for a short personal hindrance (wedding, birth, death, moving, own doctor visit if unavoidable during work time); the amount is usually set by tariff or contract and §616 can be excluded by contract. Unpaid leave suspends the main duties; statutory leave does not accrue for full months of unpaid leave (BAG 19.3.2019 9 AZR 406/17).
- **Bildungsurlaub per Land** (pack table **[verify]** thresholds and recognised courses):
  - BW 5 days/year (Bildungszeitgesetz)
  - BY none
  - BE 10 days per 2 years (under 25: 10 per year)
  - BB 10 per 2 years
  - HB 10 per 2 years
  - HH 10 per 2 years
  - HE 5 per year
  - MV 5 per year
  - NI 5 per year
  - NW 5 per year (10 per 2 years); small-employer limits
  - RP 10 per 2 years
  - SL 6 per year (partly with own time)
  - SN none
  - ST 5 per year
  - SH 5 per year
  - TH 5 per year
  - Most Länder also set a minimum company size (often 5–10 or more employees) and a 6-month waiting period.

---

## 3. Sickness

- **EFZG §3** (https://www.gesetze-im-internet.de/entgfg/): 6 weeks of continued pay after a 4-week waiting period (§3 Abs. 3). For the **same illness** (Fortsetzungserkrankung), a new 6-week period starts only if the employee was not unable to work from that illness for 6 months, or 12 months have passed since the first incapacity. Because the employer may not know diagnoses, the health insurer answers whether an illness is a continuation (DTA "Vorerkrankungsanfrage"). Software must count days per illness case and leave the "same illness" decision to the payroll/insurer process. **"Einheit des Verhinderungsfalls"**: a new illness during an existing incapacity does not extend the 6 weeks.
- **§4** Entgeltausfallprinzip: pay what the employee would have earned, including regular overtime of the reference period (tariff may decide), and Sunday/night premiums for planned shifts.
- **§5 eAU since 1.1.2023**: employees insured in the statutory scheme must *report* the incapacity and its expected duration without delay and have it confirmed by a doctor if it lasts over 3 calendar days (employer may require it from day 1). The employer **retrieves** the eAU electronically from the health insurer via payroll software or sv.net (§109 SGB IV). There is no push; the employer queries per case and period. Excluded: privately insured employees, Minijobs in private households, rehab, AU certified abroad, children's sick notes for privately insured. Those still bring paper. Software: absence "sick" with status *reported / eAU requested / eAU confirmed / paper*. The query is triggered by DATEV/payroll, so alfa_os sends case data (person, from–to, date of report).
- Courts have reduced the evidential value of a certificate when it exactly covers a notice period (BAG 8.9.2021 5 AZR 149/21; BAG 13.12.2023 5 AZR 137/23). Not a software check; data note only.
- **Kind krank (§45 SGB V)**: in **2026 15 working days per child and parent**, at most 35 a year; single parents 30 per child, at most 70, children under 12 or with disability. This was extended for 2026 by the law of 22.12.2025. **From 2027** the regular 10/20/25/50 days apply again, unless extended (announced not to be **[verify]**). Inpatient stay with the child: unlimited (§45 Abs. 1a). The employer usually does not pay (unless §616 BGB is not excluded or a tariff says so). Payroll sends an Entgeltbescheinigung to the insurer. Software: absence type "Kinderkrank" with child reference and a per-year counter per child and parent, with the limits in settings by year.
- **Stufenweise Wiedereingliederung** (§74 SGB V, §44 SGB IX): the employee stays unable to work, the employer pays no wage (Krankengeld or Übergangsgeld instead), and hours follow the doctor's plan. Software: separate absence type that does not count as work toward the hours target, with daily plan hours. **BEM** (§167 Abs. 2 SGB IX): offer it once incapacity exceeds 6 weeks in 12 months, continuous or repeated. The software can compute this rolling sum and raise a note to HR.

Sources: https://www.gesetze-im-internet.de/sgb_5/__45.html · https://www.bundesgesundheitsministerium.de/themen/praevention/kindergesundheit/faq-kinderkrankengeld · https://www.tk.de/firmenkunden/fachthemen/versicherung-fachthema/kinderkrankengeld-aktuelle-regelungen-2160374 · https://www.gesetze-im-internet.de/sgb_9_2018/__167.html

---

## 4. Holidays by Land (Arbeitsort decides, not residence)

Nationwide: 1.1., Karfreitag, Ostermontag, 1.5., Christi Himmelfahrt, Pfingstmontag, 3.10., 25./26.12.

| Holiday | Länder |
|---|---|
| Heilige Drei Könige 6.1. | BW, BY, ST |
| Internationaler Frauentag 8.3. | BE, MV (since 2023) |
| Ostersonntag, Pfingstsonntag | BB (Sunday rules apply anyway) |
| Fronleichnam | BW, BY, HE, NW, RP, SL; SN and TH only in designated communities (Sorbian/Catholic, Eichsfeld) |
| Augsburger Friedensfest 8.8. | only Stadt Augsburg (BY) |
| Mariä Himmelfahrt 15.8. | SL; BY in communities with a Catholic majority (list from the Bavarian Statistical Office, updated after each census) |
| Weltkindertag 20.9. | TH |
| Reformationstag 31.10. | BB, HB, HH, MV, NI, SN, ST, SH, TH |
| Allerheiligen 1.11. | BW, BY, NW, RP, SL |
| Buß- und Bettag | SN (Wednesday before 23.11.) |

One-off holidays happen (BE 8.5.2025, 75 years after the end of the war), so the holiday table must be data that can be updated, not formulas only. Easter-based holidays come from the Gauss/Meeus computation. **Heiligabend and Silvester** are not statutory holidays; half or whole days off come only from tariff, contract or company practice (betriebliche Übung after repeated grant). They are a company setting: hours-target reduction 0, 50 or 100 %, and does it consume leave (often 0.5 days). Holiday pay follows §2 EFZG (Entgeltausfallprinzip). A holiday during Kurzarbeit is paid at the Kurzarbeit level. A holiday on a planned day off gives no compensation without a rule.

Source: state holiday laws, overview https://www.arbeitstage.org/ and e.g. BY https://www.gesetze-bayern.de/Content/Document/BayFTG; for Fronleichnam in SN/TH check the respective Feiertagsgesetz and ordinance.

---

## 5. Working-time accounts, overtime, minimum wage, Mini/Midijob

- **Gleitzeit / Kernzeit / Ampelkonto**: no statute, so the rules come from a works agreement (§87 Abs. 1 Nr. 2, 3 BetrVG requires co-determination on start, end, breaks and temporary extension or reduction). Typical parameters, all settings:
  - balance limits (e.g. ±40 h) with traffic-light thresholds;
  - settlement period;
  - **Kappung**: hours above a limit are forfeited. This is allowed only if agreed, transparent, and not for hours ordered or tolerated by the employer. Under MiLoG it must never cut into minimum-wage pay. The software must log forfeited hours, never delete them silently.
  - core-time violations;
  - rounding: rounding in the employer's favour is problematic; recording to the minute is safer.
- **MiLoG §2 Abs. 2** (https://www.gesetze-im-internet.de/milog/): hours above contractual hours on a written working-time account must be offset by paid time off or paid out **within 12 calendar months after the month of accrual**. The monthly addition may not exceed **50 % of contractual monthly hours**. This does not apply where the regular wage already covers minimum wage for all hours worked. Check: monthly gross ÷ (hours paid in the month) ≥ minimum wage, with the account rules for the excess.
- **Minimum wage**: **€13.90/h from 1.1.2026**, €14.60 from 1.1.2027 (Mindestlohnanpassungsverordnung, cabinet 29.10.2025). https://www.bundesregierung.de/breg-de/bundesregierung/bundeskanzleramt/mindestlohn-steigt-2391010
- **Minijob limit** is linked to minimum wage: `Mindestlohn × 130 / 3`, rounded up to full euros. **€603/month in 2026** (about 43.4 h at €13.90), €633 expected for 2027 **[verify]**. Occasional overrun allowed in at most 2 months a year, up to double the limit in that month. **Midijob (Übergangsbereich)** €603.01–2,000/month (2026). https://www.minijob-zentrale.de/ · https://www.haufe.de/personal/entgelt/minijob-grenze_78_479516.html
- **§17 MiLoG record duty**: for Minijobbers (except private households) and for the sectors in §2a SchwarzArbG: construction, hospitality, passenger transport, freight/logistics, scaffolding, building cleaning, meat, forestry, trade fairs, newspaper delivery, parcel services. Record start, end and duration **by the end of the 7th calendar day** after the day of work and keep for **2 years**. MiLoDokV exemptions: regular monthly gross over €4,176, or over €2,784 if paid for the last 12 months; close family members of the employer. Fines up to €30,000. Minijob check: hours × hourly rate ≤ limit, otherwise warning (status change to social insurance).
- **Overtime pay**: no statutory right. §612 BGB covers expected remuneration; clauses that cover "all overtime" with the salary are void without a clear limit (BAG 22.2.2012 5 AZR 765/10). The employee carries the burden to prove overtime and that the employer ordered or tolerated it, even after the 2022 recording ruling (BAG 4.5.2022 5 AZR 359/21). A complete record therefore supports the employee's claim, and the export must show ordered or approved overtime. **Part-time discrimination**: premiums that start only above full-time hours disadvantage part-timers (BAG 5.12.2024 8 AZR 370/20; EuGH 29.7.2024 C-184/22). The threshold must be pro-rated, so the threshold rule needs a pro-rata option.
- **Langzeitkonten / Wertguthaben (§7b–§7f SGB IV)**: https://www.gesetze-im-internet.de/sgb_4/__7b.html
  - written agreement; purpose is a release from work (care, Elternzeit, sabbatical, early retirement, training), not flexibility of daily or weekly time;
  - kept in **money** (§7d), so hours are converted at gross;
  - insolvency protection (§7e) once the balance exceeds the monthly Bezugsgröße **[verify 2026 value]**;
  - portability on change of job and transfer to the Deutsche Rentenversicherung (§7f);
  - accrual and use are payroll events, so they must be kept separate from the Gleitzeit account.

---

## 6. Elternzeit, Pflegezeit, Kurzarbeit, Mutterschutz

- **Elternzeit (BEEG §15–§18)**, https://www.gesetze-im-internet.de/beeg/:
  - up to 3 years per child until the 3rd birthday; up to 24 months may be taken between the 3rd and 8th birthday;
  - notice 7 weeks before (under 3) or 13 weeks (3–8);
  - part-time during Elternzeit up to **32 h/week** (monthly average); right to it in companies with over 15 employees (over 25 for Familienpflegezeit);
  - leave reduction §17 (see §2);
  - dismissal protection from notice, at most 8 weeks before start (§18).
  - Software: absence period "Elternzeit" (target 0 or part-time model), with the reduction of leave entitlement as an action that needs a declaration.
- **Pflege (PflegeZG/FPfZG)**:
  - short-term absence up to **10 working days per year per person in need of care** (Pflegeunterstützungsgeld from the care insurer, per year since 2024);
  - Pflegezeit full or partial up to 6 months (employers over 15 staff);
  - Familienpflegezeit up to 24 months with at least 15 h/week (employers over 25);
  - total at most 24 months;
  - end-of-life care up to 3 months.
- **Kurzarbeit (§§95 ff. SGB III)**: per employee and day record the **target hours (Soll), actual hours (Ist) and lost hours (Ausfall)**, plus reasons for absence (leave, sickness, holiday); time deficits on the Gleitzeit account count first. The Federal Employment Agency asks for working-time records in its **final review (Abschlussprüfung)**, up to about 7 months after the end. Keep the records until the review is done and the decision is final (the BA asks for at least 5 years in practice **[verify]**). Export: hours per employee and month as "Ausfallstunden Kug" (in DATEV with its own Lohnart or Kurzarbeit fields).
- **Mutterschutz**: limits in §1. Absence types "Beschäftigungsverbot" (employer pays Mutterschutzlohn, reimbursed via U2) and "Schutzfrist" (Mutterschaftsgeld plus employer top-up). Both count as worked days for leave.

---

## 7. Data protection of time records

- **Legal basis**: Art. 6 Abs. 1 lit. c DSGVO (legal duty: ArbSchG/ArbZG/MiLoG; recording itself needs no consent) and lit. b (pay). §26 BDSG Abs. 1 Satz 1 is considered not usable as a stand-alone basis since EuGH 30.3.2023 C-34/21. A **works agreement** (Art. 88 DSGVO) can specify the processing. Introducing or changing the system is subject to co-determination under §87 Abs. 1 Nr. 6 BetrVG (technical device suitable for monitoring), and the BAG 2022 ruling left only the "how" open to it.
- **Who sees what** (role model, settings):
  - the employee sees all own data;
  - the line manager sees team times, balances and absence *types* as far as needed;
  - for sickness, the manager sees only "absent / sick", never diagnoses (the eAU contains none anyway);
  - HR/payroll sees everything needed for payroll;
  - colleagues see only availability (absent / present), not the reason;
  - the works council gets aggregated or anonymised data and individual data where needed for its tasks (§80 Abs. 2 BetrVG, e.g. a list of overtime);
  - health data (sickness, Wiedereingliederung, BEM, pregnancy) are Art. 9 special categories, with restricted access and logging.
- **Art. 15 access**: on request, within 1 month (extendable by 2), all stored data on the person plus a **copy** (Art. 15 Abs. 3) in a common electronic format, free of charge. Include log and audit data about the person. Software: an "export my data" function per person (CSV/PDF plus JSON).
- **Retention and deletion** (Art. 5 Abs. 1 lit. e, Art. 17):
  - ArbZG §16 and MiLoG §17: 2 years;
  - time data as a basis of payroll (Lohnkonto, §41 EStG/§4 LStDV): until the end of the 6th calendar year after the last entry;
  - since the 4th Bürokratieentlastungsgesetz, Buchungsbelege under §147 AO and §257 HGB are kept **8 years** (from 1.1.2025), books 10;
  - Kurzarbeit: until the BA review is final;
  - legal disputes: until the end of the dispute.
  - Software: per data category a retention period (setting), then deletion or anonymisation with a log. Leave notices (Mitwirkung) must be kept as long as leave claims can exist: 3-year limitation from the year end after the notice.
- **GoBD** (when time data feed bookkeeping): unchangeable records, logged changes with old value, who and when, machine-readable export.

---

## 8. DATEV and HR export formats

**DATEV LODAS, ASCII import ("Bewegungsdaten")**. Plain-text file with sections:
- `[Allgemein]` (mandatory): `Ziel=LODAS`, `Version_SST=1.0`, `BeraterNr=`, `MandantenNr=`, `Feldtrennzeichen=;`, `Zahlenkomma=,`, `Datumsformat=TT.MM.JJJJ`, `Stringbegrenzer="`, `Kennung=`, optional `StammdatenGueltigAb=`, `BetrieblichePNrVerwenden=Ja`.
- `[Satzbeschreibung]` (mandatory): each line defines a record type, e.g.
  `10;u_lod_bwd_buchung_standard;pnr#bwd;abrechnung_zeitraum#bwd;bs_wert_butab#bwd;bs_nr#bwd;la_eigene#bwd;kostenstelle#bwd;kostentraeger#bwd;bemerkung#bwd;`
- `[Bewegungsdaten]`, data lines in the column order of the record type, e.g. `10;12345;01.01.2024;5,5;1;101;"KST";;"Import Stunden";`.
  - `abrechnung_zeitraum` is always the 1st of the month.
  - `bs_nr` is the processing key: 1 = hours, 2 = amount, 10 = days, 71 = leave days taken (statistical), 72 = sick days (statistical).
  - `la_eigene` is the client's **own Lohnart number**, so the mapping is per client.
  - Mark imported lines with `bemerkung` "IMPORT".
- Optional `[Stammdaten]`, `[Entfernen]`, `[Hinweisdaten]`.
- Absences by day (calendar) go through their own LODAS tables with **Ausfallschlüssel** (absence keys, e.g. U = leave, K = sickness; set per client and partly fixed by DATEV) **[verify table and field names in LODAS_SSH.pdf / DATEV document 1080789, section 6.1; sample file LS_Muster_BWG.txt]**.
- The file can be imported by hand or via the **DATEV Lohnimportdatenservice** (cloud upload from DATEV Marketplace partners). That service only checks the header; full validation happens in LODAS. Test import recommended.
- Example Lohnarten in DATEV docs: 1000 hourly wage, 1100 overtime, 2204 gross payment. In practice each client maps its own.

**DATEV Lohn und Gehalt (LuG)**: same idea (ASCII import of hours/days per Lohnart and absences with absence keys), but its own interface description and different key tables. LuG is mostly used in companies' own payroll, LODAS mostly at tax advisors. Settings: target system (LODAS/LuG), BeraterNr, MandantenNr, mapping table *time type → Lohnart + processing key*, mapping *absence type → Ausfallschlüssel*, with the Personalnummer matched to DATEV.

Typical mapping that a pack provides (example, per client):
- regular hours;
- overtime 25/50 %;
- night premium hours (§3b);
- Sunday and holiday hours;
- standby;
- leave days (key 71 statistical, plus absence key);
- sick days with and without pay continuation (key 72);
- Kinderkrank;
- Kurzarbeit lost hours;
- unpaid leave;
- Wiedereingliederung.

**Personio**: API v1/v2 *attendances* (start, end, break per day and project) and *time-offs/absences* (type, half days, status), plus absence-period types. Personio has its own DATEV export (LODAS/LuG) and its own payroll. If Personio is the HR master, alfa_os should push attendances there and pull absences, not export to DATEV a second time. **Clockodo** has its own DATEV-LODAS export and absence API. **Clockify** has time entries and time-off via API, but no DATEV export.

Sources: https://developer.datev.de/datev/platform/en/schnittstellenvorgaben/ascii · https://docs.lobstersoftware.com/docs/en/datev-lodas-iu · https://www.datev-community.de/t5/Personalwirtschaft/ASCII-Bewegungsdaten-aus-Drittanbieter-Software-nach-LODAS/m-p/408631 · https://www.datev-community.de/t5/Personalwirtschaft/Daten-Import-Lodas/m-p/38070 · https://www.datev.de/content/dam/markenassets/marktplatz/schnittstellen-prozessgrafiken/Prozessgrafik_Lohnimportdatenservice.pdf · https://developer.personio.de/

---

## 9. Austria and Switzerland (for a swapped pack)

**Austria, AZG / ARG / UrlG** (https://www.ris.bka.gv.at):
- Normal working time 8 h/day, 40 h/week (§3 AZG).
- Maximum **12 h/day, 60 h/week** with overtime (§9), averaging **48 h over 17 weeks**.
- Break **30 min after more than 6 h** (§11).
- Daily rest **11 h** (§12), with reductions in hospitality and others.
- Weekend rest **36 h** from Saturday 13:00 at the latest (ARG §3); weekly rest replacement.
- Night work (22–5) rules from the NSchG and collective agreements.
- **Record duty §26 AZG**: start, end and breaks per employee. Simplified records for fixed schedules, and for home work duration only. Fines per employee per offence.
- Leave (UrlG §2): **30 Werktage / 25 working days** a year, **36/30 after 25 years** of service. Accrual per year of service (not calendar year by default); carry-over and expiry **2 years** after the end of the leave year (§4 Abs. 5). Leave during sickness: interrupted after 3 days of sickness (§5).
- Overtime premium 50 % (§10 AZG). Tax: tax-free overtime premiums **2026: for the first 15 overtime hours per month up to €170**; from 2027 back to 10 hours / €120 (§68 Abs. 2 EStG-AT).
- 13 national holidays (Feiertagsruhegesetz). 24.12. is not a holiday.

**Switzerland, ArG / ArGV 1 / OR** (https://www.fedlex.admin.ch):
- Maximum weekly time **45 h** (industry, office, technical, retail in large companies) or **50 h** (others) (Art. 9 ArG).
- **Überzeit** (beyond the legal maximum, not beyond the contract): max 2 h/day; **170 h/year (45 h group) or 140 h/year (50 h group)** (Art. 12). Premium 25 % or time off (Art. 13).
- Breaks (Art. 15): **15 min over 5.5 h, 30 min over 7 h, 60 min over 9 h**.
- Daily rest **11 h** (Art. 15a, once a week down to 8 h if averaged over 2 weeks).
- Day and evening work 6–23 h; **night 23–6 h** needs a permit (Art. 16–17).
- Sunday Saturday 23:00 to Sunday 23:00 (Art. 18), with permits.
- **Records Art. 46 ArG + Art. 73 ArGV 1**: daily and weekly hours incl. compensation and overtime, breaks of 30 min and more, kept **5 years**.
- **Art. 73a** waiver of recording: gross income over CHF 120,000 plus large autonomy, only with a collective agreement.
- **Art. 73b** simplified recording (daily duration only) with a staff agreement or substantial autonomy.
- Leave (Art. 329a OR): **4 weeks**, 5 weeks under age 20. Leave claims expire after 5 years (Art. 128 OR).
- Holidays are cantonal; only 1 August is federal. Sick pay depends on the canton (Bern/Basel/Zurich scales) or on daily-allowance insurance.

---

## 10. Rule table

Severity: **Hinweis** = information or a heads-up, **Warnung** = risk or approaching a limit, **Verstoß** = a legal limit is broken. "Pack" = domain or country knowledge that can be swapped; "Settings" = company or person setting. All numbers below are default values from a pack.

| ID | Source | Check (what the software computes) | Severity | Configurable |
|---|---|---|---|---|
| DE.AZ.01 | §3 S.1 ArbZG | Working time per Werktag (without breaks, all employers summed if known) > 8 h | Hinweis | Pack (limit), Settings (person under ArbZG yes/no) |
| DE.AZ.02 | §3 S.1 ArbZG | Working time per day > 10 h | Verstoß | Pack; tariff override §7 Settings |
| DE.AZ.03 | §3 S.2 ArbZG | Average per Werktag over 6 calendar months / 24 weeks > 8 h (leave, sickness, holidays as 0 h, not as compensation days) | Warnung → Verstoß at end of period | Settings: window type and start |
| DE.AZ.04 | Draft §3 (2026), EU 2003/88 Art. 6 | With tariff weekly model: average week over reference period > 48 h | Verstoß | Pack switch "weekly maximum", Settings: tariff reference |
| DE.AZ.05 | §4 ArbZG | Work > 6 h with break < 30 min, or > 9 h with < 45 min (segments < 15 min do not count) | Verstoß | Pack |
| DE.AZ.06 | §4 S.3 ArbZG | Work block > 6 h without a break ≥ 15 min | Verstoß | Pack |
| DE.AZ.07 | §5 Abs. 1 ArbZG | Gap between end and next start < 11 h | Verstoß | Pack; sector exception Settings |
| DE.AZ.08 | §5 Abs. 2 ArbZG | With sector exception: rest ≥ 10 h but < 11 h and no compensation rest ≥ 12 h within 1 month / 4 weeks | Warnung → Verstoß | Settings (sector) |
| DE.AZ.09 | §2 Abs. 3–5, §6 ArbZG | Classify night work (> 2 h between 23–6, bakeries 22–5) and night worker (≥ 48 nights/year or rotating shift) | Hinweis | Pack (window), Settings (bakery) |
| DE.AZ.10 | §6 Abs. 2 ArbZG | Night worker: > 8 h and average over 1 month / 4 weeks > 8 h; > 10 h | Verstoß | Pack |
| DE.AZ.11 | §6 Abs. 3 ArbZG | Night worker: health check due (3 years, 1 year from age 50) | Hinweis | Pack |
| DE.AZ.12 | §9 ArbZG | Work on Sunday or a holiday at the work location without exception flag | Verstoß | Settings (§10 sector, permit) |
| DE.AZ.13 | §11 Abs. 1 ArbZG | Fewer than 15 work-free Sundays per calendar year (projection) | Warnung → Verstoß | Pack; tariff §12 Settings |
| DE.AZ.14 | §11 Abs. 3 ArbZG | Sunday work without an Ersatzruhetag within 2 weeks; holiday on a weekday without one within 8 weeks | Verstoß | Pack |
| DE.AZ.15 | §11 Abs. 4 ArbZG | Ersatzruhetag/Sunday rest not linked to an 11 h rest | Warnung | Pack |
| DE.AZ.16 | §7 Abs. 7, §16 Abs. 2 ArbZG | > 10 h on tariff opt-out without written consent on file; consent list complete | Verstoß | Settings |
| DE.AZ.17 | BAG 1 ABR 22/21; draft §16 Abs. 2 | Day with work but missing start, end or duration; entry made after the day of work (same-day rule) | Warnung (Verstoß once law applies) | Settings: deadline 0 days / 7 days; transition date by company size |
| DE.AZ.18 | Draft §16 Abs. 4 | Trust-based time: violation report still produced and sent to the responsible person | Hinweis | Settings (recipient) |
| DE.AZ.19 | §16 ArbZG, §17 MiLoG | Retention: records kept ≥ 2 years; deletion only after the longest applicable period | Verstoß if deleted early | Settings per category |
| DE.JU.01 | §8, §11, §13, §14 JArbSchG | Under 18: > 8 h (8.5 h) day, > 40 h week; break 30/60 min; rest < 12 h; work 20–6 h | Verstoß | Pack; person birth date |
| DE.JU.02 | §15–17 JArbSchG | Under 18: > 5 days/week, Saturday/Sunday work outside exceptions | Verstoß | Pack, Settings (sector) |
| DE.MU.01 | §4 MuSchG | Pregnant/nursing: > 8.5 h/day or > 90 h double week (under 18: 8/80); above contractual monthly average | Verstoß | Pack; status from HR |
| DE.MU.02 | §5–6 MuSchG | Pregnant/nursing: work 20–6 h, Sunday/holiday without consent and Ersatzruhetag | Verstoß | Pack |
| DE.MU.03 | §3 MuSchG | Work within Schutzfrist (6 weeks before / 8 or 12 weeks after; miscarriage periods) | Verstoß | Pack |
| DE.UR.01 | §3 BUrlG, §208 SGB IX, §19 JArbSchG | Entitlement ≥ 24 × days/week ÷ 6 (+5 severe disability, youth values); recompute per period on part-time change | Verstoß if below | Pack; contract extra leave Settings |
| DE.UR.02 | §4–5 BUrlG | Waiting period 6 months; Teilurlaub 1/12 per full month; rounding ≥ 0.5 up | Hinweis | Pack |
| DE.UR.03 | §7 Abs. 3 BUrlG, BAG 9 AZR 423/16 | Residual leave at Q4: notice to employee sent and stored (date, days, deadline, consequence)? Without it no expiry | Warnung (missing notice) | Settings (date of notice, carry-over date 31.3. or contract) |
| DE.UR.04 | BAG 9 AZR 266/20, 9 AZR 245/19 | Long-term sick: expiry 15 months after leave year only with notice; limitation 3 years from year end after notice | Hinweis | Pack |
| DE.UR.05 | §9 BUrlG | Sick days with certificate during leave are credited back | Verstoß if not | Pack |
| DE.UR.06 | §17 BEEG | Reduction 1/12 per full month of Elternzeit only after declaration | Hinweis | Settings |
| DE.UR.07 | Bildungsurlaubsgesetze | Bildungsurlaub days per Land and period, company-size limit | Hinweis | Pack (Land table) |
| DE.KR.01 | §3 EFZG | Days per sickness case > 42 calendar days, pay continuation ends; waiting period 4 weeks | Hinweis to payroll | Pack |
| DE.KR.02 | §5 EFZG, §109 SGB IV | Sickness > 3 days (or from day 1 per setting) without eAU retrieved/paper | Warnung | Settings (from day n) |
| DE.KR.03 | §45 SGB V | Kinderkrank days per child, parent and year > limit (2026: 15/30, max 35/70; 2027 back to 10/20) | Hinweis | Pack by year |
| DE.KR.04 | §167 SGB IX | Incapacity > 6 weeks within rolling 12 months, offer BEM | Hinweis to HR | Pack |
| DE.KR.05 | §74 SGB V | Wiedereingliederung hours ≠ step plan; counted as work | Warnung | Pack |
| DE.FT.01 | Land holiday laws | Holiday from the work location's Land/community (incl. Augsburg 8.8., Fronleichnam SN/TH, Mariä Himmelfahrt BY communities) | Hinweis | Pack (holiday table as data) |
| DE.FT.02 | Contract/tariff | Heiligabend/Silvester target reduction 0/50/100 %, leave debit | Hinweis | Settings |
| DE.KO.01 | BV §87 BetrVG | Gleitzeit balance beyond traffic-light / limits; core-time breach | Hinweis / Warnung | Settings |
| DE.KO.02 | BV, §2 Abs. 2 MiLoG | Kappung: forfeited hours logged and not below the minimum-wage floor | Verstoß if minimum wage undercut | Settings |
| DE.KO.03 | §2 Abs. 2 MiLoG | Account plus > 50 % of contractual monthly hours; hours older than 12 months after month of accrual not settled | Verstoß | Pack |
| DE.KO.04 | BAG 8 AZR 370/20 | Overtime premium threshold not pro-rated for part-time | Warnung | Settings |
| DE.ML.01 | §1 MiLoG, MiLoV | Effective hourly wage (pay ÷ hours of the month) < minimum wage (2026 €13.90, 2027 €14.60) | Verstoß | Pack by date |
| DE.ML.02 | §17 MiLoG, §2a SchwarzArbG | Minijob / §2a sector: entry later than 7 days after work; retention 2 years; MiLoDokV exemption check | Verstoß | Pack, Settings (sector) |
| DE.ML.03 | §8 SGB IV | Minijob: earnings > €603 (2026) per month; > 2 overruns per year | Warnung | Pack by year |
| DE.ML.04 | §20 Abs. 2 SGB IV | Midijob band €603.01–2,000 (2026) reached / left | Hinweis to payroll | Pack by year |
| DE.LZ.01 | §7b–7e SGB IV | Wertguthaben kept separate, in money; insolvency protection required above threshold | Warnung | Pack |
| DE.EZ.01 | §15 BEEG | Part-time in Elternzeit > 32 h/week (monthly average) | Verstoß | Pack |
| DE.PF.01 | §2 PflegeZG | Short-term care absence > 10 working days per person in need of care and year | Hinweis | Pack |
| DE.KU.01 | §§95 ff. SGB III | Kurzarbeit: Soll, Ist, Ausfall per day complete; balances used first; records kept until BA final review | Warnung | Settings (period) |
| DE.DS.01 | Art. 5, 9, 25 DSGVO | Role visibility: reason of absence and health data visible only to HR; team sees "absent" | Verstoß if wider | Settings (roles), BV |
| DE.DS.02 | Art. 15 DSGVO | Access request: full export per person (incl. audit log) within 1 month | Warnung on deadline | Pack |
| DE.DS.03 | Art. 17 DSGVO, §147 AO | Deletion/anonymisation after the category's period (2 / 6 / 8 years, open disputes) | Hinweis | Settings per category |
| DE.GO.01 | GoBD | Changes to recorded times logged (old value, who, when), no silent overwrite | Verstoß | none (mechanism) |
| DE.EX.01 | DATEV LODAS/LuG | Every time/absence type has a Lohnart/processing key or Ausfallschlüssel; Personalnummer mapped; period = 1st of month | Warnung (export blocked per line) | Settings (mapping per client) |
| AT.AZ.01 | §9, §11, §12 AZG; §3 ARG | > 12 h/day, > 60 h/week, average > 48 h over 17 weeks; break 30 min > 6 h; rest < 11 h; weekend rest < 36 h | Verstoß | Pack AT |
| AT.AZ.02 | §26 AZG | Start, end, breaks recorded per day | Verstoß | Pack AT |
| AT.UR.01 | §2, §4 UrlG | 25/30 working days (by years of service); expiry 2 years after leave year | Hinweis | Pack AT |
| CH.AZ.01 | Art. 9, 12, 15, 15a ArG | Week > 45/50 h (Überzeit), > 2 h/day or > 170/140 h/year; breaks 15/30/60; rest < 11 h; night 23–6 without permit | Verstoß | Pack CH (group 45/50) |
| CH.AZ.02 | Art. 46 ArG, Art. 73–73b ArGV 1 | Records complete (or simplified / waived per agreement); retention 5 years | Verstoß | Pack CH, Settings (73a/73b) |
| CH.UR.01 | Art. 329a OR | ≥ 4 weeks (5 under 20) | Verstoß if below | Pack CH |

**Notes for the build**
- Every rule carries id, source, valid-from and valid-to dates. Values come from the pack by date (minimum wage, Minijob limit and Kinderkrank days change every year; the ArbZG reform may switch DE.AZ.04 and DE.AZ.17).
- Classification by person: ArbZG yes/no (leitende Angestellte), age (JArbSchG), Mutterschutz status, night worker, Minijob/§2a sector, work location (holidays), tariff or works agreement.
- The software flags and logs. It does not block entries: what happened stays recorded as it happened, with origin, and the violation shows next to it.
