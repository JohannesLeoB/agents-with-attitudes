# Archetyp: Ansicht einer Tabelle

Stash ist kein Lager. Stash ist die Form, in der die App jede angeschlossene Tabelle zeigt: Lager, Katalog, Kontakte, Belege, Mediathek, Aufgaben.

## Begriffe

- `Dataset`: eine angeschlossene Tabelle. Tabellen rein, Tabellenarbeit, Tabellen raus.
- `Record`: eine Zeile. Hat Kennung, Titel, Status (Entwurf, Aktiv, Gesperrt, Archiviert).
- `Field`: eine Spalte. Kommt aus der Quelle.
- `Group`: benannte Menge von Zeilen, nach Feldwert, nach Regel oder von Hand. Kategorie, Container, Korb und Projekt sind Gruppen.
- `Mapping`: der Schaltkasten am Stecker. Ordnet Spalten zu, formt um, sichert ab.
- `Pack`: Fachwissen. Kategorien, Fachfelder, Regeln, Symbole einer Branche.

## Rollen statt Spalten

Gezeichnet werden Rollen. Eine Rolle bekommt ein Feld erst, wenn ein Bereich mit ihm rechnet oder handelt.

| Rolle | Was sie in der Ansicht auslöst |
|---|---|
| Titel | Zeile, Kachel, Kopf im Detail |
| Kennung | Scan, Abgleich, Dubletten |
| Bild | Marke, Bildkachel, Kopf mit Bild |
| Status | Plakette, Schnellfilter, Sperren |
| Gruppe | Seitenleiste, „Ordnen nach“, Stapel |
| Menge | Bestand, Mindest, Nachbestellung, Ausgabe (Pack „Bestand“) |
| Medien, Beziehung, Verlauf | Reiter im Detail |

Was nur eine Rolle braucht, erscheint nur, wenn ein Feld sie trägt.

## Gelesen oder gebaut

- Gelesen: was aus der Quelle kommt (Ordner eines Postfachs, Kategorien, Spalten, Reihenfolgen, Mengen). Gezeichnet wird das Gefäß mit Platzhaltern.
- Gebaut: Teile, Abstände, Zustände, Abläufe.
- Probe: Ergäbe es für eine Firma mit Teppichen und Seifen Sinn?

## Ideen, die tragen

- „Ordnen nach“: ein beliebiges Feld wird Gruppenfeld.
- Prüfen vor Buchen: Import, Scan und Vorschlag des Assistenten zeigen erst Neu, Aktualisiert, Konflikt, dann übernehmen oder verwerfen.
- Herkunft je Zahl: „≈“ für geschätzt, Hinweis auf Quelle (Hand, Laser, erkannt, Import). Gilt für die ganze App.
- „Beispiel“ an Beispieldaten.
- Ein eigener Symbolkatalog der App (16er-Box, eigener Strich), benannt nach SF-Symbol-Namen. Am Stecker ordnet der Schaltkasten Gruppenwerten Symbole zu; die App schlägt vor, der Nutzer wählt.
- Anbindung an einem Ort in den Einstellungen, nicht im Bereich: Quelle wählbar, Import-Regeln als Schalter (neue als Entwurf, gleiche Kennung aktualisiert), Assistent nur mit Vorschlag und festen Grenzen.
- Korb und Beleg verbinden Stash mit Projekten in beide Richtungen. Im Projekt steht der Bedarf, im Stash der Bestand.
- Gruppenfarben als neutrale Plätze (Gruppe 1 bis 8), vergeben nach der Reihenfolge der Werte in den Daten, nie nach einer Kategorie benannt, nur für Punkt, Markengrund und Kachelstreifen. Offener Vorschlag, gehört zum späteren Farbtausch.
- Schema-getriebene Felder (Fundus `stash-design`, `FIELDS`): aus einer Feldbeschreibung entstehen Tabelle, Formular, CSV-Kopf und Zuordnung.

## Prüffälle

Ein Entwurf des Archetyps gilt erst, wenn derselbe Aufbau drei Fälle trägt: Lager (mit Menge), Katalog (Bilder, Gruppen, keine Menge), Kontakte (kaum Bilder, keine Menge).
