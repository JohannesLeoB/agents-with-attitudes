# 08 Bauzeitenplan und Baustellenführung: Mechanik für ein Studio, das Gewerke koordiniert

Recherche vom 27.11.2026. Erster Nutzer: ein Innenarchitektur-Studio (hochwertige Küchen, Bäder, Möbel), das Tischler und andere Gewerke auf Kundenbaustellen in Deutschland koordiniert.

**Wie belastbar die Quellen sind:** Die Gesetzestexte (VOB/B 2016 §§ 5, 6, 12, 13, 15; BGB § 640) wurden im Wortlaut gelesen. Werkzeug-Angaben stammen meist von Herstellerseiten, Vergleichsportalen und Bewertungen, sind also Marketing und nicht nachgeprüft. Wo eine Funktion nicht belegt ist, steht hier „nicht belegt“, auch wenn es sie geben mag. Einen Anbieter namens „das-handwerker-tool“ hat die Recherche nicht gefunden (die Domain das-handwerker-tool.de löst nicht auf). Allgemeinwissen, das nicht aus einer Quelle dieser Recherche stammt, ist als *(Hintergrund)* markiert.

---

## 1. Der Bauzeitenplan

### 1.1 Formen

| Form | Was sie zeigt | Wann |
|---|---|---|
| **Balkenplan / Gantt** | Vorgänge stehen untereinander, ihre Dauer als Balken auf der Zeitachse (Raster: Tag, Woche, Monat, Quartal). Dazu kommen Meilensteine und Verknüpfungen. | Die häufigste Form, vor allem im Hochbau. Überschneidungen von Terminen sind leicht zu sehen. |
| **Liniendiagramm / Weg-Zeit- oder Volumen-Zeit-Diagramm** (Line of Balance) | Jedes Gewerk ist eine Linie über Ort (Station, Geschoss, Raum) und Zeit. Die Steigung ist das Tempo, ein Knick ist eine Unterbrechung, sich kreuzende Linien sind Konflikte. | Linienbaustellen (Tiefbau, Straße), Hochhäuser, alles, was wiederholt in eine Richtung läuft. |
| **Netzplan** (Vorgangsknoten-Netzplan, CPM) | Abhängigkeiten als Graph; daraus folgen der früheste und späteste Beginn, die Puffer und der **kritische Weg**. | Komplexe Abläufe; eher für den internen Gebrauch. |
| **Taktplan** | Räume oder Abschnitte (Taktbereiche) mal feste Taktzeit; die Gewerke ziehen als „Taktzug“ von Bereich zu Bereich. | Bei Wiederholung (Wohnungen, Hotelzimmer, Bäder in Serie). |
| **Terminliste** | Eine Tabelle der Vorgänge mit Beginn und Ende. | Als Auszug für ein einzelnes Gewerk. |

Baunetz Wissen empfiehlt, jedem Empfänger nur seinen Auszug zu geben: der Estrichleger bekommt seine Vorgänge und die angrenzenden (Beton, Abdichtung).

Quellen: [Baunetz Wissen, Darstellungsarten der Terminplanung](https://www.baunetzwissen.de/controlling-und-management/fachwissen/kommunikation/darstellungsarten-der-terminplanung-8602072) · [bauprofessor: Bauzeitenplan als Balkendiagramm](https://www.bauprofessor.de/bauzeitenplan-als-balkendiagramm/) · [bauprofessor: Bauablaufplanung](https://www.bauprofessor.de/bauablaufplanung/) · [Oracle: 9 Bauzeitplanungstechniken](https://www.oracle.com/de/construction-engineering/construction-scheduling-techniques/) · [HS Augsburg, Skript Terminplanung](https://www2.hs-augsburg.de/pm-bau/Daten/2004%20FHA%20PM%201%20Grundlagen/22Term.pdf) · [EE-Experten: Bauzeitenplan](https://www.ee-experten.com/enerpedia/bauzeitenplan.html)

### 1.2 Bausteine des Datenmodells

- **Vorgang**: Name, Gewerk, Ort (Abschnitt, Geschoss, Raum), Dauer in Arbeitstagen, Beginn und Ende (geplant / Basisplan / Ist), Fortschritt in %, Verantwortlicher (Firma und Person).
- **Anordnungsbeziehungen**: Ende-Anfang (Standard), Anfang-Anfang, Ende-Ende, Anfang-Ende, jeweils mit Zeitabstand (positiv oder negativ). Ein positiver Abstand ist zum Beispiel die Estrichtrocknung. *(Hintergrund; MS Project, P6 und Smartsheet nutzen dieselben vier Typen, bei Smartsheet ist Ende-Anfang voreingestellt: [Smartsheet-Hilfe](https://help.smartsheet.com/articles/765727-enabling-dependencies-using-predecessors))*
- **Pufferzeiten**: Der **Gesamtpuffer** ist die Verschiebung, die den Endtermin nicht ändert. Der **freie Puffer** ist die Verschiebung, die den frühesten Beginn der Nachfolger nicht ändert. Vorgänge ohne Puffer bilden den kritischen Weg. ([bauprofessor: Pufferzeit](https://www.bauprofessor.de/pufferzeit/), [Uni Bremen, Netzpläne II](https://oncourse.uni-bremen.de/pluginfile.php/4643/mod_label/intro/eGS_07-2_Terminplanung%20-%20Terminplanung%20mit%20Netzpl%C3%A4nen%20II.pdf))
- **Meilensteine**: Vorgänge mit der Dauer 0, zum Beispiel Auftrag, Baubeginn, Rohbau fertig, Rohinstallation fertig, Aufmaß Arbeitsplatte, Lieferung, Montage fertig, Abnahme, Ende der Gewährleistung.
- **Kalender**: Arbeitstage, Feiertage je Bundesland, Betriebsurlaub, Ruhezeiten im Mehrfamilienhaus. Die VOB rechnet in **Werktagen** (Montag bis Samstag), Pläne meist in Arbeitstagen. *(Hintergrund)*
- **Basisplan (Baseline)**: ein eingefrorener Stand. Gegen ihn läuft der **Soll-Ist-Vergleich** (Ist-Balken unter Soll-Balken, Abweichung in Tagen). Die **Fortschreibung** ist ein neuer Planstand mit Datum und Grund. OpenProject vergleicht jeden Planstand mit „gestern / letzter Woche / einem bestimmten Datum“, über die API mit `timestamps=` am Endpunkt für Arbeitspakete ([OpenProject Baseline-Vergleich](https://www.openproject.org/de/docs/nutzungshandbuch/arbeitspakete/baseline-vergleich), [API](https://www.openproject.org/de/docs/api/baseline-comparisons/)).

### 1.3 Vertragstermine nach VOB/B § 5

- **Abs. 1**: Die Ausführung ist zu beginnen, angemessen zu fördern und zu vollenden. **Einzelfristen aus einem Bauzeitenplan sind nur dann Vertragsfristen, wenn der Vertrag das ausdrücklich sagt.** Für das Modell heißt das: Jeder Termin braucht die Eigenschaft *vertraglich ja/nein*.
- **Abs. 2**: Ist kein Beginn vereinbart, nennt der Auftraggeber auf Verlangen den voraussichtlichen Beginn. Der Auftragnehmer muss **binnen 12 Werktagen nach Aufforderung** beginnen und den Beginn anzeigen.
- **Abs. 3**: Reichen Arbeitskräfte, Geräte oder Stoffe offensichtlich nicht für die Frist, muss er auf Verlangen unverzüglich Abhilfe schaffen.
- **Abs. 4**: Bei Verzug kann der Auftraggeber Schadensersatz nach § 6 Abs. 6 verlangen oder eine Frist setzen und danach kündigen (§ 8 Abs. 3).

Quelle: [VOB/B 2016 § 5](https://lxgesetze.de/vob-b-2016/5)

### 1.4 Behinderung und Bauzeitverlängerung nach VOB/B § 6

- **Abs. 1, Behinderungsanzeige**: **unverzüglich und schriftlich**. Fehlt sie, zählt die Behinderung nur, wenn Tatsache und Wirkung dem Auftraggeber **offenkundig** bekannt waren.
- **Abs. 2, Gründe für eine Verlängerung**: ein Umstand aus dem Risikobereich des Auftraggebers (zum Beispiel fehlende Vorleistung eines anderen Gewerks oder fehlende Pläne), Streik oder Aussperrung, höhere Gewalt. **Witterung, mit der bei Angebotsabgabe zu rechnen war, zählt nicht.**
- **Abs. 3**: Der Auftragnehmer muss alles Zumutbare tun, um weiterzuarbeiten, und nach dem Ende der Behinderung sofort wieder anfangen und das anzeigen.
- **Abs. 4, Berechnung**: Dauer der Behinderung + Zuschlag für das Wiederanlaufen + Zuschlag für die Verschiebung in eine ungünstigere Jahreszeit. Ein Rechenbeispiel: 20 Arbeitstage Behinderung + 5 Wiederanlauf + 15 Jahreszeit = 40 Arbeitstage ([bauprofessor Musterbrief](https://www.bauprofessor.de/musterbrief/berechnung-fristverlaengerung-fuer-bauausfuehrung/)).
- **Abs. 6**: Schadensersatz, wenn die andere Seite die Behinderung zu vertreten hat (entgangener Gewinn nur bei Vorsatz oder grober Fahrlässigkeit). Die Entschädigung nach § 642 BGB bleibt bestehen, wenn angezeigt wurde oder die Behinderung offenkundig war.
- **Abs. 7**: Dauert eine Unterbrechung **länger als 3 Monate**, darf jede Seite schriftlich kündigen.

Für das Modell: Eine Behinderung ist ein eigenes Objekt (Beginn, Ende, Ursache, Sphäre, betroffene Vorgänge, Anzeige gesendet am, Zugang, Belege wie Fotos und Wetter), das die Fortschreibung des Plans auslöst.

Quellen: [VOB/B 2016 § 6](https://lxgesetze.de/vob-b-2016/6) · [FORUM Verlag: Behinderungsanzeige, Muster](https://forum-verlag.com/fachwissen/bau-und-gebaeudemanagement/behinderungsanzeige/) · [bauprofessor: Behinderung](https://www.bauprofessor.de/bauausfuehrung-behinderung/) · [bauprofessor: Behinderungsfolgen](https://www.bauprofessor.de/behinderungsfolgen/) · [advocado: Bauzeitverlängerung](https://www.advocado.de/index.php/ratgeber/bau-und-architektenrecht/bauphase/die-bauzeitverlaengerung-und-ihre-folgen.html) · [Leuphana-Masterarbeit zu Fristverlängerungen](https://pubdata.leuphana.de/bitstream/20.500.14123/909/1/Masterarbeit_KSpang_Fristverlaengerungen_Bauablaufstoerungen_170928.pdf)

---

## 2. Taktplanung und Lean Construction

### 2.1 Last Planner System (LPS)

Zum LPS gehören: **Rahmenterminplan (master planning)**, **Phasenplanung** (gemeinsam, rückwärts vom Meilenstein, „Pull Planning“), **Vorschauplanung / Lookahead** (etwa 3 bis 6 Wochen; Hindernisse werden geklärt: Material, Information, Vorleistung, Platz, Gerät), **Wochenplanung (commitment planning)**, in der die Poliere zusagen, was sie *sicher* schaffen, und **Lernen**. Der Grundgedanke ist „verlässlich zusagen“: zugesagt wird nur, was getan werden *soll* und getan werden *kann* (Should/Can/Will/Did). Vorschauplanung und Wochenplanung werden in wöchentlichen Runden fortgeschrieben und zeigen die Aufgaben wochengenau ([BTU-Masterarbeit, Plakat](https://www-docs.b-tu.de/fg-baubetrieb/public/Abschlussarbeiten/Masterarbeiten/20240709%20MA%20Plakat%20L%C3%B6prik%20Tabea.pdf)).

- **PPC (Percent Plan Complete)**: Erledigte zugesagte Aufgaben geteilt durch alle zugesagten Aufgaben der Woche, in %. Dazu gehören **Abweichungsgründe** aus einer festen Liste, die für die Ursachensuche ausgewertet werden. *(Definition als Hintergrund. Die Quellen nennen PPC als Kennzahl, die gelesenen Auszüge definieren sie nicht wörtlich.)*
- Taktplanung gehört in die Phasenplanung des LPS. Takt und LPS zusammen haben in Wohnbauprojekten die Ergebnisse verbessert ([Power et al. 2024, Construction Economics and Building](https://epress.lib.uts.edu.au/journals/index.php/AJCEB/article/download/8846/8474?inline=1)).

Quellen: [P2SL Berkeley: Last Planner System](https://p2sl.berkeley.edu/initiatives-2/last-planner-system-lps) · [LCI Last Planner Workbook](https://leanconstruction.org/wp-content/uploads/2022/08/Last-Planner-System-Workbook.pdf) · [GLCI-Leitfaden „Lean Construction Begriffe und Methoden“](https://lieferanten.deutschebahn.com/resource/blob/13128844/b40354d0d1e7f75946ce0dac16b9bc11/Leitfaden-Lean-Construction-Begriffe-und-Methoden-German-Lean-Construction-Institute-GLCI-e-V-Stand-01-10-2019--data.pdf) · [TU Wien, Proetsch 2019](https://repositum.tuwien.at/bitstream/20.500.12708/10477/2/Proetsch%20Markus%20-%202019%20-%20Zukunftsfragen%20des%20Baubetriebs%20-%20Lean%20Construction.pdf) · [Oracle: Lean Construction](https://www.oracle.com/de/construction-engineering/lean-construction-scheduling/)

### 2.2 Takt

- **Taktbereich**: ein Raum oder eine Zone mit ungefähr gleichem Arbeitsinhalt. **Taktzeit**: feste Verweildauer jedes Gewerks im Bereich. **Taktzug**: die Reihenfolge der Gewerke. **Taktsteuerung**: tägliche oder wöchentliche Abstimmung an der Takttafel. *(Begriffe nach GLCI; der Wortlaut ist Hintergrund, weil das GLCI-PDF nicht maschinenlesbar war.)*
- Für ein Studio mit Einzelprojekten gibt es kaum klassischen Takt. Die Logik passt aber für **Raum für Raum** (Bad 1, Bad 2, Küche, Ankleide) und für Serien (Hotelbäder, Wohnungen eines Bauträgers).

### 2.3 Sablono und Capmo

- **Sablono** (Berlin, gegründet 2013): eine Lean-Plattform. Aus dem Basisplan wird ein Produktionsplan mit Rollen, Abhängigkeiten, Haltepunkten (Hold Points) und Dauern; nach Herstellerangabe für mehr als 100.000 Aktivitäten. **Bauabläufe als Vorlagen je Bauteiltyp** (Gewerke, Dauern, Qualitätsprüfungen, Freigaben). Lookahead aus Fortschrittsdaten, Soll-Ist-Dashboard, ein kommerzieller Lookahead (Kostenprognose aus dem Plan). Die Mobil-App „Inspect“ meldet Fortschritt und aktualisiert Plan und Dashboards. Takt, Linienplan, PPC und Import aus P6 oder MS Project stehen nicht auf der Produktseite. ([Sablono Plan](https://www.sablono.com/product/plan?hsLang=de), [Roland Berger Interview](https://www.rolandberger.com/de/Blog/Interview-with-Sablono-GmbH.html), [Capterra](https://www.capterra.com.de/software/186436/sablono))
- **Capmo**: siehe 3.

---

## 3. Werkzeuge

Abkürzungen: **Plan** = Terminplanung, **Gew** = Gewerkekoordination, **Foto** = Fotodokumentation, **Mangel** = Mängelmanagement, **BTB** = Bautagebuch, **Abn** = Abnahmeprotokoll, **Zeit** = Zeiterfassung, **Regie** = Regiebericht/Stundenzettel mit Kundenunterschrift.

### Baumanagement (DACH)

**Capmo** (München, für DACH)
- Plan: Bauzeitenplan mit Abhängigkeiten, parallelen und seriellen Aufgaben. Nach Herstellerangabe **nur in der Web-Version**, nicht mobil. Nutzer nennen ihn „eher schwerfällig“.
- Mangel: Foto mit der Handykamera, **im Plan verortet**, Kommentar, Weitergabe an das Gewerk oder den Nachunternehmer direkt bei der Begehung. Status, Fristen und Zuständige erscheinen im Projektstatusbericht. Mängel-Tickets lassen sich dem Bauzeitenplan zuordnen. Ein Nutzer vermisst den Excel-Export.
- Foto und BTB: Einträge, Fotos und PDF-Berichte. Die App arbeitet vollständig offline und synchronisiert danach. Jour fixe (Protokolle) gibt es nur im Web.
- API: REST unter `https://api.capmo.de/api/v1`, API-Schlüssel im Header, 600 Anfragen pro Minute; Projekte, Zeitpläne, Aufgaben.
- Quellen: [Plattform](https://www.capmo.com/en/loesungen/plattform), [Bautagebuch und Fotos](https://www.capmo.com/en/loesungen/bautagebuch-fotos), [API und Integrationen](https://www.capmo.com/en/loesungen/api-integrationen), [API-Doku](https://capmoapi.readme.io/reference/where-to-start), [baulinks Neuvorstellung](https://www.baulinks.de/bausoftware/2022/0137.php4), [Capterra-Bewertungen](https://www.capterra.com/p/199412/Capmo/reviews/), [GetApp](https://www.getapp.de/software/2058619/capmo)

**PlanRadar** (Wien)
- Mangel: **Tickets auf Plänen oder BIM-Modellen** mit Text, Foto, Video und Audio. Ticket-Formulare sind frei definierbar, so lassen sich auch Bautagebuch, Abnahmen und Checklisten als Formular bauen. Es gibt Layer (Pläne).
- API (nur Pro und Enterprise, Nutzer braucht das Recht „API Access“): `POST /api/v2/{customer_id}/projects/{project_id}/tickets` (mit Formular und Layer), `PUT …/tickets/{uuid}`, Batch-Update, Anhänge über `…/tickets/{uuid}/attachments/{id}`. **Webhooks** für Ticket angelegt oder geändert, Layer angelegt, Nutzer angelegt. Custom Fields, Paginierung, Rate Limit.
- Zeit und Regie: nicht belegt.
- Quellen: [Open API Overview](https://helpcenter-prd.planradar.com/en/open-api-overview/), [Core API Concepts](https://help.planradar.com/hc/en-gb/articles/33438887517853-Core-API-Concepts), [Ticket-Tutorials](https://helpcenter-prd.planradar.com/en/api-tutorials-for-ticket-endpoints/), [Webhooks](https://helpcenter-prd.planradar.com/en/setup-webhooks/), [Heinze](https://www.heinze.de/apps/planradar/16577291/), [E-Book Bauunternehmen](https://planradar-website.s3.amazonaws.com/production/uploads/2025/09/CREAT-2458_Ebook_PR_ConstructionCompanies_DE_0224-compressed.pdf)

**Sablono**: siehe 2.3.

### Handwerkersoftware (Auftrag bis Rechnung, Baustelle als Nebenmodul)

**PlanCraft**
- Plan: eine **Plantafel** für Mitarbeiter und Projekte, ausdrücklich gelobt; ein eigener Bauzeitenplan mit Abhängigkeiten ist nicht belegt.
- BTB: digitales Bautagebuch **mit Signaturfunktion**. Zeit: mobile Zeiterfassung, dazu mobiles Aufmaß. GPS ist nicht belegt.
- Quellen: [softguide](https://www.softguide.de/programm/plancraft), [OMR Reviews](https://omr.com/de/reviews/product/plancraft), [trusted.de](https://trusted.de/plancraft), [Handwerk im Netz CiH 4-5/22](https://www.handwerke.de/pdf/CiH_4-5-22_Soft_Plancraft.pdf)

**Craftnote**
- Digitale Baumappe je Projekt (Ordner, Dateien, Fotos), **Chat je Projekt**, Aufgaben als Checklisten mit Zuständigem und Fälligkeit; die geplante Zeit fließt in die **Plantafel** (Aufträge, Ressourcen, Urlaub, Krankheit, Engpässe).
- Zeit: **digitale Stechuhr** mobil oder am Desktop, mit Tätigkeitsart, Filter nach Projekt, Export für Lohn und Rechnung. GPS gibt es nur als Fahrzeug-Tracking.
- BTB: Tagesbericht mit Fotos, Stunden und Material; PDF-Formulare. Offline-fähig. Schnittstellen zu Branchensoftware; eine öffentliche API ist nicht belegt; Unterschrift nicht belegt.
- Quellen: [craftnote.de](https://craftnote.de), [OMR](https://omr.com/de/reviews/product/craftnote), [KI-Syndikat: 7 Apps im Vergleich](https://www.ki-syndikat.de/baudokumentation-apps-vergleich/), [CiH 4-5/22](https://www.handwerke.de/pdf/CiH_4-5-22_Apps_Craftnote.pdf)

**HERO Software**
- Plantafel / Baustellenplaner für Mitarbeiter, Fahrzeuge, Maschinen und Werkzeug (in höheren Tarifen). Mobile Zeiterfassung synchronisiert in die Projektmappe (eine automatische Pausenabzug-Funktion wird gewünscht). **Kundenunterschrift digital auf Tablet oder Handy vor Ort** (ab dem Starter-Paket). Baustellendokumentation mit dem KI-Zusatz „HERO Report“ und Fotodokumentation. „Stundenzettel / Rapporte“ steht als Funktionsrubrik in einer Vergleichstabelle. Es gibt eine HERO-API-Dokumentation.
- Quellen: [hero-software.de](https://hero-software.de), [softguide](https://www.softguide.de/programm/hero), [handwerksblatt Kurzporträt](https://www.handwerksblatt.de/themen-specials/digitales-handwerk/handwerkersoftware-fuenf-loesungen-im-kurzportraet), [Gründerküche-Test](https://www.gruenderkueche.de/empfehlungen/hero-handwerker-app-test/), [Capterra](https://www.capterra.com/p/238470/Hero-Software/reviews/)

**123erfasst** (Bau-Zeiterfassung)
- Zeit: Buchungen bekommen automatisch **GPS-Koordinaten und Zeitstempel**, offline-fähig; Lohnvorbereitung automatisiert; **über 40 Schnittstellen zu Lohnprogrammen**.
- BTB: Die in der App erfassten Daten (Zeiten, Personal) **fließen automatisch ins Bautagebuch**. Dazu Fotodokumentation und eigene Formulare als Module.
- Regie ist bei 123erfasst nicht belegt. Beim Konkurrenten *time report* werden Regiearbeiten vor Ort markiert und erscheinen im Büro als Regiebericht, mit Export an DATEV und Lohn ([softguide time report](https://www.softguide.de/programm/time-report-die-ueberall-zeiterfassung)).
- Quellen: [softguide](https://www.softguide.de/programm/123erfasst), [Broschüre](https://www.baulinks.de/bkd_file/123erfasst/123erfasst_DigitaleBroschuere_17082020.pdf), [Success Stories](https://www.baulinks.de/bkd_file/123erfasst/123erfasst_Success_Stories_17082020.pdf), [OMR](https://omr.com/de/reviews/product/123erfasst)

**Streit V.1** (Handwerker-ERP mit Apps)
- Digitale **Plantafel / Baustellenplaner** (Termine, Einsätze, Ressourcen); Monteur+-App für mobile Aufträge und Zeiterfassung; **digitaler Stundenzettel / Rapportzettel**.
- **Bautagebuch+-App** (iOS, Android, Windows): Tagesberichte, **Wetter und Zeiten werden automatisch geholt**, Fotos, Kontakte und Baustelleninfos. Mängel: Foto, Zuweisung, Verfolgung bis zur Behebung. Streit schreibt selbst, eigene Terminplan-Software sei für Handwerker meist entbehrlich.
- Quellen: [Baustellenplaner](https://www.streit-software.de/baustellenplaner), [Digitales Bautagebuch](https://www.streit-software.de/digitales-bautagebuch), [Wissen Bautagebuch](https://www.streit-software.de/wissen/bautagebuch), [Stundenzettel](https://www.streit-software.de/digitaler-stundenzettel), [Bauzeitenplan-Software](https://www.streit-software.de/wissen/bauzeitenplan-software)

**das-handwerker-tool**: nicht gefunden, Domain löst nicht auf. Ähnlich gelagert sind meinhandwerker (Lexware-Partner: Abnahmen, Arbeitspläne, Bautagebuch, Rapporte, Kapazitätsplanung, Zeiterfassung), Meisterwerk (Zeiterfassung mit GPS) und Planvo (optionale GPS-Zuordnung). Quellen: [Lexware meinhandwerker](https://www.lexware.de/partner/meinhandwerker-app/), [softguide Meisterwerk](https://www.softguide.de/programm/meisterwerk-app), [softguide Planvo](https://www.softguide.de/programm/planvo)

**Ninox-Vorlagen**: Es gibt **keine** fertige Bau-Gesamtvorlage, sondern Bausteine: Projektplanung (Projekte, Teilprojekte, Aufgaben), Arbeitszeiterfassung (Dashboard, Genehmigungen, Verträge), Angebote und Rechnungen, Geräte im Handwerk. Bau-Lösungen kommen von Partnern (zum Beispiel Acorn mit Bautagebuch und Nachträgen). Das zeigt das Muster „Datenbank plus Vorlagen“ statt eines fertigen Produkts. Quellen: [Projekte](https://ninox.com/en/templates/projects), [Zeiterfassung](https://ninox.com/en/templates/working-time-recording), [Geräte Handwerk](https://ninox.com/en-templates/equipment-craft-industry), [Partner Acorn](https://ninox.com/de/partner/acorn), [Whitepaper Bau](https://ninox.com/es/download-whitepaper-bau)

### Terminplanung „schwer“

- **Asta Powerproject** (Elecosoft): Balkenplan, Abhängigkeiten, Ressourcen, Soll-Ist, Verzögerungs- und Vertragsanalysen. Die **Line-of-Balance-Ansicht (Weg-Zeit)** wird aus dem Balkenplan erzeugt, über Balken- und Vorgangsreferenzen je Ort (Forum, Version 14 und neuer). **4D-Modul**: Vorgänge mit Modellbauteilen verknüpfen, Plan aus dem Modell erzeugen, Soll und Ist simulieren. Quellen: [Elecosoft Planning](https://elecosoft.com/us/planning/construction-planning-software/), [Elecosoft PDF generisch vs. branchenspezifisch](https://elecosoft.com/de/wp-content/uploads/2026/02/Generische_vs_branchenspezifische_Projektplanung.pdf), [Planning Planet Forum](https://planningplanet.com/index.php/comment/87316), [Powerproject 4D Produktblatt](https://eleco.com/nl/wp-content/uploads/2025/01/NL-Powerproject-4D-Product-Sheet.pdf)
- **MS Project / Primavera P6** *(Hintergrund)*: CPM mit vier Beziehungstypen, mehrere Basispläne, Ressourcen, Kalender. P6 für Großprojekte, mehrere Projekte und Nutzer, Austauschformat XER/XML; MS Project mit XML/MPP. Beide sind die Austauschformate, die Bauherren und GU verlangen; Procore importiert und synchronisiert beide ([Procore Schedule](https://www.procore.com/en-ca/project-management/schedule)).
- **Smartsheet**: Vorlage „Construction Schedule with Gantt“; Vorgänger über Zeilennummern in der Spalte *Predecessors* (Standard Ende-Anfang), Basispläne, kritischer Pfad (ab Pro/Business). [Vorlage](https://www.smartsheet.com/solutions/construction-timeline-with-gantt), [Abhängigkeiten](https://help.smartsheet.com/articles/765727-enabling-dependencies-using-predecessors)
- **OpenProject** (Open Source): Gantt mit Abhängigkeiten und Fristen, Baseline-Vergleich gegen frühere Zeitpunkte (Zeiträume über einen Tag nur in der Enterprise-Edition), API v3 mit `timestamps`. [Doku](https://www.openproject.org/docs/user-guide/work-packages/baseline-comparison/)

### International (Baustelle)

- **Procore**: Daily Log (Tagesbericht: Wetter, Arbeitskräfte, Produktivität, Notizen; per API nach Datum filterbar, ohne Datum nur heute), Punch List (Mängel), **Timesheets** für Mitarbeiter aus dem Verzeichnis und Arbeiter aus dem Crews-Tool, mobil und im Web, Übernahme in **T&M Tickets** (Regie). Schedule importiert und synchronisiert MS Project und P6. Die API (OAuth 2.0) deckt RFIs, Submittals, Change Orders, Daily Logs, Timesheets, Punch Items ab. GPS ist nicht belegt. Quellen: [Daily Logs API](https://procore.github.io/documentation/daily-logs), [Timesheets](https://v2.support.procore.com/process-guides/about-project-timesheets), [Daily Log Produkt](https://www.procore.com/quality-safety/daily-log), [Schedule](https://www.procore.com/en-ca/project-management/schedule), [Punch-Items-SDK](https://hexdocs.pm/procore_sdk/Procore.Api.QualitySafetyPunchListPunchItems.html)
- **Fieldwire** (Hilti): Pläne mit Versionen (Sheets), **Aufgaben auf Plänen verortet** (Mängel, Inspektionen, Prüfungen und To-dos sind alle Aufgaben mit Kategorie), Markups als GeoJSON auf Plänen und Anhängen. REST v3.1 mit US- und EU-Host, öffentliche OpenAPI-Spezifikation, Zugang ab dem Business-Tarif. Im UI heißt es „Kategorie“, in der API `team_id`. Quellen: [Developer Docs](https://developers.fieldwire.com/v3/docs), [FAQ](https://developers.fieldwire.com/docs/frequently-asked-questions), [Changelog](https://developers.fieldwire.com/changelog), [apis.io Tasks](https://apis.io/apis/fieldwire/fieldwire-tasks-api/)

### Querschnitt: was die Werkzeuge gemeinsam haben

1. **Plan-Pin-Mangel** (PlanRadar, Capmo, Fieldwire, Procore): Foto, Ort auf dem Plan, Gewerk/Firma, Frist, Status (offen, in Arbeit, erledigt durch Auftragnehmer, geprüft und geschlossen), Kommentare, PDF-Mängelliste je Gewerk.
2. **Tagesbericht aus Daten statt Tipparbeit** (123erfasst: Zeiten fließen ein; Streit: Wetter automatisch; Procore: Abschnitte für Wetter, Personal, Leistung).
3. **Zeit mit Ort** (123erfasst: GPS und Zeitstempel; Craftnote: Stechuhr nach Projekt) und Weitergabe an den Lohn (DATEV und andere).
4. **Unterschrift vor Ort** (HERO, PlanCraft-BTB) für Rapport, Regie und Abnahme.
5. **Schwere Planung bleibt bei Spezialwerkzeugen**; Handwerkersoftware hat nur eine Plantafel (Wer ist wann wo), keinen Netzplan.

---

## 4. Besonderheiten bei Innenausbau, Küche und Bad

### 4.1 Küche: Ablauf

1. **Erstaufmaß** im Rohbau, nur vorläufig. **Nachaufmaß** nach Putz und Estrich, vor der Bestellung. Ungenaues Aufmaß gilt als Hauptursache von Montageproblemen; ein Ratgeber nennt 90 %, ohne Beleg ([clean-invoice Küchenmontage](https://www.clean-invoice.com/kuechenmontage)). Schon Feinputz von etwa 1,2 cm verschiebt Maße ([hausbau-forum](https://www.hausbau-forum.de/posts/650802/)).
2. **Installationsplan** an Elektro und Sanitär: Lage und Höhe von Steckdosen und Geräteanschlüssen, Starkstrom für Kochfeld und Backofen, Wasser und Abwasser, Abluft oder Umluft.
3. **Rohinstallation** Elektro und Sanitär, danach Putz, Estrich, **Fliesen** und Maler. Der Fliesenleger kommt nach der Rohinstallation ([bau.net Küchenplanung, Umsetzung](https://bau.net/text/240914-kuechenplanung-tipps-eigenheim-umsetzung)).
4. **Lieferung** (Termin, Zufahrt, Etage, Lagerplatz, Schutz von Böden).
5. **Montage**: Unterschränke ausrichten, dann Hochschränke und Hängeschränke ([sanier.de](https://www.sanier.de/kueche/kuechenmontage-so-laeuft-es-reibungslos-ab)).
6. **Aufmaß der Stein- oder Keramik-Arbeitsplatte erst auf den ausgerichteten Unterschränken** (Schablone), dann Fertigung, dann eine zweite Montage ([sanier.de Naturstein](https://www.sanier.de/kueche/arbeitsplatten-aus-naturstein), [WKO-Merkblatt Küchenarbeitsplatten](https://www.wko.at/oe/gewerbe-handwerk/bauhilfsgewerbe/steinmetze/merkblatt-kuechenarbeitsplatten.pdf)). Das ergibt eine **zweite Montagephase mit eigener Lieferzeit**. Eine feste Lieferzeit war nicht belegbar; eine einzelne Bewertung nennt 28 Werktage. Die Schablone für die Ausschnitte von Spüle und Kochfeld ist Pflicht ([clean-invoice](https://www.clean-invoice.com/kuechenmontage)). Unterschränke müssen das Gewicht des Steins tragen (Forumsangabe 30–40 kg/m², nicht geprüft).
7. **Anschlüsse**: Sanitär schließt Armatur, Spüle und Geschirrspüler an, Elektro die Geräte. Kochfeld und Backofen mit Starkstrom gehören zur Elektrofachkraft. ([bau.net](https://bau.net/text/240914-kuechenplanung-tipps-eigenheim-umsetzung))
8. **Feinarbeiten**: Sockel, Griffe, Licht, Silikonfuge, Fronten justieren. Danach **Abnahme** und **Restpunkte**.

**Dauer**: Eine Küchenzeile oder eine mittlere Küche ist oft an **einem Tag** montiert, wenn die Anschlüsse vorbereitet sind ([aroundhome](https://www.aroundhome.de/kueche/montage-lieferung/)). Bei einer hochwertigen Studioküche kommen Passstücke, Steinplatte und Geräte dazu, praktisch also mehrere Tage in zwei Phasen *(Hintergrund)*.

### 4.2 Bad: Ablauf

Bauteile in technisch fester Reihenfolge: **Rückbau → Rohinstallation (Vorwand, Leitungen) → Untergrund (Putz, Estrich) → Trocknung → Abdichtung im Nassbereich → Fliesen → Endmontage (Keramik, Armaturen, Glas, Möbel) → Silikon → Abnahme** ([bau.net Badsanierung, Umsetzung](https://bau.net/text/260918-badsanierung-traumbad-umsetzung), [sanier.de](https://www.sanier.de/badezimmer/badezimmer-sanieren-planung-und-ablauf), [haustechnikdialog](https://www.haustechnikdialog.de/News/19867/Welche-Handwerkerleistungen-sind-noetig)).

- **Dauer**: 2–4 Wochen ([clean-invoice](https://www.clean-invoice.com/wissen/allgemein/badezimmer-sanieren)) bzw. 15–30 Tage ([megabad](https://www.megabad.com/magazin/?p=16051)), **dazu die Lieferzeiten** für Fliesen, Armaturen und Duschrinnen von mehreren Wochen ([bau.net](https://bau.net/text/260918-badsanierung-traumbad-umsetzung)). Vorwand und Trockenbau 1–2 Tage.
- **Trocknung von Zementestrich**: Faustregel etwa 1 cm pro Woche, also 3–6 Wochen (Forum, nicht geprüft). Die Belegreife wird gemessen (CM-Messung *(Hintergrund)*). Im Plan ist das ein **Zeitabstand mit Messung als Freigabe**, keine feste Dauer.
- In einer Quelle widerspricht sich die Reihenfolge von Estrich und Abdichtung. Fachlich hängt sie vom System ab (Verbundabdichtung auf dem Estrich unter den Fliesen; Abdichtung unter dem Estrich bei bestimmten Aufbauten). Das ist ein Grund, **Gewerkefolgen als Vorlage aus einem Pack** zu liefern und nicht fest im Code.

### 4.3 Was daraus fürs Studio folgt

- Wiederkehrende **Ablaufvorlagen** (Küche, Bad, Ankleide, Einbaumöbel) mit Gewerken, Dauern, Zeitabständen und Haltepunkten (Aufmaß ok, Belegreife ok, Anschlüsse vorbereitet). Sablono nennt das „building sequences“.
- **Lieferzeiten als Vorgänge** mit Bestelltermin als spätestem Beginn: Bestellung Küche, Geräte, Stein, Fliesen, Armaturen. Rückwärts gerechnet ergibt sich daraus der späteste Bestelltermin.
- **Zwei Aufmaße** als Meilensteine. **Zwei Montagephasen** bei Stein.
- **Gewerk als Firma mit Kontakt**, nicht als Text; Auszug als Terminliste je Firma.

---

## 5. Bilder

- **Foto als Beleg mit Herkunft**: Aufnahmezeit, Ort, Gerät, Autor; Verknüpfung mit Projekt, Raum, Vorgang, Mangel, Plan-Pin, Tagesbericht, Behinderung.
- **EXIF** *(Hintergrund, Referenz [ExifTool EXIF-Tags](https://exiftool.org/TagNames/EXIF.html))*: `DateTimeOriginal` mit `OffsetTimeOriginal` (Zeitzone), `GPSLatitude/Longitude/Altitude`, `GPSTimeStamp/GPSDateStamp`, `Make/Model`, Ausrichtung. Fotos aus Messengern verlieren EXIF oft; dann bleibt nur die Dateizeit, und die Herkunft muss als unsicher markiert werden.
- **Fälschbarkeit**: EXIF lässt sich bearbeiten. Anbieter von Fotobeweis-Apps setzen deshalb auf eingebrannte Stempel, eine Zeit von NTP-Servern statt der Geräteuhr und Hash-Manifeste (SHA-256) mit Sidecar-Datei. Das sind Werbeaussagen ([Timemark](https://www.timemark.com/solutions/gps-camera), [Blitzz](https://blitzz.co/blog/best-timestamped-photo-app-for-contractors), [EXIFer Pro](https://apps.apple.com/app/id6756196293)). Für alfa_os heißt das: Original unverändert ablegen, Hash und Importzeit speichern, Bearbeitungen als neue Version.
- **Vorher / Nachher**: dieselbe Perspektive pro Raum (Standort-Pin plus Blickrichtung) über die Zeit. Daraus wird eine Zeitleiste je Raum, die auch die Bilder für ein Mängelprotokoll liefert ("Zustand bei Abnahme").
- **Foto auf der Zeitachse**: Fotos nach Tag in den Tagesbericht, nach Ort auf den Plan, nach Vorgang in den Balken. Capmo filtert Mängelbilder und allgemeine Fotos gemeinsam.

---

## 6. Recht

### 6.1 Bautagebuch

- **Pflicht**: Weder VOB/B noch BGB verlangen ein Bautagebuch. Für Planer folgt es meist aus der **HOAI Leistungsphase 8** (Objektüberwachung, Dokumentation des Bauablaufs), wenn der Vertrag darauf verweist; die Form ist frei. Handwerker trifft keine Pflicht, es wird aber empfohlen ([Streit Wissen Bautagebuch](https://www.streit-software.de/wissen/bautagebuch), [Bautagebuch-Pflicht](https://www.streit-software.de/wissen/bautagebuch-pflicht)).
- **Inhalt nach dem Muster der öffentlichen Hand (VHB)**: arbeitstäglich das Wetter mit höchster und niedrigster Temperatur, Leistungen je Auftragnehmer, **Zahl der Beschäftigten nach Qualifikation** (Polier, Facharbeiter, Helfer), Geräte, mündliche Weisungen mit Name und Inhalt, Behinderungen, Prüfungen, Teilabnahmen, Nachträge ([Muster Bremen](https://www.finanzen.bremen.de/sixcms/media.php/13/Bautagebuch_Muster_411.pdf), [Baunetz Wissen Bautagebuch](https://www.baunetzwissen.de/controlling-und-management/fachwissen/maengelmanagement/bautagebuch-8450013)).
- **Beweiswert**: Das Bautagebuch ist eine Privaturkunde und unterliegt der freien Beweiswürdigung *(Hintergrund)*. Es wiegt mehr, wenn es **zeitnah, lückenlos und sachlich** geführt ist; nachträglich bearbeitete Einträge wiegen weniger ([truescreen-Leitfaden](https://truescreen.io/de/artikel/bautagebuch-fuehren/), [TU Wien: Der digitale Bautagesbericht](https://repositum.tuwien.at/bitstream/20.500.12708/7600/2/Stiftinger%20Matthias%20-%202019%20-%20Der%20digitale%20Bautagesbericht.pdf)). Ein Anbieter beruft sich auf den BGH (genannt wird VII ZR 65/10), dass Stand und Fortschritt zeitnah festzuhalten sind; das Urteil wurde nicht im Original geprüft. **Wetter** ist das zentrale Beweismittel bei § 6 Abs. 2 VOB/B, denn nur ungewöhnliche Witterung verlängert die Frist.
- Für die Software heißt das: Ein Eintrag ist **nach dem Tagesabschluss gesperrt**; Korrekturen kommen als Nachtrag mit Zeit und Autor. Wetter wird automatisch von einem Wetterdienst mit Quelle geholt; Personal kommt aus der Zeiterfassung.

### 6.2 Behinderungsanzeige

Siehe 1.4: schriftlich, unverzüglich, an den Auftraggeber (nicht nur an den Bauleiter), mit Ursache und voraussichtlicher Wirkung. Ohne Anzeige gibt es weder Verlängerung noch Schadensersatz, außer bei Offenkundigkeit. Die Anzeige über das Ende der Behinderung gehört dazu (Abs. 3). Muster: [FORUM Verlag](https://forum-verlag.com/fachwissen/bau-und-gebaeudemanagement/behinderungsanzeige/), [WEKA](https://www.weka.de/handwerker-bauunternehmer/gratis-download-behinderungsanzeige-dl/).

### 6.3 Abnahme

- **BGB § 640**: Der Besteller muss das vertragsgemäße Werk abnehmen; wegen unwesentlicher Mängel darf er nicht verweigern. **Fiktive Abnahme (Abs. 2)**: Nach der Fertigstellung setzt der Unternehmer eine angemessene Frist. Verweigert der Besteller nicht innerhalb der Frist unter Angabe mindestens eines Mangels, gilt das Werk als abgenommen. **Bei Verbrauchern nur mit einem Hinweis auf diese Folge in Textform** (für Privatkunden des Studios entscheidend). **Abs. 3**: Wer in Kenntnis eines Mangels abnimmt, muss sich die Rechte vorbehalten. ([§ 640 BGB](https://www.gesetze-im-internet.de/bgb/__640.html), [bauprofessor fiktive Abnahme](https://www.bauprofessor.de/fiktive-abnahme/), [DHZ](https://www.deutsche-handwerks-zeitung.de/noch-keine-abnahme-so-setzen-handwerker-die-verguetung-durch-156188/))
- **VOB/B § 12**: Abnahme auf Verlangen **binnen 12 Werktagen**; **Teilabnahme** in sich abgeschlossener Teile; Verweigerung nur wegen wesentlicher Mängel. **Förmliche Abnahme** mit schriftlichem Befund, **Vorbehalten wegen bekannter Mängel und Vertragsstrafe** und Einwendungen des Auftragnehmers, je eine Ausfertigung für jede Seite. **Fiktive Abnahme**: 12 Werktage nach schriftlicher Fertigstellungsmitteilung oder **6 Werktage nach Beginn der Nutzung**. Mit der Abnahme geht die Gefahr über. ([§ 12 VOB/B](https://lxgesetze.de/vob-b-2016/12))
- **Abnahmeprotokoll** als Datensatz: Datum, Ort, Anwesende, Leistung/Gewerk, abgenommen ja/nein/unter Vorbehalt, Mängelliste (mit Pins und Fotos, Frist), Vorbehalt Vertragsstrafe, Unterschriften beider Seiten, Verteiler. Die Mängel aus der Abnahme laufen danach als Mängel mit Frist weiter.
- Hinweis: Zu Verbraucherbauverträgen (§§ 650i ff. BGB) und zur Wirksamkeit der VOB/B gegenüber Verbrauchern (nicht als Ganzes vereinbart) im Einzelfall rechtlich prüfen ([Haufe](https://www.haufe.de/id/beitrag/14-bauvertrag-9-abnahme-HI16114542.html)).

### 6.4 Gewährleistung als Meilenstein

- **BGB § 634a**: **5 Jahre bei Bauwerken** ab Abnahme; bei anderen Werken 2 Jahre *(die 2 Jahre als Hintergrund)*. Ob eingebaute Möbel und Küchen als „Bauwerk“ gelten, hängt von der Verbindung mit dem Gebäude ab; das ist eine Frage der Rechtsprechung *(Hintergrund, im Einzelfall prüfen)*. ([Haufe: unterschiedliche Mängelfristen](https://www.haufe.de/id/beitrag/10-privates-baurecht-5-unterschiedliche-maengelfristen-HI17043052.html))
- **VOB/B § 13 Abs. 4**: **4 Jahre** bei Bauwerken, **2 Jahre** bei anderen Werken und feuerberührten Teilen von Feuerungsanlagen. Bei maschinellen und elektrotechnischen Anlagenteilen, bei denen die Wartung Sicherheit und Funktion beeinflusst, gelten **2 Jahre, wenn der Auftraggeber die Wartung nicht dem Auftragnehmer überträgt** (das betrifft Küchengeräte, Lüftung, Smart Home). Die Frist beginnt mit der Abnahme bzw. Teilabnahme.
- **§ 13 Abs. 5**: Eine **schriftliche Mängelrüge** vor Fristablauf startet für den gerügten Mangel 2 Jahre ab Zugang, aber nicht vor dem Ende der Grundfrist. Nach Abnahme der Mängelbeseitigung beginnen für diese Leistung **neue 2 Jahre**. Setzt der Auftraggeber eine Frist und verstreicht sie, darf er den Mangel auf Kosten des Auftragnehmers beseitigen lassen (Ersatzvornahme). ([§ 13 VOB/B](https://lxgesetze.de/vob-b-2016/13))
- **Sicherheitseinbehalt** üblicherweise 5 % ([Baunetz Wissen](https://www.baunetzwissen.de/controlling-und-management/fachwissen/maengelmanagement)), mit Rückgabe-Termin als Meilenstein.
- Für das Modell: Jede Abnahme und Teilabnahme erzeugt **je Gewerk und Vertragsart** einen Meilenstein „Gewährleistung endet“ plus eine Erinnerung zur **Begehung vor Fristablauf**. Jede Mängelrüge und jede Abnahme einer Mängelbeseitigung erzeugt eine eigene Frist.

### 6.5 Stundenlohn und Regie (VOB/B § 15)

- Stundenlohnarbeiten **vor Beginn anzeigen**. **Stundenlohnzettel** werktäglich oder wöchentlich einreichen (nach Verkehrssitte). Der Auftraggeber gibt sie **unverzüglich, spätestens binnen 6 Werktagen** bescheinigt zurück und kann Einwendungen darauf oder gesondert erheben. **Nicht fristgerecht zurückgegebene Zettel gelten als anerkannt**. Der Zettel muss erkennen lassen, **wer was wann wo** gearbeitet hat (mit Material und Gerät). Beim BGB-Vertrag gilt § 15 nicht unmittelbar, dient Gerichten aber zur Orientierung. ([§ 15 VOB/B](https://lxgesetze.de/vob-b-2016/15), [bauprofessor Stundenlohnzettel](https://www.bauprofessor.de/stundenlohnzettel/), [handwerksblatt](https://www.handwerksblatt.de/themen-specials/handwerker-rechnung-was-sie-wissen-sollten-themen-special/stundenlohnzettel-anforderungen-an-die-stundenabrechnung-stundenzettel-urteil-werklohn-stundenverguetung-vob), [bauprofessor: nicht unterzeichnete Zettel](https://www.bauprofessor.de/news/stundenzettel-nicht-unterzeichnet/), [ingenieur.de](https://www.ingenieur.de/fachmedien/hlh/verguetung-von-stundenlohnarbeiten-nach-der-vob-b/))
- Für das Modell: Regiebericht mit Status *eingereicht am → Frist 6 Werktage → bescheinigt / beanstandet / gilt als anerkannt*.

### 6.6 Zeiterfassung *(Hintergrund, nicht recherchiert)*

Nach dem BAG-Beschluss vom 13.09.2022 (1 ABR 22/21) müssen Arbeitgeber die Arbeitszeit erfassen. Ortung per GPS berührt den Datenschutz (DSGVO, § 26 BDSG) und bei bestehendem Betriebsrat das Mitbestimmungsrecht (§ 87 Abs. 1 Nr. 6 BetrVG). Ortsangabe deshalb nur beim Stempeln (Ein- und Ausstempeln, Baustellenwechsel), nicht dauerhaft; die Ortsangabe sollte als Einstellung abschaltbar sein.

---

## Was ein Klassenbester haben muss

Für ein Studio, das Gewerke auf Kundenbaustellen koordiniert:

**Planen**
- [ ] Balkenplan je Projekt mit Gewerk, Firma, Raum, Dauer in Arbeitstagen, vier Beziehungstypen mit Zeitabstand, Feiertagskalender je Bundesland.
- [ ] Meilensteine: Auftrag, Aufmaß 1 und 2, Bestellung, Lieferung, Montage, Arbeitsplatten-Aufmaß, Abnahme, Teilabnahmen, Gewährleistungsende, Rückgabe der Sicherheit.
- [ ] Lieferzeiten als Vorgänge; späteste Bestelltermine werden rückwärts gerechnet und angezeigt.
- [ ] Ablaufvorlagen (Küche, Bad, Möbel) aus einem Pack, mit Haltepunkten (Belegreife, Anschlüsse vorbereitet, Aufmaß freigegeben).
- [ ] Kritischer Weg und Puffer sichtbar; ein Ziehen am Balken verschiebt die Nachfolger, Rückgängig danach.
- [ ] Merkmal „Vertragstermin“ je Termin (§ 5 Abs. 1 VOB/B).
- [ ] Basisplan einfrieren, Soll-Ist im Balken, Fortschreibung mit Datum und Grund, Vergleich mit jedem früheren Stand.
- [ ] Ansicht je Raum (Raum mal Zeit, eine einfache Weg-Zeit- oder Taktsicht) und Terminliste je Firma zum Versenden.
- [ ] Ein Wochenblick wie im Last Planner: Zusagen je Firma für die nächste Woche, erledigt ja/nein, Abweichungsgrund, PPC als Verlauf.

**Führen**
- [ ] Tagesbericht je Baustelle und Tag: Wetter automatisch mit Quelle (Höchst- und Tiefstwert), anwesendes Personal aus der Zeiterfassung, Leistungen je Gewerk, Lieferungen, Weisungen, Besonderheiten, Fotos des Tages. Nach Abschluss gesperrt, Korrekturen nur als Nachtrag.
- [ ] Behinderung als Objekt mit Anzeige-Entwurf nach § 6 VOB/B, Versand, Ende-Anzeige und Rechenhilfe nach § 6 Abs. 4. Sie löst die Fortschreibung aus.
- [ ] Mängel: Foto, Pin auf Plan oder Grundriss, Raum, Gewerk/Firma, Frist, Status (offen → in Arbeit → gemeldet erledigt → geprüft/geschlossen; abgelehnt), Verlauf, Mängelliste als PDF je Firma, Erinnerung bei Fristablauf.
- [ ] Abnahmeprotokoll: Anwesende, Ergebnis, Vorbehalte (Mängel, Vertragsstrafe), Unterschriften auf dem Gerät, Verbraucher-Hinweis in Textform bei Fristsetzung (§ 640 Abs. 2 BGB), Gewährleistungsfristen werden automatisch angelegt (BGB 5 Jahre / VOB 4 bzw. 2 Jahre, Mängelrüge mit 2 Jahren).
- [ ] Regiebericht und Stundenzettel mit Kundenunterschrift vor Ort, Fristverfolgung über 6 Werktage, Status „gilt als anerkannt“.

**Zeit**
- [ ] Stempeluhr je Mitarbeiter mit Baustellenzuordnung; Ort nur beim Stempeln, als Einstellung abschaltbar; offline-fähig; Pausenregel als Einstellung.
- [ ] Zeiten fließen in den Tagesbericht (Personal), in die Nachkalkulation (Soll-Ist-Stunden je Vorgang) und in den Lohnexport (DATEV oder ein anderes Lohnprogramm übergeben, nicht selbst abrechnen).
- [ ] Fremdfirmen: Anwesenheit ohne Konto (Bauleitung trägt ein: Firma, Köpfe, Stunden).

**Bilder**
- [ ] Original unverändert mit Hash; EXIF-Zeit, Zeitzone und GPS ausgelesen; fehlende Werte bleiben leer und sind als unsicher markiert.
- [ ] Jedes Foto lässt sich an Projekt, Raum, Vorgang, Mangel, Pin, Tagesbericht oder Behinderung hängen; Zeitleiste je Raum mit Vorher und Nachher aus gleicher Perspektive.

**Teilen und Anschließen**
- [ ] Firmen bekommen ihren Auszug (Termine, Mängel) per Link oder PDF, ohne eigenes Konto.
- [ ] Import und Export: MS Project XML, P6 XER, CSV/Excel; Kalender (ICS) je Firma.
- [ ] Bestehende Werkzeuge anschließen statt ersetzen: PlanRadar und Capmo (REST, Webhooks), Procore und Fieldwire, Lohn-Export. Daten bleiben bei ihrer Quelle.
