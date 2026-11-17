# Archetyp: Ansicht einer Tabelle

Stash ist kein Lager. Stash ist die Form, in der die App jede angeschlossene Tabelle zeigt: Lager, Katalog, Kontakte, Belege, Mediathek, Aufgaben.

Die Wörter (Datensatz, Eintrag, Spalte, Gruppe, Pack, Schaltkasten) und ihre Namen im Code stehen in `GLOSSARY.md`.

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
- Herkunft je Zahl: „≈“ für geschätzt, Sicherheitspunkt, Hinweis auf die Quelle. Gilt für die ganze App.
- „Beispiel“ an Beispieldaten.
- Symbole aus dem eigenen Katalog der App, benannt nach SF-Symbol-Namen. Am Stecker schlägt die App Symbole für Gruppenwerte vor, der Nutzer wählt.
- Anbindung an einem Ort in den Einstellungen, nicht im Bereich.
- Korb und Beleg verbinden Stash mit Projekten in beide Richtungen. Im Projekt steht der Bedarf, im Stash der Bestand.
- Schema-getriebene Felder (Fundus `stash-design`): aus einer Feldbeschreibung entstehen Tabelle, Formular, CSV-Kopf und Zuordnung.

## Prüffälle

Ein Entwurf des Archetyps gilt erst, wenn derselbe Aufbau drei Fälle trägt: Lager (mit Menge), Katalog (Bilder, Gruppen, keine Menge), Kontakte (kaum Bilder, keine Menge).
