---
name: angebote-lesen
description: Eingehende Angebote, Auftragsbestätigungen und Werkszeichnungen von Tischlern, Steinmetzen und anderen Ausführenden vollständig lesen und bis auf Preisatome erfassen, als Grundlage des Kalkulationswissens (awa_can_estimate). Nutzen, wenn Angebote aus PROJEKTE gezogen, gelesen oder mit Airtable abgeglichen werden, wenn ein Preis je Korpus, Schubkasten, Front, Material oder Leistung belegt werden soll, und vor jeder Schätzung aus alten Angeboten.
---

# Angebote lesen

Ziel ist ein neutraler Bestand, aus dem sich ablesen lässt, was ein Möbel kostet: je Quadratzentimeter frontal gemessen, je Ausführung, Korpusaufteilung, Ausstattung, Material, Anbieter, Ort und Zeit, bis zum einzelnen Schubkasten, zur Griffmulde und zum Lichtboden. Der Bestand wächst nur aus Belegen. Gelesen wird ganz, wie ein Kalkulator ein fremdes Angebot liest, Seite für Seite.

## Dauerregeln des Bauherrn
- **Wörtlich erfassen.** Nur was im Dokument steht, mit seiner Stelle. Nie deuten. Fehlendes bleibt leer.
- **Herleiten getrennt.** Fehlende Teilpreise werden aus den Einzelpreisen anderer Angebote hergeleitet (Schritt 8). Das geschieht immer getrennt von den Belegen und mit Rechenweg. Einen neuen Filter oder eine neue Auswahl legst du vorher dem Bauherrn vor.
- **Ganz lesen.** Jedes Dokument von vorn bis hinten. Fließtext, Tabellen, Skizzen und Fußzeilen zählen gleich; Schlagwortsuche ersetzt kein Lesen.
- **Ablage nur mit Freigabe.** Ergebnisse liegen im Arbeitsordner der Sitzung, bis der Bauherr sagt, wohin sie sollen. Ins Repo oder in einen Pack kommt nichts ohne sein Ja.
- **Airtable nur lesen.**
- Kurz antworten.

## Ablauf
Arbeitsordner `W` ist der Scratchpad der Sitzung. `P` ist der Projekte-Ordner: `$HOME/Library/CloudStorage/GoogleDrive-*/Geteilte Ablagen/MYKILOS Team/PROJEKTE`. Die Skripte liegen in `scripts/` und laufen mit `python3 -I` bzw. `sh`.

1. **Inventar** aus der Ordnerstruktur: `sh scripts/inventar.sh "$P" "$W"`. Fertig, wenn `inv/angebot_paths.txt` und `inv/werkzeichnung_ordner.txt` gefüllt sind.
2. **Texte**: `python3 -I scripts/texte.py "$P" "$W"`. Fertig bei `fertig <n>` und `stufe1/index.jsonl`.
3. **Ziehen**: `python3 -I scripts/ziehen.py "$W"`.
   - Die Grundgesamtheit ergibt sich nur aus dem Pfad: „eingehend“ ja, „ausgehend“ nein. Das Jahr kommt ebenfalls nur aus dem Pfad.
   - Gezogen wird geschichtet nach Jahr (2020–2026), N = 100, mit drei Seeds: 11, 22 und 33.
   - Stand 2026-11: 1.332 Dokumente, je Ziehung 100.
   - Ob ein gezogenes Dokument wirklich ein eingehendes Angebot ist, entscheidet erst der Leser.
4. **Pakete** je Seed: `python3 -I scripts/pakete.py "$P" "$W" 11`. Ein Paket enthält etwa 10 Angebote. Ein Projekt wird nicht auf zwei Pakete verteilt. Dazu kommen die Werkszeichnungen des Projekts. Das Skript meldet Dokumente ohne lesbaren Text. Diese liest der Leser als PDF; schreib sie ihm in den Auftrag.
5. **Leser**: je Paket ein Haiku-Agent im Hintergrund, höchstens 3 gleichzeitig. Nicht im Plan-Modus starten, dort können Leser nicht schreiben. Auftrag:
   > Lies zuerst den Lesauftrag ganz: `<Skill>/references/lesauftrag.md`. Lies dann dein Paket `<W>/runde1/pakete_<seed>/paket_NN.json`. `ausgabe` ist der Ordner AUSGABE. Arbeite jedes Angebot nach dem Lesauftrag ab und schreibe jede Datei sofort. Lies danach die Werkszeichnungen und schreibe die Abgleiche. Schreibe nur in den Ausgabe-Ordner. Antworte wie im Abschnitt „Antwort“.

   Wird ein Leser fertig, startet das nächste Paket.

   Angebots-Leser lesen nur die Angebote. Eine Sitzung sieht nur begrenzt viele Bilder; nach der Grenze kommen Bilder nicht mehr an, und ein Leser hat dann schon Zeichnungsinhalte geschrieben, die er nie gesehen hat. Deshalb bekommen die Zeichnungen eigene Leser:
   - Wenn alle Angebote eines Seeds gelesen sind: `python3 -I scripts/zeichnungspakete.py "$W" 11`. Jedes Paket enthält höchstens 4 Zeichnungen. Die Zieldatei steht jeweils dabei, ebenso die Angebotsdateien des Projekts für den Abgleich.
   - Auftrag an den Zeichnungs-Leser: Lies im Lesauftrag „Werkszeichnungen“ und „Abgleich“. Lies dann die Angebotsdateien und jede Zeichnung ganz. Schreib jede in ihre Zieldatei und danach den Abgleich in `abgleich_datei`.
   - `python3 -I scripts/zeichnungen_pruefen.py "$W" <ausgabe>` vergleicht die Maßzahlen jeder Zeichnungsdatei mit der Textebene der PDF. Was unter 85 % liegt oder keine Textebene hat, kommt beim nächsten Lauf von `zeichnungspakete.py` wieder dran.
6. **Prüfen**: Jedes Ergebnis wird gegen Text und PDF geprüft, bevor es zählt. Fertig ist ein Paket, wenn alle diese Punkte stimmen:
   - Je Angebot gibt es eine Datei, und die Zahl stimmt mit der Paketdatei. Leser haben sich schon verzählt.
   - Je Angebot sind drei zufällige Positionen wörtlich mit dem Dokument verglichen.
   - Die Summen sind gegen das Netto des Dokuments geprüft.
   - In `preisatome` steht kein ausgerechneter Stückpreis und keine aufgeteilte Summe.
   - Was nicht stimmt, liest der Leser die Stelle erneut.
7. **Abgleich mit Airtable**: Die gezogenen Dokumente werden per Hash und Pfad gegen die drei Basen abgeglichen, siehe [references/airtable.md](references/airtable.md). Frühere Ableitungen sind Entwürfe. Belegt ist erst, was ein Leser im Dokument gefunden hat.
8. **Herleiten**: `python3 -I scripts/herleiten.py "$W" <ausgabe_11> [<ausgabe_22> …]`. Das Skript zerlegt jeden Gesamtpreis mit den Einzelpreisen, die andere Angebote für dieselben Teile nennen.
   - Es zieht zuerst die Leistungen mit ihrem Anteil am Netto ab, Montage und Lieferung auch dann, wenn der Gesamtpreis sie nur nennt. Möbel werden dabei nur mit Möbeln verglichen, Platten nur mit Platten.
   - Den Rest verteilt es auf die Teile im Verhältnis ihrer Vergleichspreise. Korpen mit Maßen gewichtet es nach ihrer Frontfläche, daraus ergibt sich €/m² Front.
   - Merkmale ohne Anzahl, zum Beispiel ein Material oder „alle Auszüge“, bekommen keinen Preis.
   - Die Ergebnisse stehen in `herleitung/`, getrennt von den Belegen: `vergleichspreise.json`, `zerlegung.json` mit dem Rechenweg je Teil, `teile.json` und `uebersicht.txt`.
   - Die Typregeln stehen in `TYPEN`. Ordnet ein Wortlaut falsch zu, wird die Regel dort geändert.
9. **Vorlegen**: Belegt und hergeleitet stehen getrennt nebeneinander, je Teil mit Wert, Spanne, n, Anbietern und Jahren. Wenige Anbieter oder ein kleines n werden genannt. Schätzungen gelten als Einkaufspreis netto ohne Marge.

## Lesauftrag
[references/lesauftrag.md](references/lesauftrag.md) ist der vollständige Auftrag an die Leser. Er enthält das Schema je Dokument, die Preisatome, die Werkszeichnungen, den Abgleich mit der Auftragsbestätigung und die Prüfung vor dem Speichern. Ändert der Bauherr, was erfasst wird, wird diese Datei geändert; danach lesen alle Leser nach ihr.
