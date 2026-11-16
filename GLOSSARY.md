# Glossar alfa_os

Ein Ort für alle Wörter. Neu wird nur, was es hier noch nicht gibt; sonst wird ergänzt.
Spalten: **Wort · was es ist · in der App · im Code · Stand** (Idee · im Bau · läuft).
Ideen-Namen stehen nie im Code; die Zeile ist die Brücke.

## App und Bereiche

| Wort | was es ist | in der App | im Code | Stand |
|---|---|---|---|---|
| alfa_os | die ganze App; zugleich Bereich Hülle, Hub, Einstellungen | „alfa_os“ | `AppIdentity`; Bereich: `Shell`, `Hub`, `Chrome` | läuft |
| alfa_mails | Mail mit mehreren Konten | „Mail“ | `Sources/Mail`, `App/Mail` | läuft |
| alfa_stash | angeschlossene Tabelle, erstes Beispiel: DIY-Lager | „DIY Stash“ | `Sources/Stash`, `App/Stash` (soll `Dataset`) | im Bau |
| alfa_assists | Assistent in der App | „Assistent“ | `Sources/Assistant` | läuft |
| alfa_can_estimate | Fähigkeit Kosten schätzen | – | `Sources/Calculation` | läuft |
| alfa_draws | Kreativbereiche: Aufmaß, Skizze, Moodboard, Konfigurator, Draws, Planvergleich | – | – | Idee |
| alfa_works | Projekte, Aufgaben, Projektordner | „Projekte“ | – | Idee |
| alfa_data | Kataloge und Artikeldaten | – | – | Idee |
| alfa_sells | Shop, Showroom, eigene Produkte | – | – | Idee |
| alfa_team | Team | – | – | Idee |
| alfa_plans | unklar | – | – | Idee |
| alfa_anything | Ablage für Material, kein Auftrag | – | Zweig `alfa_anything` | läuft |
| alfa_pluto | iOS-Auskopplung | – | – | Idee |
| alfa_alcatraz | Tresor für Schlüssel und Passwörter | „Schlüssel“ | `KeychainPort`, Schlüssel-Inventar im Hub | Idee |

## Dinge in der App

| Wort | was es ist | in der App | im Code | Stand |
|---|---|---|---|---|
| Stash, Tabelle | angeschlossene Tabelle | „DIY Stash“ | `Dataset` (heute `Stash…`) | im Bau |
| Artikel, Eintrag, Zeile | eine Zeile einer Tabelle | „Artikel“ | `Record` (heute `Item`) | im Bau |
| Spalte, Angabe | Feld einer Tabelle | Spaltenname | `Field` | im Bau |
| Gruppe, Korb, Kategorie, Container, Projekt | benannte Menge von Zeilen | „Korb“, „Kategorie“, „Projekte“ | `Group` (heute `Basket`, `MainCategory`, `Project`) | im Bau |
| smarte Liste | Gruppe nach Regel | – | `Group` nach Regel | Idee |
| Bahn | Spalte im Fenster | Bahntitel | `Lane` (leading, center, trailing) | läuft |
| Ansichtsbereich, Vollansicht | ein Bereich im Fenster | Bereichsname | `Area`, Menüpunkt `AppEntry` | läuft |
| Hülle | Fensterrahmen mit Blob und Bahnen | – | `Shell` | läuft |
| Fensterrahmen, Knöpfe | Bauteile der Oberfläche | – | `Chrome` | läuft |
| Baukasten, Tokens | Maße, Farben, Schrift für alle | – | `Resources/tokens.json` → `Tokens` | läuft |
| Einstellungen, plumbing | alles rein und raus | „Einstellungen“ | `Hub` | läuft |
| Steckdose | Anschluss, noch nicht eingerichtet | „Verbindungen“ | `Offer` | läuft |
| Stecker, Verbindung | eingerichteter Anschluss mit Konto | „Verbindungen“ | `Inlet` | läuft |
| was ein Anschluss liefert | Mail, Kalender, Kontakte … | – | `Capability` | läuft |
| Technik eines Anbieters | – | – | Ordner `Adapter` | läuft |
| Schaltkasten, Wandler, Verteiler | Zuordnung Quelle → Rolle | – | `Mapping` | Idee |
| Vorbelegung, Setup-Pack | Startwerte einer Firma | – | `Preset` | im Bau |
| Vorlage, Schema, Ordnerbaum | Struktur nach außen | „Vorlage“ | `Template` | im Bau |
| rausschicken, Entnahme | Ausgabe | „Exportieren“ | `Export` | läuft |
| Branchenwissen | austauschbares Fachpaket | – | `Pack` | Idee |
| Assistent, Claus | – | „Assistent“ | `Assistant` | läuft |
| Blob | Knopf mit zwei Augen oben links | – | `Blob`, `AssistantFace`, `BlobPlacement`, `AssistantPanel` | läuft |
| Geist | halbdurchsichtige Kachel beim Ziehen | – | `ghost…` in Tokens | im Bau |
| Ziehen, Ablegen | Kachel auf Ziel ziehen | „… gelegt · Rückgängig“ | `DragModel`, `DropEngine` | läuft |
| Mengen-Schieber | Menge ziehen; ziehen heißt gezählt | – | `ScrubAndRange`, `StockRange` | im Bau |
| geschätzt ≈ | Menge ohne Zählung | „≈“ | – | im Bau |
| Abzug | Bildschirmfoto mit Maßen | „Abzug sichern …“ | `WindowSnapshot` | läuft |
| Erfindungs-Schranke | Adressen und Nummern nur aus Quellen | – | Assistant | läuft |

## Kreativbereiche

| Wort | was es ist | in der App | im Code | Stand |
|---|---|---|---|---|
| Aufmaß | Foto wird zum Aufmaß | – | `survey` | Idee |
| Skizze, Atelier | Zeichnen auf dem Foto | – | `sketch` | Idee |
| Moodboard | Seiten aus Bild, Material, Text | – | `board` | Idee |
| Konfigurator | Möbel aus Zonen und Fächern | – | `configurator` | Idee |
| Draws, Blätter | Ansichten auf Blätter setzen | – | `sheets`, DrawingDude | Idee |
| Planvergleich | zwei Stände übereinander | – | `compare` | Idee |
| ELT | Elektroplanung als Fach | – | `disciplines/electrical` | Idee |

## Akteure und Ablauf

| Wort | was es ist | im Repo | Stand |
|---|---|---|---|
| Bauherr | Johannes | Typ `johannes` | läuft |
| awa_angel | plant mit dem Bauherrn, baut nicht | Typ `angel`, Skill `awa-angel` | läuft |
| awa_coder | baut, plant nicht | Typ `coder`, Skill `awa-coder` | läuft |
| awa_design | zeichnet Bögen | Typ `design`, Skill `awa-design` | läuft |
| awa_tutor | erklärt, schreibt nicht ins Repo | Typ `tutor` | läuft |
| awa_legal | arbeitet Rechtsthemen auf | Typ `legal` | Idee |
| Haustür | das Issue eines Bereichs | Bereichs-Issue | läuft |
| Bogen | Zielbild eines Bereichs | Design-Artefakt | läuft |
| Kasten | gemeinsame Bauteile im Bogen | Design-Artefakt | läuft |
| Token-Nachzug | Werte ohne Token, Vorschlag für `tokens.json` | Design-Artefakt | im Bau |
| Leiter | Gliederung Model, Logic, Port/Adapter, State, Components, Actions | – | läuft |
| Scheibe | ein Bauauftrag, bis in die Tiefe | Issue | läuft |
| Bauauftrag | Ziel, Fertig wenn, Nicht | Issue, Label `bauen` | läuft |
| Richtfest | Abnahme eines Meilensteins | Meilenstein schließen | läuft |
| Teppich-Probe | Ergäbe der Code für eine Teppich- und Seifenfirma Sinn? | – | läuft |
| Baukonto | Konto der Agenten | `bergerjohannesleo-dot` | läuft |

## Doppelt oder strittig

| Wörter | Problem | Vorschlag |
|---|---|---|
| Stash · DIY Stash · Dataset · `Stash…` | ein Ding, vier Namen | App „DIY Stash“, Code `Dataset` |
| Artikel · `Item` · `Record` | `Item` auch in Mail und Aufgaben | Code `Record` nur im Stash |
| Korb · Kategorie · Projekt | drei Typen für eine Sache | Code `Group` |
| `Offer` | Steckdose im Hub und Angebot an Kunden | Kundenangebot umbenennen |
| Werkstatt | DIY-Lager und Studio-Werkstatt (Vollbild-Konzepte) | Studio: „Atelier“ oder Bereichsname |
| Abgleichen | Sync-Knopf und Planvergleich | Sync: „Abgleichen“, Plan: „Vergleichen“ |
| Planvergleich · Planabgleich · Planscanner · `scanner` | vier Namen | „Planvergleich“, Code `compare` |
| alfa_can_estimate · Schätzen · `Calculation` | drei Namen | bleibt, Brücke steht oben |
| `Tok` · `Tokens` | zwei Baukästen | nur `Tokens` |
| alfa_os | App, Bereich, Projektname | App: alfa_os; Bereich: „Hülle“ |
| mykilOS · ALPHA · ALFA_OS · alfabet | frühere Namen derselben App | nur noch alfa_os |
| angel · awa_angel · awa-angel | Typ, Label, Skill | Typ für „bei wem“, Label entfällt |
