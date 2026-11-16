# Seite „Familie“: ein Haus, alle Bereiche. Runs inside bau.py after atlas.py.
# Gerüste ohne Inhalt; Teil-Zuordnung von Hand nach Etagen, Bildern und Bauteil-Namen.

FW, FH = 1800, 1130


def balken(art):
    if art == "zeilen":
        return "".join('<i class="g-z"><b></b><b class="k"></b></i>' for _ in range(6))
    if art == "kacheln":
        return '<span class="g-kacheln">' + "".join("<i></i>" for _ in range(6)) + "</span>"
    if art == "tabelle":
        return '<i class="g-th"></i>' + "".join('<i class="g-tz"><b></b><b></b><b></b></i>' for _ in range(8))
    if art == "zeichnung":
        return '<i class="g-flaeche"></i><span class="g-chips"><i></i><i></i><i></i></span>'
    if art == "detail":
        return '<i class="g-hero"></i>' + "".join('<i class="g-z"><b></b><b class="k"></b></i>' for _ in range(4))
    return ""


def marke(k):
    return f'<span class="g-marke neu">{k[1:]}</span>' if k.startswith("!") else f'<span class="g-marke">{k}</span>'


def geruest(bereich, quelle, bahnen, abweichungen, referenz=False):
    lanes = "".join(
        f'<div class="g-bahn" style="flex: {b[3]}"><span class="g-titel">{b[0]}</span><span class="g-inhalt">{balken(b[2])}</span>'
        f'<span class="g-marken">{"".join(marke(k) for k in b[1])}</span></div>'
        for b in bahnen)
    ab = "".join(f'<li>{t}</li>' for t in abweichungen) or "<li class=ok>Referenz der Familie</li>"
    return (f'<div class="geruest{" ref" if referenz else ""}"><div class="g-kopf"><b>{bereich}</b><span>{quelle}</span></div>'
            f'<div class="g-fenster"><span class="g-blob"></span><span class="g-sync"></span><div class="g-bahnen">{lanes}</div></div>'
            f'<ul class="g-ab">{ab}</ul></div>')


BEREICHE = [
    ("Mail", "Abzug · Code", [("Postfach", ["K05", "K04", "K31", "K40"], "zeilen", 1), ("Eingang", ["K05", "K42", "K21", "K20"], "zeilen", 2), ("Lesen", ["K25", "K43", "K44"], "detail", 1.3)], [], True),
    ("Einstellungen", "Abzug · Code", [("Gruppen", ["K05", "K04", "K31"], "zeilen", 1), ("Verbindungen", ["K05", "K32"], "kacheln", 2), ("Detail", ["K25", "K33", "K30"], "detail", 1.3)], [], True),
    ("Stash · Lager", "Entwurf · Bau-Canvas", [("[Lager]", ["K05", "K04", "K10", "K31", "K40"], "zeilen", 1), ("Alle", ["K05", "!K50"], "tabelle", 2), ("Detail", ["K25", "K33", "K10", "K30"], "detail", 1.3)],
     ["Tabelle K50 als neues Teil der Mitte", "Reiter (K10) im Detail, sonst nirgends"]),
    ("Wissen", "Entwurf · Creative", [("Filter", ["K05", "K31", "K04", "K03"], "zeilen", 1), ("Atome", ["K05", "K11", "K12", "!Atomzeile"], "zeilen", 2), ("Detail", ["K33", "K30", "K07"], "detail", 1.3)],
     ["Rechts kein Befehlskopf (K25)", "Zeile mit Kennung und Chips: neues Teil oder K50?", "Belegstärke ist dieselbe Idee wie K53"]),
    ("Konfigurator", "Entwurf · Creative", [("Sammlung", ["K05", "K10", "K04"], "zeilen", 1), ("Zeichnung", ["K05", "K10", "K12", "!Zeichenfläche"], "zeichnung", 2), ("Prüfen", ["K05", "!Maßregler", "K30", "!Vorschlagskarte", "K50"], "detail", 1.3)],
     ["Maßregler fehlt im Kasten (CHEF 2910: stepper)", "Vorschlagskarte invers: dritte Fassung neben K46 und AssistantCard", "Zeichenfläche als neue Art der Mitte"]),
    ("Projekte", "Entwurf · CHEF 2910", [("Projekte", ["K05", "K04", "K03"], "zeilen", 1), ("Aktiv", ["K05", "K22"], "kacheln", 2), ("Detail", ["K25", "K33", "K34", "K02", "K07"], "detail", 1.3)],
     ["Infos als drei Spalten statt Einstellzeilen (K30)", "Marken mit Gruppenfarben", "Hauptaktion zweimal: oben und unten"]),
]

f1 = ('<div class="atlas"><div class="atlas-kopf"><span class="atlas-titel">Ein Haus, sechs Bereiche</span>'
      '<span class="atlas-satz">Jeder Bereich als Gerüst: drei Bahnen, darunter die Kurznummern der tragenden Teile. Orange: Teil fehlt im Kasten. Rot: Abweichung vom Haus.</span></div>'
      '<div class="g-raster">' + "".join(geruest(*b) for b in BEREICHE) + '</div></div>')
etage("F1-Ein-Haus.dc.html", "Familie · Ein Haus, sechs Bereiche", "familie", band("VERGLEICH", "Familienbogen · Gerüste ohne Inhalt, Zuordnung von Hand nach Etagen und Bildern") + f1, FW, FH, (0, 0))

# F2 · Referenzfenster mit den Nennern aus dem Atlas
NENNER = [("Fensterrand", "size.edge"), ("Fuge", "size.gutter"), ("Kopfhöhe", "size.headerHeight"), ("Zeilenhöhe", "size.rowHeight"),
          ("Radius Bahn", "radius.lane"), ("Radius Karte", "radius.card"), ("Radius Zeile", "radius.row"), ("Blob-Höhe", "size.blobHeight"),
          ("Auswahl", "color.light.inverse"), ("Signal", "color.light.signal"), ("Schrift", "typography.family.text"), ("Kurve", "motion.easing.standard")]
mx = {}
if os.environ.get("ATLAS_JSON") and os.path.exists(os.environ["ATLAS_JSON"]):
    for r in json.load(open(os.environ["ATLAS_JSON"]))["matrix"]:
        ab = sorted({i for i, v in r["werte"].items() if v and v["wert"] != (r["werte"].get("code") or {}).get("wert")})
        mx[r["rolle"]] = ((r["werte"].get("code") or {}).get("wert", "—"), "%d von %d" % tuple(r["anteil"]), ", ".join(ab))
zeilen = "".join(f'<div class="f-z"><span class="r">{rolle}</span><span class="w">{mx.get(rolle, ("—",))[0]}</span><code>{tok}</code>'
                 f'<span class="a">{mx.get(rolle, ("", ""))[1]}</span><span class="ab">{mx.get(rolle, ("", "", ""))[2]}</span></div>' for rolle, tok in NENNER)
fenster_ref = ('<div class="f-ref"><span class="f-blob"></span><span class="f-sync"></span>'
               '<div class="f-bahnen"><div class="f-bahn" style="width: var(--size-laneRestWidth)"><i class="f-kopf"></i><i class="f-zeile sel"></i><i class="f-zeile"></i><i class="f-zeile"></i></div>'
               '<span class="f-griff"></span><div class="f-bahn" style="flex: 1"><i class="f-kopf"></i><i class="f-zeile"></i><i class="f-zeile"></i><i class="f-karte"></i></div>'
               '<span class="f-griff"></span><div class="f-bahn" style="width: var(--size-laneRestWidth)"><i class="f-kopf"></i><i class="f-karte"></i></div></div>'
               '<span class="f-mass" style="left: 0; top: 70px; width: var(--size-edge)">16</span>'
               '<span class="f-mass v" style="left: 22px; top: 76px; height: var(--size-headerHeight)">44</span>'
               '<span class="f-mass v" style="left: 22px; top: 124px; height: var(--size-rowHeight)">36</span>'
               '<span class="f-mass" style="left: calc(var(--size-edge) + var(--size-laneRestWidth)); top: 300px; width: var(--size-gutter)">12</span>'
               '<span class="f-mass" style="left: calc(var(--size-edge) + var(--size-blobWidth) + 8px); top: 26px; width: 0; border: none">Blob 56 × 40</span></div>')
f2 = ('<div class="atlas"><div class="atlas-kopf"><span class="atlas-titel">Was alle teilen</span>'
      '<span class="atlas-satz">Ein Fenster nur aus den Nennern. Werte aus Resources/tokens.json, Anteil aus dem Atlas, rechts die Stände, die anders rechnen.</span></div>'
      '<div style="display: flex; gap: 32px; min-height: 0; flex: 1"><div style="flex: none; width: 980px; height: 680px; transform-origin: 0 0">' + fenster_ref + '</div>'
      '<div class="f-liste"><div class="f-z kopf"><span>Rolle</span><span>Code</span><span>Token</span><span>Anteil</span><span>anders</span></div>' + zeilen + '</div></div></div>')
etage("F2-Was-alle-teilen.dc.html", "Familie · Was alle teilen", "familie", band("VERGLEICH", "Familienbogen · Nenner aus dem Atlas, Referenz Code main") + f2, FW, FH, (FW + 160, 0))

# F3 · Ahnentafel
AHNEN = [
    ("K01", "Symbol", "Glyph", "Symbol", "—", "—", "ja"), ("K02", "Marke", "Mark", "PersonMark", "mark", "—", "—"),
    ("K03", "Zähler", "Counter", "—", "counter", "—", "ja"), ("K04", "Zeile in der Bahn", "LaneRow", "in Lane", "list-row", "Listenzeile 36", "ja"),
    ("K05", "Kopf der Bahn", "LaneHead", "in Lane", "lane-header", "Bahnkopf 44", "ja"), ("K07", "Textknopf", "TextButton", "TextButton", "text-button", "—", "ja"),
    ("K08", "Symbolknopf", "SymbolButton", "SymbolButton", "symbol-button", "Symbolknopf 28", "ja"), ("K09", "Schalter", "ToggleSwitch", "—", "toggle", "—", "—"),
    ("K10", "Segmente", "SegmentedControl", "—", "segmented-control", "—", "ja"), ("K11", "Eingabefeld", "InputField", "SearchField", "input-field", "Empfängerfeld 36", "ja"),
    ("K12", "Chip", "Chip", "Chip", "chip", "Chip 24", "ja"), ("K19", "Menü", "AnchoredMenu", "BlobMenu, TileMenu", "anchored-menu", "Menüzeile 28", "—"),
    ("K22", "Übersichtskachel", "OverviewTile", "HubTile", "overview-tile", "Übersichtskachel S/M/L", "—"), ("K23", "Nachrichtenzeile", "MessageRow", "MessageRow", "message-row", "—", "—"),
    ("K26–28", "Fenster, Bahn, Griff", "Frame, DeskLane, LaneHandle", "Shell, Lane, LaneHandle", "lane-content", "Griff 12 · 64/96", "ja"),
    ("K29", "Blob", "Blob", "Blob · Höhe 36", "—", "Blob 56 × 40, wach 124", "ja"), ("K30", "Einstellzeile", "SettingsRow", "—", "field-row", "Feldzeile 44", "ja"),
    ("K32", "Kachel", "SettingsTile", "HubTile", "settings-tile", "—", "—"), ("K33", "Kopf im Detail", "IntegrationHero", "ReadingPane", "—", "—", "ja"),
    ("K40", "Stapel", "AccountDeck", "—", "card-stack", "—", "—"), ("K43", "Lesebogen", "SheetDetail", "ReadingPane", "—", "Schreibblatt", "—"),
    ("K46", "Vorschlagszeile", "SuggestionRow", "AssistantCard", "assistant-card", "Vorschlagszeile 44", "Karte"),
    ("K50", "Tabelle", "RecordTable (neu)", "KanbanBoard?", "—", "—", "Zuschnitt"), ("K51", "Bildkachel", "RecordTile (neu)", "—", "image-tile", "—", "—"),
    ("neu", "Maßregler", "—", "—", "stepper", "—", "ja"), ("neu", "Zeichenfläche", "—", "—", "—", "—", "ja"),
]
ab_rot = {"Blob · Höhe 36", "KanbanBoard?", "Karte"}
kopf_f3 = '<div class="f3-z kopf"><span>Teil</span><span>Swift · Code</span><span>React · ALFA Interface</span><span>CHEF 2910</span><span>A3-Bögen</span><span>Creative</span><span>Vorbild</span></div>'
rows = ""
for k, wort, sw, re_, chef, a3, cr in AHNEN:
    zell = lambda v: f'<span class="{"rot" if v in ab_rot else ("leer" if v == "—" else "")}">{v}</span>'
    vorbild = "Swift" if sw != "—" and "(neu)" not in sw else ("Kasten-Vorschlag" if "(neu)" in sw else ("CHEF 2910" if chef != "—" else "Creative"))
    rows += f'<div class="f3-z"><span><b>{k}</b> {wort}</span>{zell(sw)}{zell(re_)}{zell(chef)}{zell(a3)}{zell(cr)}<span class="vb">{vorbild}</span></div>'
f3 = ('<div class="atlas"><div class="atlas-kopf"><span class="atlas-titel">Ahnentafel</span>'
      '<span class="atlas-satz">Wo jedes Teil schon vorkommt. Zuordnung von Hand nach Namen und Bild, nicht am Code jeder Fassung geprüft. Rot: weicht ab oder ist unsicher.</span></div>'
      '<div class="f3">' + kopf_f3 + rows + '</div></div>')
etage("F3-Ahnentafel.dc.html", "Familie · Ahnentafel", "familie", band("VERGLEICH", "Familienbogen · Herkunft der Teile") + f3, FW, FH, (0, FH + BAND + 160))
