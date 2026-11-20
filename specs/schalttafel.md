# Schalttafel

Die Einstellungen sind die Schalttafel von alfa_os. Hier sieht man alles, was die App kann, woran sie angeschlossen ist und was daraus zusammengestellt wird. Eingestellt wird in der Regel dort, wo etwas geschieht; die Schalttafel zeigt, dass es da ist, und führt dorthin. Im Kern ist sie eine Stückliste: Integrationen gegen Bereiche und Zusammenstellungen. Die Ansichten zeigen dieselben Dinge aus einer Liste.

## Ziel

- Dieselben Dinge in drei Ansichten, umschaltbar im Kopf wie Liste und Kacheln:
  1. **Nach Bereichen:** Mail, Assistent, Projekte, Draws, jeder Stash-Bereich. Je Bereich eine Kachel; rechts zeigt die Karte den gewählten Bereich mit benutzten Integrationen, Werkzeugen des Assistenten (getrennt nach liest und ändert), Modell und Sprüngen zu den Stellen, wo eingestellt wird.
  2. **Nach Verbindungen:** Konten, die hereinkommen und hinausgehen, Verzeichnisse, Integrationen. Die Karte einer Integration ist möglichst gleich aufgebaut: Zustand, „Liefert“ (je Steckdose eine Zeile mit Schalter, Takt und Merker „bis hierhin gelesen“), „Genutzt von“.
  3. **Nach Verbünden:** Projekt, Team, Kosten, Korb, Termin, Angebot, Moodboard, Gespräch.
- Zustände einer Integration, überall gleich: Verbunden · Verbindet … · Gleicht ab · Versucht es wieder · Du bist dran (Anmeldung oder Freigabe fehlt) · Läuft ab · Fehler mit Grund und einem Knopf · Nicht verbunden.
- Drei Ebenen tragen alles:
  - **Teil** (`Part`): die Adresse, wo ein Datenpunkt wirklich liegt (Mail, Datei, Aufgabe, Artikel, Termin, Person, Stunde), mit Hinweis zum Wiederfinden.
  - **Fact** (`Fact`): das Zusammentreffen von mindestens zwei Teilen, jedes mit Rolle (Wer, Was, Wann, Wo, Wofür), wahlweise mit Wert. Beispiele: Stunde + Person + Projekt = Zeitbuchung; Artikel + Menge + Preis = Kostenposten; Aufgabe + Person + Fälligkeit = Zuständigkeit. Ein Fact kommt aus einer Quelle, aus einer Regel oder von Hand; es wird nur angefügt oder zurückgenommen.
  - **Verbund** (`Compound`): Sammlung von Facts um einen Anker, mit einer Sorte (Projekt, Team, Kosten, Korb, Termin …) und einer Sicht. Die App zeigt die Sorte, nicht das allgemeine Wort.
  - Inhalte liegen in den Quellen. In alfa_os liegen dazu vor allem Adressen, Anker und von Hand gesetzte Facts, daneben ihr kleiner eigener Speicher (Cache, Sachen des Assistenten, Einstellungen). „Genutzt von“ ist dieselbe Abfrage andersherum: was hängt an diesem Teil.
- Ebenen bleiben sichtbar: Maschine (für alle gleich), Firma, Pack, Nutzer. „Mein Zustand“ (Ansichten, Ordnung) und „Firma“ werden getrennt gespeichert und exportiert.
- Projektmanagement kommt voll mit ins Projekte-Modul: Aufgaben, Zuständigkeiten, Kanban, Meilensteine und Vorgänge über Integrationen wie ClickUp, Slack, Asana. Vorgesehene Reihenfolge: ClickUp, Asana, Apple Erinnerungen; Slack zunächst für Gespräche. Quelle bleibt möglichst das Werkzeug dahinter; geschrieben wird je ein Feld, danach wird neu gelesen.
- Gemeinsame Aufgabenform: Titel, Status der Quelle plus eine von fünf Statusgruppen, Spalte der Quelle, Zuständige als Liste, Fälligkeit, weitere Felder der Quelle durchgereicht mit „änderbar ja/nein“.
- Team und Firma bleiben: Personen, Zuständigkeit (wer macht was), Firmendaten, Quellen der Firma.
- Mehrere Konten je Art (zwei Google-Konten, zwei Airtable-Basen) als eigene Kacheln mit „+“.
- KI-Anbieter sind Integrationen wie andere; Modell je Bereich aus der Liste des Anbieters.

## Wo

`App/Settings`, `Sources/Hub`, `Sources/Connectors`, `Sources/Project`, `Resources/areas.json`, Texte in `Resources/hub.localizable.json` und `Resources/projects.localizable.json`. Durchsicht mit Fundstellen: `~/alfa_earth/Ausgang/durchsicht_2026-11-20/`. Vordenken mit Vorbildern und Links: `~/alfa_earth/Eingang/mentor/mentor_schalttafel.md`.

## Fertig wenn

- Der Rundgang zeigt alle drei Ansichten; die Karten der Integrationen zeigen „Liefert“ und „Genutzt von“.
- Jeder Bereich hat seine Kachel, auch Assistent und Draws.
- Der Status einer Aufgabe aus ClickUp erscheint im Projekt, und eine Änderung des Status geht an ClickUp zurück.
- Ansichten und Ordnung jedes Bereichs überstehen einen Neustart.

## Nicht

- Vorerst kein Rechte-System (wer darf was).
- Vorerst keine eigene Datenhaltung für Inhalte neben der Quelle, kein eigener Sammeldienst oder Webhook-Server.
- Zahlen auf den Cent machen Buchhaltung und die Werkzeuge dahinter.
