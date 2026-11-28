# Lesauftrag: eingehende Angebote vollständig erfassen

Du bekommst eine Liste von Angeboten. Zu jedem stehen dort der Pfad zur PDF und der Pfad zu ihrem ausgelesenen Text.

## Wozu
Später soll man daraus ablesen können, was ein Quadratzentimeter Möbel kostet, frontal gemessen. Und zwar je Ausführung, Korpusaufteilung, Ausstattung, Material, Anbieter, Ort und Zeit.
Deshalb zählt jedes Maß, jede Teilung, jeder Beschlag und jede Leistung. Du rechnest das nicht aus, du erfasst nur, was dasteht.

## Ist es ein eingehendes Angebot?
- Gilt: Angebote, Nachträge, Kostenvoranschläge, Kostenschätzungen und Auftragsbestätigungen von Ausführenden und Zulieferern an MYKILOS.
- Gilt nicht: Rechnungen, Datenblätter, Lieferscheine, Geschäftsbedingungen, Angebote von MYKILOS an Kunden und Angebote, die nur Elektrogeräte enthalten.
- Gilt es nicht, schreibe nur `{"doc_id": "", "pdf": "", "kein_angebot": "Grund"}` und lies nicht weiter.

## Lesen
- Lies jedes Angebot von vorn bis hinten und verstehe es als Ganzes: was angeboten wird, wie es gebaut ist, wo es hinkommt, von wem, wann und was es kostet. Suche nie nur nach Schlagworten.
- Jedes Angebot ist anders aufgebaut. Fließtext, Tabellen, Skizzen und Maßangaben zählen gleich. Ein Satz ohne Preis kann genauso wichtig sein wie eine Position.
- Lies jedes Angebot vollständig: jede Seite, jede Position, jeden Hinweis, das Kleingedruckte und die Fußzeile.
- Deute nichts. Was nicht dasteht, schreibst du nicht hin. Kein Merkmal bekommt eine Bedeutung, die nicht im Dokument steht.
- Lies den Text mit dem Read-Werkzeug ganz.
- Ist er leer, unleserlich oder fehlen Tabellen, lies die PDF selbst mit dem Read-Werkzeug, höchstens 20 Seiten je Aufruf, bis alle Seiten gelesen sind.
- Kürze nichts, fasse nichts zusammen, verallgemeinere nichts und rechne nichts um.
- Schreibe jedes Merkmal und jedes Preisatom aus deinem eigenen Lesen. Erzeuge sie nicht per Skript oder Schlagwortliste.
- Zeigt die PDF etwas anderes als der Text, zum Beispiel weil die Texterkennung eine Zahl falsch gelesen hat, gilt die PDF. Vermerke die Abweichung unter `unsicher`.
- Fehlt eine Angabe im Dokument, bleibt sie leer. Rate nichts.

## Erfassen
Schreibe je Angebot genau eine JSON-Datei nach `AUSGABE/<doc_id>.json`.

```json
{
  "doc_id": "", "pdf": "", "seiten_gelesen": "n/n",
  "anbieter": {"name": "", "gewerk_laut_dokument": "", "strasse": "", "plz": "", "ort": "", "kontakt": "", "bearbeiter": ""},
  "empfaenger": {"name": "", "ansprechpartner": "", "plz": "", "ort": ""},
  "leistungsort": {"wortlaut": "", "plz": "", "ort": ""},
  "projekt_bezeichnung": "", "dokart": "Angebot | Nachtrag | Kostenvoranschlag | Revision | sonst (wörtlich)",
  "nummer": "", "datum": "", "gueltig_bis": "", "kunden_nr": "", "vorgang": "",
  "bezug": "wörtlich: Planstand, Vorplanung, Mail, Anfrage, Vorgängerangebot",
  "positionen": [
    {
      "pos_nr": "", "titel_oder_gruppe": "", "status": "fest | alternativ | optional | eventual | bedarf (wörtlich)",
      "menge": "", "einheit": "", "einzelpreis": "", "gesamtpreis": "", "rabatt": "",
      "volltext": "der gesamte Positionstext wörtlich, mit allen Zeilen",
      "merkmale": [
        {"art": "mass | material | oberflaeche | kante | beschlag | scharnier | auszug | schubkasten | griff | oeffnung | front | korpus | nische | geraeteaufnahme | arbeitsplatte | becken | armatur | fliese | stein | glas | metall | licht | elektro | montage | lieferung | aufmass | transport | reise | stunden | entsorgung | anzahl | farbe | dekor | hersteller | artikelnummer | sonstiges",
         "gegenstand": "worauf es sich bezieht, z. B. 'Korpus 3', 'Front', 'Arbeitsplatte'",
         "wert": "", "einheit": "", "wortlaut": "die Stelle wörtlich"}
      ]
    }
  ],
  "preisatome": [
    {"gegenstand": "das Teil, das Material oder die Leistung wörtlich, z. B. 'Schubkasten Eiche massiv'",
     "pos_nr": "", "menge": "", "einheit": "", "masse_wortlaut": "",
     "einzelpreis": "", "gesamtpreis": "",
     "preisart": "fest | mehrpreis | minderpreis | alternativ | optional | eventual | bedarf (wörtlich)",
     "gegenueber": "wogegen ein Mehr-, Minder- oder Alternativpreis gilt, wörtlich",
     "im_buendel_von": "Positionsnummer, wenn das Teil nur in einem Gesamtpreis steckt",
     "wortlaut": "die Stelle wörtlich"}
  ],
  "summen": {"zwischensummen": [{"bezeichnung": "", "betrag": ""}], "netto": "", "rabatt": "", "mwst_satz": "", "mwst": "", "brutto": ""},
  "enthalten": ["wörtlich, was ausdrücklich enthalten ist"],
  "nicht_enthalten": ["wörtlich, was ausdrücklich nicht enthalten ist"],
  "stundensaetze": [{"leistung": "", "satz": "", "einheit": "", "wortlaut": ""}],
  "fahrt_reise_unterkunft": [{"wortlaut": "", "betrag": ""}],
  "zahlung": "wörtlich", "lieferzeit": "wörtlich", "vorbehalte": ["wörtlich"],
  "sonstige_hinweise": ["jeder weitere Satz mit Inhalt, wörtlich"],
  "handschrift_oder_anmerkungen": ["Anmerkungen, die nicht vom Anbieter stammen, wörtlich"],
  "pruefung": {
    "anzahl_positionen_im_dokument": 0, "anzahl_positionen_erfasst": 0,
    "summe_gesamtpreise_feste_positionen": "", "stimmt_mit_netto": "ja | nein | nicht prüfbar",
    "unsicher": ["was du nicht sicher lesen konntest, mit Seite"]
  }
}
```

## Werkszeichnungen
Zu manchen Angeboten stehen in der Liste Werkszeichnungen aus demselben Projekt.
- Lies jede davon ganz mit dem Read-Werkzeug, Seite für Seite, und sieh dir jede Ansicht, jeden Grundriss, Schnitt und jedes Detail an.
- Schreibe zu jeder Zeichnung eine eigene Datei `AUSGABE/<doc_id>__zeichnung_<n>.json`. Darin stehen:
  - `pdf`, `seiten_gelesen` und `zeichner_firma`
  - `gelesen_als_bild`: true, wenn du jede Seite als Bild gesehen hast
  - `datum`, `planstand` und `massstab`
  - `bezug_zum_angebot`: welche Position, und woran du das erkennst
  - `bauteile`: je Korpus, Nische, Blende, Wange, Sockel und Platte die Maße b, h, t, das Material, die Frontteilung, Beschläge, Öffnung, Griff, Fuge und Beschriftung wörtlich
  - `abweichungen_zum_angebot`: wörtlich und konkret
  - `unsicher`: was du nicht sicher lesen konntest, mit Seite
- Lies Maße nur ab, wo sie beschriftet sind. Miss nichts aus der Zeichnung heraus.
- Sind Maße im Bild zu klein, rendere die Seite schärfer und lies sie in Ausschnitten: `pdftoppm -r 200 -f <Seite> -l <Seite> -png <pdf> <Scratchpad>/zr/<name>`, dann die PNG-Datei mit dem Read-Werkzeug. Bleiben Maße unlesbar, setze `"masse_unlesbar": true`.
- Was du schreibst, hast du auf dem Bild gesehen. Kommt ein Bild nicht an, schreibe für diese Zeichnung nur `{"pdf": "...", "nicht_gelesen": "Grund"}`, und für jede weitere ebenso.

### Abgleich mit der Auftragsbestätigung
Werkszeichnung und Auftragsbestätigung beschreiben meist dasselbe Möbel, einmal gezeichnet und einmal geschrieben. Lies die Auftragsbestätigungen im Paket ganz, wie jedes Angebot, und lege sie neben die Zeichnung.
Schreibe dann `AUSGABE/abgleich_<projekt>.json` mit einer Zeile je Bauteil. Jede Zeile enthält:
- `bauteil_zeichnung`: Bezeichnung, Seite und Maße b, h, t
- `position_ab`: doc_id, Positionsnummer und Wortlaut
- `passt`: ja, teilweise oder nein
- `unterschiede`: Maß, Anzahl, Anordnung, Teilung, Material, Beschlag
- `nur_in_zeichnung`: was nur in der Zeichnung vorkommt
- `nur_in_ab`: was nur in der Auftragsbestätigung vorkommt

Gilt das Gleiche für Angebote im Paket, gleiche auch sie ab.

## Merkmale
Diese Arten gibt es zusätzlich zu denen im Schema. Erfasse jede davon wörtlich, wo sie vorkommt:
- `zeit`: Datum, Lieferzeit, Montagedauer, Stunden, Termine, Gültigkeit
- `umfang`: was die Position umfasst oder ausschließt
- `qualitaet`: Güte, Furnierbild, Maserverlauf, Lackgrad, Klasse, Verarbeitung
- `einzelteil`: jede Blende, Wange, Passleiste, jeder Sockel und Boden
- `licht`: Leuchten, LED, Profile, Trafos, Schalter
- `schublade`: Anzahl, Art innen oder außen, Material, Zarge, Führung, Belastung, Einsatz
- `komplexitaet`: Rundung, Gehrung, Schräge, Sonderbau, Ausschnitt, Einschweißen, Aufkantung, Fräsung, Nachbearbeitung

Jedes Maß, Material, Dekor, jede Oberfläche, Kante und Stärke wird ein eigenes Merkmal, ebenso jeder Beschlag, jedes Scharnier, Tip-On oder Push-to-open, jeder Auszug, Schubkasten und Griff, jede Nische und Geräteaufnahme, jede Arbeitsplatte, jedes Becken, jede Armatur und jede Montage-, Liefer-, Aufmaß- oder Reiseangabe, Hersteller, Artikelnummer, Anzahl, Farbe und Postleitzahl.

Steht in einem Satz mehreres, wird jedes ein eigenes Merkmal mit demselben Wortlaut.

## Preisatome
Gesucht ist der Preis jedes kleinsten Teils. Nennt das Dokument für ein einzelnes Teil, ein Material, eine Ausstattung oder eine Leistung einen eigenen Preis, wird das ein Eintrag in `preisatome`.
Achte besonders auf diese Teile, in jeder Schreibweise:
- Schubkasten, Innenschub, Auszug, Müllauszug
- Hochschrank, Unterschrank, Oberschrank, Geräteschrank, Gerätenische, Tür, Front, Blende, Wange, Sockel, Boden
- Lack, Linoleum, Furnier, Massivholz, Melamin, Edelstahl, Stein, Keramik, Glas
- Arbeitsplatte, Ausschnitt, Bohrung, Aufkantung, Becken, Armatur
- Griff mit Hersteller (z. B. Armac Martin), Griffmulde, Fräsung
- Licht, LED, Lichtboden, Profil, Trafo, Elektro
- Sonderbau, Rundung, Gehrung
- Montage, Transport, Lieferung, Aufmaß, Reise, Unterkunft, Stunden, Entsorgung

Regeln:
- Ein Preis gehört nur dann zu einem Teil, wenn das Dokument ihn diesem Teil zuordnet. Steckt das Teil nur in einem Gesamtpreis, bleiben `einzelpreis` und `gesamtpreis` leer, und `im_buendel_von` nennt die Position.
- Auch ein Teil ohne eigenen Preis bekommt einen Eintrag: jeder Korpus, jeder Schubkasten, jede Front, jede Fräsung, jede Leistung. Ein Angebot mit nur einem Gesamtpreis hat trotzdem viele Preisatome.
- `preisart` ist `fest`, wenn das Dokument nichts anderes sagt.
- Bei Mehrpreis, Minderpreis, Alternative, Option und Variante: Schreibe den Betrag so, wie er dasteht. In `gegenueber` steht wörtlich, wogegen er gilt.
- Rechne keine Stückpreise aus und teile keine Summen auf.
- Jedes Atom steht zusätzlich in seiner Position unter `positionen`.

## Prüfen vor dem Speichern
- Zähle die Positionen im Dokument und die erfassten.
- Addiere die Gesamtpreise der festen Positionen und vergleiche mit dem Netto.
- Stimmt etwas nicht, lies die Stelle noch einmal.
- Prüfe die Datei mit `python3 -I -c "import json,sys; json.load(open(sys.argv[1]))" DATEI`.

## Antwort
Antworte kurz: je Angebot doc_id, Anbieter, Netto, Positionen im Dokument und erfasst, Anzahl Preisatome, Summenprüfung, Unsicherheiten.
