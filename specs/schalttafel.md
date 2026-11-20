# Schalttafel

Die Einstellungen sind die Schalttafel von alfa_os: Hier sieht man, was die App kann, woran sie angeschlossen ist und was daraus zusammengestellt wird. Eingestellt wird in der Regel dort, wo etwas geschieht; die Schalttafel zeigt, dass es da ist, und führt dorthin. Im Kern ist sie eine Stückliste: Integrationen gegen Bereiche und Verbünde. Wörter: [GLOSSARY.md](../GLOSSARY.md). Gebaut ist die gemeinsame Karte jeder Integration mit Zustand, „Liefert“ und „Genutzt von“.

## Ziel

- Dieselben Dinge in drei Ansichten, umschaltbar im Kopf wie Liste und Kacheln:
  1. **Nach Bereichen:** Mail, Assistent, Projekte, Draws, jeder Stash-Bereich. Je Bereich eine Kachel; rechts zeigt die Karte den gewählten Bereich mit benutzten Integrationen, Werkzeugen des Assistenten (getrennt nach liest und ändert), Modell und Sprüngen zu den Stellen, wo eingestellt wird.
  2. **Nach Verbindungen:** Konten, die hereinkommen und hinausgehen, Verzeichnisse, Integrationen.
  3. **Nach Verbünden:** Projekt, Team, Kosten, Korb, Termin, Angebot, Moodboard, Gespräch.
- Zustände einer Integration, überall gleich: Verbunden · Verbindet … · Gleicht ab · Versucht es wieder · Du bist dran (Anmeldung oder Freigabe fehlt) · Läuft ab · Fehler mit Grund und einem Knopf · Nicht verbunden. Je Teil, das sie liefert, ein Merker „bis hierhin gelesen“.
- Teil, Fact und Verbund (Glossar) tragen alles. Beispiele für Facts: Stunde + Person + Projekt = Zeitbuchung; Artikel + Menge + Preis = Kostenposten; Aufgabe + Person + Fälligkeit = Zuständigkeit. Ein Fact kommt aus einer Quelle, aus einer Regel oder von Hand; es wird nur angefügt oder zurückgenommen. Inhalte bleiben in den Quellen; in alfa_os liegen dazu vor allem Adressen, Anker und von Hand gesetzte Facts. „Genutzt von“ ist dieselbe Abfrage andersherum: was hängt an diesem Teil.
- Ebenen bleiben sichtbar: Maschine, Firma, Pack, Nutzer, also die Schichten aus [BAUWEISE.md](../BAUWEISE.md#grundsätze) mit Einstellungen nach Firma und Nutzer getrennt. „Mein Zustand“ (Ansichten, Ordnung) und „Firma“ werden getrennt gespeichert und exportiert; ein zweiter Nutzer kommt später. Die Firmen-Datei mit Airtable-Basen, Tabellen und Feldern wird unter Firma sichtbar.
- Team und Firma bleiben: Personen, Zuständigkeit, Firmendaten, Quellen der Firma. Telefon und Geburtstag im Profil und das Impressum der Firma haben noch keinen Abnehmer (Team, Plansatz, Angebot).
- Mehrere Konten je Art (zwei Google-Konten, zwei Airtable-Basen) als eigene Kacheln mit „+“.
- KI-Anbieter sind Integrationen wie andere; Modell je Bereich aus der Liste des Anbieters.
- Die Gangart Nüchtern lässt sich auch über die Tastatur bedienen.
- Projektmanagement im Projekte-Modul: [alfa_works.md](alfa_works.md#projektmanagement).

## Wo

`App/Settings`, `Sources/Hub`, `Sources/Connectors`, `Sources/Project`, `Resources/areas.json`, Texte in `Resources/hub.localizable.json` und `Resources/projects.localizable.json`. Durchsicht mit Fundstellen: `~/alfa_earth/Ausgang/durchsicht_2026-11-20/`. Vordenken mit Vorbildern: `~/alfa_earth/Eingang/mentor/mentor_schalttafel.md`.

## Fertig wenn

- Der Rundgang zeigt alle drei Ansichten.
- Jeder Bereich hat seine Kachel, auch Assistent und Draws.
- Ansichten und Ordnung jedes Bereichs überstehen einen Neustart.

## Nicht

- Vorerst keine eigene Datenhaltung für Inhalte neben der Quelle, kein eigener Sammeldienst oder Webhook-Server.
