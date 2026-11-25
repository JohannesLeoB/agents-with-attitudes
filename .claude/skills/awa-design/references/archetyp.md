# Archetyp: Ansicht einer Tabelle

Stash ist mehr als ein Lager: quasi ein allgemeiner Typus. So kann die App angeschlossene Tabellen zeigen, etwa Lager, Katalog, Kontakte, Belege, Mediathek, Aufgaben.

Die Wörter (Datensatz, Eintrag, Spalte, Gruppe, Pack, Schaltkasten) heißen im Code so, wie der Bauteilbogen sie zeigt.

## Rollen statt Spalten

Gezeichnet werden Rollen. Eine Rolle bekommt ein Feld erst, wenn ein Bereich mit ihm rechnet oder handelt.

| Rolle | Was sie in der Ansicht auslöst |
|---|---|
| Titel | Zeile, Kachel, Kopf im Detail |
| Kennung | Scan, Abgleich, Dubletten |
| Bild | Marke, Bildkachel, Kopf mit Bild |
| Status | Plakette, Schnellfilter, Sperren |
| Gruppe | linke Spalte, „Ordnen nach“, Stapel |
| Menge | Bestand, Mindest, Nachbestellung, Ausgabe (Pack „Bestand“) |
| Medien, Beziehung, Verlauf | Reiter im Detail |

Was nur eine Rolle braucht, erscheint nur, wenn ein Feld sie trägt.

## Ideen, die tragen

- „Ordnen nach“: ein beliebiges Feld wird Gruppenfeld.
- Prüfen vor Buchen: Import, Scan und Vorschlag des Assistenten zeigen erst Neu, Aktualisiert, Konflikt, dann übernehmen oder verwerfen.
- Herkunft je Zahl: „≈“ für geschätzt, Sicherheitspunkt, Hinweis auf die Quelle. Trägt wohl für die ganze App.
- „Beispiel“ an Beispieldaten.
- Symbole aus dem eigenen Katalog der App, benannt nach SF-Symbol-Namen. Am Stecker schlägt die App Symbole für Gruppenwerte vor, der Nutzer wählt.
- Anbindung am liebsten gesammelt in den Einstellungen; der Bereich kann darauf zeigen.
- Korb und Beleg verbinden Stash mit Projekten in beide Richtungen. Im Projekt steht der Bedarf, im Stash der Bestand.
- Schema-getriebene Felder: aus einer Feldbeschreibung entstehen Tabelle, Formular, CSV-Kopf und Zuordnung.

## Prüffälle

Ein Entwurf des Archetyps gilt erst, wenn derselbe Aufbau drei Fälle trägt: Lager (mit Menge), Katalog (Bilder, Gruppen, keine Menge), Kontakte (kaum Bilder, keine Menge).
