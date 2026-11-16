# Dritte Runde: Teile für die Ansicht einer Tabelle (Archetyp Stash). Runs inside bau.py (exec).
# Alle als Vorschlag (neu). Werte nur aus Tokens; Bildplatz aus Mail (HTMLEngine .alfa-blocked).

comp(55, "Bildplatz", "Bildplatz", "aus Mail: .alfa-blocked · Sources/Mail/Logic/HTMLEngine.swift:191", "neu · Form aus Mail übernommen", 760, 260,
     '<div style="width: {{v.breite}}"><div class="{{v.kl}}">{{v.text}}</div></div>',
     json.dumps([
         {"cap": "Kachel · 4:3 (ratio.imageTile)", "kl": "bildplatz", "text": "Bild", "breite": "200px"},
         {"cap": "Zeile · 24", "kl": "bildplatz klein", "text": "", "breite": "24px"},
         {"cap": "Marke · 28 rund", "kl": "bildplatz marke", "text": "", "breite": "28px"},
     ]),
     "return { kl: 'bildplatz ' + (p.art || ''), text: p.art ? '' : (p.text ?? 'Bild'), breite: p.art === 'klein' ? 'var(--size-chipHeight)' : p.art === 'marke' ? 'var(--size-symbolSize)' : '100%' };",
     notiz="Steht, wo ein Bild noch fehlt oder nicht geladen ist. Streifen 135° in well und Grund, Breite imageTileStripe 8, Radius notice. Dieselbe Form wie das blockierte Bild im Lesebogen.")

zelle = ('<sc-if value="{{c.bild}}"><div class="td {{c.kl}}">' + imp("K55-Bildplatz", nr="{{nein}}", art="klein") + '</div></sc-if>'
         '<sc-if value="{{c.istext}}"><div class="td {{c.kl}}"><sc-if value="{{c.ca}}"><span class="herkunft">≈</span></sc-if>{{c.text}}</div></sc-if>')
tab_body = ('<div class="tabelle" style="width: {{v.breite}}"><div class="tr kopf"><sc-for list="{{v.spalten}}" as="s"><div class="th {{s.kl}}">{{s.t}}</div></sc-for></div>'
            '<sc-for list="{{v.zeilen}}" as="z"><div class="tr {{z.kl}}"><sc-for list="{{z.zellen}}" as="c">' + zelle + '</sc-for></div></sc-for></div>')
tab_fn = """const mk = (spalten, zeilen) => ({ spalten: spalten.map((s) => ({ t: s.t, kl: (s.r ? 'rechts' : '') + (s.eng ? ' eng' : '') + (s.h ? ' haupt' : '') })),
  zeilen: zeilen.map((z) => ({ kl: z.sel ? 'sel' : '', zellen: z.c.map((c, i) => { const rand = (i === 0 ? ' anfang' : '') + (i === z.c.length - 1 ? ' ende' : '');
    return c === '#bild' ? { bild: true, kl: 'bildzelle' + rand } : { istext: true, text: String(c).replace(/^≈ /, ''), ca: String(c).startsWith('≈ '), kl: (spalten[i].r ? 'rechts' : '') + (spalten[i].dim ? ' dim' : '') + (spalten[i].eng ? ' eng' : '') + rand }; }) })) });"""
comp(50, "Tabelle", "Tabelle", "neu · Zeile 36 wie LaneRow · Stash heute: ItemTableView.swift", "neu", 960, 380,
     tab_body,
     "(function () { " + tab_fn + " const sp = [{ t: '', eng: true }, { t: 'Kennung', dim: true, eng: true }, { t: 'Titel', h: true }, { t: 'Gruppe', dim: true }, { t: 'Menge', r: true, eng: true }, { t: 'Status', dim: true, eng: true }];"
     " return [Object.assign(mk(sp, [{ c: ['#bild', '[K-001]', '[Titel]', '[Gruppe]', '12', 'Aktiv'] }, { c: ['#bild', '[K-002]', '[Titel]', '[Gruppe]', '≈ 16', 'Aktiv'], sel: true }, { c: ['#bild', '[K-003]', '[Titel]', '[Gruppe]', '4', 'Entwurf'] }]), { cap: 'Ruhe · gewählt (inverse) · Hover · ≈ geschätzt', breite: '640px' })]; })()",
     tab_fn + " return Object.assign(mk(p.spalten || [], p.zeilen || []), { breite: '100%' });",
     notiz="Spalten kommen aus Feldern mit Rolle, nicht aus dem Code. Kopf small inkTertiary, Zeile rowHeight 36, Haarlinie line, Auswahl inverse mit Radius row an den Enden, Zahlen tabular. Hover hover.")

bk_body = ('<div class="{{v.kl}}" style="width: {{v.breite}}">' + imp("K55-Bildplatz", nr="{{nein}}") +
           '<span class="titel">{{v.titel}}</span><span class="meta"><span>{{v.meta}}</span><span class="spacer"></span><span><sc-if value="{{v.ca}}"><span class="herkunft">≈</span></sc-if>{{v.menge}}</span></span></div>')
comp(51, "Bildkachel", "Bildkachel", "neu · Grund well wie SettingsTile · Stash heute: ItemTilesView.swift", "neu", 960, 360,
     bk_body,
     json.dumps([
         {"cap": "Ruhe", "kl": "bildkachel", "titel": "[Titel über höchstens zwei Zeilen]", "meta": "[Kennung] · [Gruppe]", "menge": "12", "breite": "200px"},
         {"cap": "gewählt · Ring (size.selectionRingWidth)", "kl": "bildkachel sel", "titel": "[Titel]", "meta": "[Kennung] · [Gruppe]", "menge": "16", "ca": True, "breite": "200px"},
         {"cap": "hover", "kl": "bildkachel hover", "titel": "[Titel]", "meta": "[Kennung]", "menge": "", "breite": "200px"},
     ]),
     "return { kl: 'bildkachel' + (p.sel ? ' sel' : ''), titel: p.titel, meta: p.meta, menge: p.menge || '', ca: !!p.ca, breite: '100%' };",
     notiz="Auf Bildflächen ist die Auswahl ein Ring in ink (2), keine inverse Fläche, damit das Bild sichtbar bleibt. Menge nur, wenn ein Feld die Rolle Menge trägt.")

comp(52, "Kennzahl", "Kennzahl", "neu · Fläche well wie SettingsTile", "neu", 760, 220,
     '<div class="{{v.kl}}" style="width: 136px"><span class="was">{{v.was}}</span><span class="zahl">{{v.zahl}}</span></div>',
     json.dumps([{"cap": "Ruhe", "kl": "kennzahl", "was": "Einträge", "zahl": "1.284"},
                 {"cap": "Achtung (nur Wort in signal)", "kl": "kennzahl achtung", "was": "Prüfen", "zahl": "9"}]),
     "return { kl: 'kennzahl' + (p.achtung ? ' achtung' : ''), was: p.was, zahl: p.zahl };",
     notiz="Für die Übersicht ohne Auswahl. Zählt Rollen, nicht Fachfelder: Einträge, Entwurf, Ohne Bild, Prüfen; Menge-Zahlen nur mit Rolle Menge.")

comp(53, "Herkunft", "Herkunft einer Zahl", "neu · Stash heute: „Menge gesichert“, Konfidenz", "neu", 620, 200,
     '<span style="font-variant-numeric: tabular-nums"><sc-if value="{{v.ca}}"><span class="herkunft">≈</span></sc-if>{{v.text}} <sc-if value="{{v.bsp}}"><span class="beispiel">Beispiel</span></sc-if></span>',
     json.dumps([{"cap": "gezählt", "text": "16 Satz"}, {"cap": "geschätzt", "ca": True, "text": "16 Satz"}, {"cap": "Beispieldaten", "text": "[Korb]", "bsp": True}]),
     "return { text: p.text, ca: !!p.ca, bsp: !!p.bsp };",
     notiz="Ein Zeichen für die ganze App, auch für Aufmaß in Draws (gemessen, von Hand, erkannt).")

pz_body = ('<div class="{{v.kl}}" style="width: {{v.breite}}"><span class="art">{{v.art}}</span>' + imp("K55-Bildplatz", nr="{{nein}}", art="klein") +
           '<span class="was"><span class="t">{{v.titel}}</span><span class="d">{{v.detail}}</span></span></div>')
comp(54, "Pruefzeile", "Prüfzeile", "neu · Stash heute: Import-Vorschau InventoryStore.preview, Abgleich SourceRows.diff", "neu", 760, 300,
     pz_body,
     json.dumps([
         {"cap": "neu", "kl": "pruefzeile", "art": "Neu", "titel": "[Titel]", "detail": "als Entwurf", "breite": "360px"},
         {"cap": "aktualisiert", "kl": "pruefzeile", "art": "Aktualisiert", "titel": "[Titel]", "detail": "Menge 2 → 6", "breite": "360px"},
         {"cap": "Konflikt", "kl": "pruefzeile konflikt", "art": "Konflikt", "titel": "[Titel]", "detail": "Titel weicht ab", "breite": "360px"},
     ]),
     "return { kl: 'pruefzeile' + (p.konflikt ? ' konflikt' : ''), art: p.art, titel: p.titel, detail: p.detail, breite: '100%' };",
     notiz="Import, Scan, Abgleich und Vorschlag des Assistenten zeigen erst diese Zeilen, dann Übernehmen (accent) oder Verwerfen (plain). Konflikt als einziger Fall in signal.")
