# Etagen. Runs inside bau.py (exec), uses imp(), HEAD, TAIL, write(), BOARDS, STAND, FONT.

ETAGEN_LAGE = {}
WW, WH = 1800, 1130  # Fenster laut Maßblatt, Abzug Build 1012
BAND = 48


def band(art, text):
    farbe = "#2f5fd0" if art == "ABZUG" else "#b4580a"
    return (f'<div style="height: {BAND}px; display: flex; align-items: center; gap: 14px; padding: 0 16px; background: var(--color-ground); border-bottom: 1px solid var(--color-line)">'
            f'<span style="font: 600 12px/1 ui-monospace, Menlo, monospace; color: #ffffff; background: {farbe}; padding: 6px 8px; border-radius: 4px; letter-spacing: 0.04em">{art}</span>'
            f'<span style="font-size: 13px; color: var(--color-inkSecondary)">{text}</span></div>')


def nr(n, stil="top: 6px; left: 6px"):
    return f'<span class="k-nr" style="{stil}">{n}</span>'


def bahn(kl, kopf, inhalt, unten="", istil=""):
    return (f'<div class="bahn {kl} k-box">{nr("K27", "top: 4px; left: 50%")}{kopf}'
            f'<div class="inhalt" style="{istil}">{inhalt}</div>{unten}</div>')


GRIFF = f'<div class="griff k-box">{nr("K28", "top: 40%; left: 0")}</div>'


def fenster(links, mitte, rechts):
    return (f'<div class="fenster k-box" style="width: {WW}px; height: {WH}px">{nr("K26", "top: 4px; left: 4px")}'
            f'<div class="blob-ort">{K("K29-Blob")}</div><div class="sync">{nr("K26", "top: -10px; left: -10px")}<span class="ring">AB</span></div>'
            f'<div class="bahnen">{links}{GRIFF}{mitte}{GRIFF}{rechts}</div></div>')


def etage(file, title, page, inhalt, w, h, lage, daten_js="{}"):
    props = {"look": {"editor": "enum", "options": ["light", "lightGray", "dark"], "default": "light"},
             "nummern": {"editor": "boolean", "default": True},
             "$preview": {"width": w, "height": h}}
    script = ("class Component extends DCLogic {\n  renderVals() {\n    const p = this.props;\n"
              f"    const D = {daten_js};\n"
              "    return Object.assign({ look: p.look ?? 'light', aus: (p.nummern ?? true) ? '' : 'k-aus', ja: true, nein: false }, D);\n  }\n}")
    markup = f'<div class="alfa {{{{aus}}}}" data-look="{{{{look}}}}" style="width: {w}px; height: {h}px; display: flex; flex-direction: column; background: var(--color-ground)">{inhalt}</div>\n'
    write(file, HEAD.format(title=title, font=FONT) + markup + TAIL.format(props=json.dumps(props, ensure_ascii=False), script=script))
    BOARDS[file] = (page, w, h, title)
    ETAGEN_LAGE[file] = lage


def K(comp, **a):
    return imp(comp, **a)


def kopf(titel=None, knoepfe="{{kMin}}"):
    a = {"knoepfe": knoepfe}
    if titel:
        a["titel"] = titel
    return K("K05-Bahnkopf", **a)


def liste(n, items_hole, as_, body, stil="display: flex; flex-direction: column"):
    return f'<div style="{stil}"><sc-for list="{{{{{items_hole}}}}}" as="{as_}">{body}</sc-for></div>'


# ─────────── Einstellungen · Abzug ───────────
zeilen_links = liste(0, "gruppen", "g", K("K04-Bahnzeile", icon="{{g.icon}}", label="{{g.label}}", sel="{{g.sel}}"), "display: flex; flex-direction: column; padding: var(--spacing-step8)")
kacheln = liste(0, "kacheln", "t", K("K32-Kachel", dienst="{{t.d}}", sub="Nicht verbunden"), "display: grid; grid-template-columns: repeat(auto-fill, minmax(var(--size-settingsTileMinWidth), 1fr)); gap: var(--spacing-step8)")
mitte_e = ('<div style="display: flex; flex-direction: column; gap: var(--spacing-step12); padding: var(--spacing-step8)">' + kacheln +
           '<div style="display: flex; flex-direction: column; gap: var(--spacing-step8)">' + K("K31-Abschnittstitel", art="gruppe", text="Schlüssel") +
           '<div style="display: grid; grid-template-columns: repeat(auto-fill, minmax(var(--size-settingsTileMinWidth), 1fr)); gap: var(--spacing-step8)">' + K("K32-Kachel", dienst="schluessel", titel="Schlüssel-Inventar", buchstabe="S") + '</div></div></div>')
rechts_e = ('<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{kLink}}", ende="{{kEnde}}") +
            '<div class="karte-inhalt">' + K("K33-Detailkopf", dienst="google") +
            K("K30-Einstellzeile", label="Zustand", status="notConnected", statusLabel="Nicht verbunden") +
            K("K30-Einstellzeile", label="", knopf="Verbinden", knopfArt="accent") +
            K("K30-Einstellzeile", label="Anmeldung", wert="Anmeldung im Browser · persönlich", linie="{{nein}}") + '</div></div>')
etage("E-Einstellungen.dc.html", "Einstellungen · Abzug", "einstellungen",
      band("ABZUG", f"Einstellungen · Code-Stand {STAND} · App/Settings · Startbild: Verbindungen, Google offen · Fenster 1800 × 1130 wie im Abzug Build 1012")
      + fenster(bahn("rest", kopf(), zeilen_links), bahn("mitte", kopf("Integrationen", "{{kMitte}}"), mitte_e), bahn("rest", "", rechts_e)),
      WW, WH + BAND, (0, 0),
      """{
      kMin: [{ icon: 'minus', art: 'ring', help: 'Einstellungen falten' }],
      kMitte: [{ icon: 'expand', art: 'ring', help: 'Integrationen groß' }, { icon: 'minus', art: 'ring', help: 'Integrationen falten' }],
      kLink: [{ icon: 'link', art: 'fill second' }],
      kEnde: [{ sep: true }, { icon: 'minus', art: 'fill second' }],
      gruppen: [{ icon: 'person', label: 'Ich' }, { icon: 'building', label: 'Firma' }, { icon: 'folder', label: 'Dateiordner' }, { icon: 'plug', label: 'Verbindungen', sel: true }, { icon: 'system', label: 'Schutz und System' }],
      kacheln: [{ d: 'google' }, { d: 'mailaccounts' }, { d: 'clickup' }, { d: 'clockodo' }, { d: 'claude' }, { d: 'airtable' }, { d: 'sevdesk' }, { d: 'dhl' }]
    }""")

# ─────────── Mail · Abzug ───────────
ordner = ('<div style="display: flex; flex-direction: column; padding: var(--spacing-step8)">' + liste(0, "ordner", "o", K("K04-Bahnzeile", icon="{{o.icon}}", label="{{o.label}}", sel="{{o.sel}}", count="{{o.count}}", countTon="{{o.ton}}"))
          + K("K31-Abschnittstitel", art="bahn", text="Labels") + liste(0, "labels", "o", K("K04-Bahnzeile", icon="{{o.icon}}", label="{{o.label}}")) + '</div>')
deck = K("K40-Stapel", konto="[Kontoname]", karten="{{konten}}")
zeilen_m = liste(0, "post", "r", K("K42-Eingangszeile", mark="{{r.mark}}", absender="{{r.wer}}", datum="{{r.datum}}", betreff="[Betreff]", vorschau="[Vorschau der Nachricht, höchstens zwei Zeilen]", neu="{{r.neu}}", sel="{{r.sel}}", trenner="{{r.trenner}}", faden="{{r.faden}}", markiert="{{r.markiert}}", anhaenge="{{r.anhaenge}}"),
                 "display: flex; flex-direction: column; padding: var(--spacing-step8)")
karte_vorn = ('<div class="card lack k-box" style="position: absolute; left: 0; right: 0; top: 96px; bottom: 0; display: flex; flex-direction: column">' + nr("K21", "top: -8px; left: auto; right: 12px") +
              K("K20-Kartenkopf", mark="EF", titel="[Absender]", meta="[adresse@domain]", knoepfe="{{kKarte}}") +
              '<div class="cardbody" style="display: flex; flex-direction: column">' + K("K44-Empfaenger", wer="[Name]", mehr="und 2 weitere") +
              K("K43-Lesebogen", betreff="[Betreff]", eintraege="{{eintrag}}", anhaenge="{{dateien}}") + '</div>' +
              K("K25-Befehlskopf", haupt="{{kFussL}}", ende="{{kFussR}}", fuss="{{ja}}") + '</div>')
stapel = ('<div class="cardstack" style="flex: 1">' +
          K("K21-Karte", lack="{{ja}}", tiefe="2", mark="AB", titel="[Absender]", meta="Mo", knoepfe="{{kHinten}}", kst="height: 100%", stil="position: absolute; left: 0; right: 0; top: 8px; bottom: 0") +
          K("K21-Karte", lack="{{ja}}", tiefe="1", mark="CD", titel="[Absender]", meta="Gestern", knoepfe="{{kHinten}}", kst="height: 100%", stil="position: absolute; left: 0; right: 0; top: 52px; bottom: 0") +
          karte_vorn + '</div>')
rechts_m = '<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{kLesen}}", ende="{{kStapel}}") + stapel + '</div>'
etage("E-Mail.dc.html", "Mail · Abzug", "mail",
      band("ABZUG", f"Mail · Code-Stand {STAND} · App/Mail · Eingang, dritte Karte vorn · Ordner, Reihenfolge und Labels kommen vom Postfach: gelesen, nicht gebaut · Platzhalter statt Absender und Betreff")
      + fenster(bahn("mail-links", kopf("[Kontoname]"), ordner, deck), bahn("mitte", kopf("Eingang", "{{kListe}}"), zeilen_m), bahn("rest", "", rechts_m)),
      WW, WH + BAND, (0, 0),
      """{
      kMin: [{ icon: 'minus', art: 'ring' }],
      kListe: [{ icon: 'filter', art: 'ring' }, { icon: 'search', art: 'ring' }, { icon: 'grid', art: 'ring' }, { icon: 'expand', art: 'ring' }, { icon: 'minus', art: 'ring' }],
      kLesen: [{ icon: 'reply', art: 'fill second' }, { icon: 'replyAll', art: 'fill second' }, { icon: 'forward', art: 'fill second' }, { sep: true }, { icon: 'archive', art: 'fill second' }, { icon: 'trash', art: 'fill signal' }],
      kStapel: [{ sep: true }, { icon: 'grid', art: 'fill second' }, { icon: 'minus', art: 'fill second' }],
      kKarte: ['pin', 'close'],
      kHinten: ['close'],
      kFussL: [{ icon: 'print', art: 'fill second' }, { icon: 'export', art: 'fill second' }, { icon: 'folder', art: 'fill second' }],
      kFussR: [{ icon: 'more', art: 'fill second' }],
      ordner: [{ icon: 'inbox', label: 'Eingang', sel: true, count: '12', ton: 'onInverseSecondary' }, { icon: 'flag', label: 'Markiert' }, { icon: 'sent', label: 'Gesendet' }, { icon: 'docText', label: 'Entwürfe', count: '2', ton: 'inkTertiary' }, { icon: 'allMail', label: 'Alle' }, { icon: 'junk', label: 'Spam' }, { icon: 'trash', label: 'Papierkorb' }],
      labels: [{ icon: 'tag', label: '[Label A]' }, { icon: 'tag', label: '[Label B]' }, { icon: 'tag', label: '[Label C]' }],
      konten: [{ mark: 'AB', name: '[Konto 2]', alarm: true }, { mark: 'CD', name: '[Konto 3]' }],
      post: [
        { mark: 'AB', wer: '[Absender 1]', datum: '09:41', neu: true, trenner: true, faden: '3' },
        { mark: 'CD', wer: '[Absender 2]', datum: '08:15', neu: true },
        { mark: 'EF', wer: '[Absender 3]', datum: 'Gestern', sel: true, anhaenge: ['[Datei].pdf', '[Bild].jpg'] },
        { mark: 'GH', wer: '[Absender 4]', datum: 'Mo', trenner: true, markiert: true },
        { mark: 'IJ', wer: '[Absender 5]', datum: '12. Nov', trenner: true },
        { mark: 'KL', wer: '[Absender 6]', datum: '11. Nov' }
      ],
      eintrag: [{ wer: '[Absender 3]', datum: 'Gestern, 16:20', text: '[Text der Nachricht. Platzhalter ohne echten Inhalt.]', zitat: 'Zitat zeigen · 12 Zeilen' }],
      dateien: [{ name: '[Datei].pdf', groesse: '240 KB' }, { name: '[Bild].jpg', groesse: '1,2 MB' }]
    }""")

# ─────────── Stash · Entwurf ───────────
LEG = 380


def legende(titel, punkte):
    li = "".join(f'<li style="display: grid; grid-template-columns: 76px minmax(0, 1fr); gap: 8px; padding: 7px 0; border-bottom: 1px solid var(--color-line)">'
                 f'<span style="font: 600 11px/1.5 ui-monospace, Menlo, monospace; color: {"#b4580a" if "neu" in b else "#2f5fd0"}">{b}</span>'
                 f'<span style="font-size: 12px; line-height: 1.5; color: var(--color-inkSecondary)"><b style="color: var(--color-ink); font-weight: 500">{s}</b> · {e}</span></li>' for s, b, e in punkte)
    return (f'<div style="width: {LEG}px; flex: none; padding: 20px 20px 20px 24px; border-left: 1px solid var(--color-line); background: var(--color-ground); overflow: hidden">'
            f'<div class="k-cap" style="margin-bottom: 6px">Welches Bauteil trägt welche Stelle</div><div style="font-size: 15px; font-weight: 500; color: var(--color-ink); margin-bottom: 10px">{titel}</div>'
            f'<ul style="list-style: none; margin: 0; padding: 0">{li}</ul></div>')


links_s = ('<div style="display: flex; flex-direction: column; padding: var(--spacing-step8)">' + K("K04-Bahnzeile", icon="grid", label="Alle Artikel", sel="{{ja}}", count="1.284", countTon="onInverseSecondary") +
           K("K31-Abschnittstitel", text="Kategorien") + liste(0, "kategorien", "c", K("K04-Bahnzeile", icon="{{c.icon}}", label="{{c.label}}", count="{{c.n}}", countTon="inkTertiary")) +
           K("K31-Abschnittstitel", text="Körbe") + K("K04-Bahnzeile", icon="s.basket", label="[Korb A]", count="3", countTon="inkTertiary") +
           K("K31-Abschnittstitel", text="Projekte") + K("K04-Bahnzeile", icon="s.hammer", label="[Projekt A]", count="18", countTon="inkTertiary") +
           K("K04-Bahnzeile", icon="s.cart", label="Nachbestellung", count="0", countTon="inkTertiary") + K("K04-Bahnzeile", icon="inbox", label="Ausgaben", count="0", countTon="inkTertiary") + '</div>')
werkzeuge = K("K40-Stapel", kopf="Neuer Artikel", kopfIcon="plus", karten="{{werkzeuge}}")
artikel_liste = liste(0, "artikel", "a", K("K23-Nachrichtenzeile", bild="s.cpu", titel="[Bezeichnung]", wert="{{a.n}}", detail="#[Pos] · [Container]", trenner="{{a.trenner}}", sel="{{a.sel}}"), "display: flex; flex-direction: column; padding: var(--spacing-step8)")
artikel_kacheln = liste(0, "artikel", "a", K("K22-Kachel", bild="s.cpu", titel="[Artikel]", datum="{{a.n}}", betreff="[Bezeichnung]", vorschau="[Container] · [Kategorie]"), "display: grid; grid-template-columns: repeat(auto-fill, minmax(var(--size-overviewTileMinWidthMedium), 1fr)); gap: var(--spacing-step8); padding: var(--spacing-step8)")


def detail_zeilen(feld):
    def z(label, wert, linie=True):
        a = {"label": label}
        if feld:
            a["feld"] = wert
        else:
            a["wert"] = wert
        if not linie:
            a["linie"] = "{{nein}}"
        return K("K30-Einstellzeile", **a)
    return (K("K33-Detailkopf", bild="s.cpu", titel="[Bezeichnung]", use="#[Pos] · [Kategorie] › [Unterkategorie]", aktionen="{{kArtikel}}") +
            K("K31-Abschnittstitel", text="Bestand") + z("Menge", "12 Stk") + z("Mindestbestand", "4 Stk") + z("Sollbestand", "20 Stk", False) +
            K("K31-Abschnittstitel", text="Identifikation") + z("Artikelnummer", "[SKU]") + z("Hersteller", "[Hersteller]") + z("Typ / Modell", "[Typ]") + z("EAN", "[EAN]", False) +
            K("K31-Abschnittstitel", text="Elektrik") + z("Spannung", "[V]") + z("Nennstrom", "[A]", False))


stapel_s = ('<div class="cardstack" style="flex: 1">' +
            K("K21-Karte", lack="{{ja}}", tiefe="1", mark="#", titel="[Artikel B]", kst="height: 100%", stil="position: absolute; left: 0; right: 0; top: 8px; bottom: 0") +
            '<div class="card lack k-box" style="position: absolute; left: 0; right: 0; top: 52px; bottom: 0; display: flex; flex-direction: column">' + nr("K21", "top: -8px; left: auto; right: 12px") +
            K("K20-Kartenkopf", mark="#", titel="[Artikel A]", knoepfe="{{kKarte}}") + '<div class="cardbody" style="padding-top: var(--spacing-step4)">' + detail_zeilen(False) + '</div></div></div>')
rechts_a = '<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{leer}}", ende="{{kStapel}}") + stapel_s + '</div>'
rechts_b = '<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{leer}}", ende="{{kEnde}}") + '<div class="karte-inhalt" style="border-radius: 0">' + detail_zeilen(True) + K("K30-Einstellzeile", label="", knopf="Sichern", knopfArt="accent", linie="{{nein}}") + '</div></div>'
mitte_kopf = kopf("Alle Artikel", "{{kListe}}")
DATEN_S = """{
      kMin: [{ icon: 'minus', art: 'ring' }],
      kListe: [{ icon: 'filter', art: 'ring' }, { icon: 'search', art: 'ring' }, { icon: '__GRID__', art: '__GRIDART__' }, { icon: 'plus', art: 'ring' }, { icon: 'expand', art: 'ring' }, { icon: 'minus', art: 'ring' }],
      kStapel: [{ sep: true }, { icon: 'grid', art: 'fill second' }, { icon: 'minus', art: 'fill second' }],
      kEnde: [{ icon: 'minus', art: 'fill second' }],
      kKarte: ['close'],
      kArtikel: [{ icon: 'compose', art: 'ring' }, { icon: 's.basket', art: 'ring' }, { icon: 'trash', art: 'ring signal' }],
      leer: [],
      kategorien: [{ icon: 's.cpu', label: 'Elektronik', n: '412' }, { icon: 's.bolt.horizontal', label: 'Elektrotechnik', n: '238' }, { icon: 's.lightbulb', label: 'Lichttechnik', n: '96' }, { icon: 's.wrench.and.screwdriver', label: 'Werkzeug', n: '151' }, { icon: 'system', label: 'Befestigung', n: '203' }, { icon: 's.drop', label: 'Verbrauchsmaterial', n: '88' }, { icon: 's.shippingbox', label: 'Aufbewahrung', n: '96' }],
      werkzeuge: [{ icon: 's.barcode.viewfinder', name: 'Einlesen' }, { icon: 's.tray.and.arrow.down', name: 'Importieren' }, { icon: 's.square.and.arrow.up', name: 'Exportieren' }, { icon: 'folder', name: 'Ordner' }],
      artikel: [{ n: '12 Stk', trenner: true }, { n: '4 Stk', sel: true }, { n: '120 Stk', trenner: true }, { n: '1 Stk', trenner: true }, { n: '36 Stk', trenner: true }, { n: '8 Stk', trenner: true }, { n: '2 Stk', trenner: true }, { n: '50 Stk' }]
    }"""
LEG_A = [
    ("Links · Kopf", "K05", "Titel verborgen wie in Einstellungen"),
    ("Alle Artikel, Kategorien", "K04 + K01 s.*", "Stash-Symbole aus StashGlyph"),
    ("Gruppentitel", "K31", "ersetzt die eigenen Großbuchstaben aus SidebarView"),
    ("Werkzeuge unten", "K40 neu", "Stapel wie in Mail statt der Leiste im Bau 1012 (Neu, Einlesen, Importieren, Exportieren, Ordner); Marke mit Symbol"),
    ("Nachbestellung, Ausgaben", "K04", "Zeilen am Ende der Liste wie im Bau 1012"),
    ("Mitte · Kopf", "K05", "Unterzeile „x von y Artikeln“ fehlt im Kasten: neu nötig"),
    ("Listenzeile", "K23 + K02 neu", "Artikelbild als Marke"),
    ("Rechts · Kopf", "K25", "nur Stapel und Falten"),
    ("Kartenstapel", "K21 + K20", "Lack wie Mail"),
    ("Kopf im Detail", "K33 neu", "Bild, darunter runde Aktionen in eigener Zeile wie im Bau 1012. So bleibt der Name bei 280 Breite ganz"),
    ("Im Bau 1012, noch ohne Bauteil", "neu nötig", "Gruppenköpfe der Liste mit Zähler und Pfeil, Reiter Stamm · Bestand · Medien · Teile · Verlauf, Werteblöcke auf Fläche, Tags als Chips, Suchfeld als Pille, Ansichtsumschalter mit Symbolen, Übersicht mit Kennzahlen"),
    ("Abschnitte, Werte", "K31 + K30", "Felder aus ItemDetailView, StockTab"),
    ("Keine Treffer", "K16", "nicht gezeichnet"),
]
LEG_B = [
    ("Links", "wie Fassung A", "K05, K04, K31, K40 neu"),
    ("Mitte · Kopf", "K05", "Knopf Kacheln gewählt (K08 selected)"),
    ("Kachel", "K22 neu", "Artikelbild als Marke; Größe medium"),
    ("Rechts · Formular", "K25 + K30", "eine Karte, Wertfelder zum Tippen statt Stapel"),
    ("Kopf im Detail", "K33 neu", "Bild und runde Aktionen"),
    ("Sichern", "K07", "accent"),
]
frage = ('<div style="margin-top: 18px; padding: 12px 14px; border-radius: 8px; background: var(--color-well); font-size: 12px; line-height: 1.5; color: var(--color-inkSecondary)">'
         '<b style="color: var(--color-ink); font-weight: 500">Offen, entscheidet der Bauherr:</b> rechte Bahn als Stapel offener Karten wie in Mail (Fassung A) oder als Formular (Fassung B).</div>')
for name, mitte_inhalt, rechts, leg, lage, grid, gridart, titel in (
        ("E-Stash-Liste.dc.html", artikel_liste, rechts_a, LEG_A, (0, 0), "grid", "ring", "Fassung A · Liste, rechts Kartenstapel"),
        ("E-Stash-Kacheln.dc.html", artikel_kacheln, rechts_b, LEG_B, (0, WH + BAND + 160), "grid", "sel", "Fassung B · Kacheln, rechts Formular")):
    body = (band("ENTWURF", f"Stash · {titel} · nur aus Teilen des Kastens · Ist-Zustand in #18 · Zahlen sind Beispiele")
            + '<div style="display: flex; flex: 1; min-height: 0">'
            + '<div style="flex: none">' + fenster(bahn("rest", kopf(), links_s, werkzeuge), bahn("mitte", mitte_kopf, mitte_inhalt), bahn("rest", "", rechts)) + '</div>'
            + legende(titel, leg).replace("</ul></div>", "</ul>" + frage + "</div>") + '</div>')
    etage(name, "Stash · Entwurf · " + titel.split(" · ")[0], "stash", body, WW + LEG, WH + BAND, lage,
          DATEN_S.replace("__GRID__", grid).replace("__GRIDART__", gridart))


# ─────────── Mail · Schreiben · Abzug ───────────
karte_schreiben = ('<div class="card lack k-box" style="position: absolute; left: 0; right: 0; top: 96px; bottom: 0; display: flex; flex-direction: column">' + nr("K21", "top: -8px; left: auto; right: 12px") +
                   K("K20-Kartenkopf", icon="compose", titel="An [Name]", meta="Entwurf gesichert", knoepfe="{{kHinten}}") +
                   '<div class="cardbody" style="display: flex; flex-direction: column">' +
                   K("K45-Feldzeile", label="Von", von="[Name]", adresse="[adresse@domain]") +
                   K("K45-Feldzeile", label="An", platz="Name oder Adresse", eingabe="[Na", kopie="{{ja}}") +
                   '<div style="padding: 0 var(--spacing-step8) var(--spacing-step8)">' + liste(0, "vorschlaege", "s", K("K46-Vorschlag", wer="{{s.n}}", adresse="[adresse@domain]", tag="{{s.t}}")) + '</div>' +
                   K("K45-Feldzeile", label="Betreff", platz="Betreff", betreff="{{ja}}") +
                   K("K47-Schreibblatt", text="", signatur="[Name]\n[Zeile der Signatur]") + '</div>' +
                   K("K25-Befehlskopf", haupt="{{kFussS}}", ende="{{kFussSR}}", fuss="{{ja}}") + '</div>')
stapel_schreiben = ('<div class="cardstack" style="flex: 1">' +
                    K("K21-Karte", lack="{{ja}}", tiefe="2", icon="compose", mark="", titel="An [Name]", meta="[Betreff]", knoepfe="{{kHinten}}", kst="height: 100%", stil="position: absolute; left: 0; right: 0; top: 8px; bottom: 0") +
                    K("K21-Karte", lack="{{ja}}", tiefe="1", mark="AB", titel="[Absender]", meta="10:05", knoepfe="{{kHinten}}", kst="height: 100%", stil="position: absolute; left: 0; right: 0; top: 52px; bottom: 0") +
                    karte_schreiben + '</div>')
rechts_s = '<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{kEntwurf}}", ende="{{kStapel}}") + stapel_schreiben + '</div>'

etage("E-Mail-Schreiben.dc.html", "Mail · Schreiben · Abzug", "mail",
      band("ABZUG", f"Mail · Schreiben · Code-Stand {STAND} · App/Mail/DraftEditor · Entwurf vorn, Vorschläge offen · Platzhalter statt Namen")
      + fenster(bahn("mail-links", kopf("[Kontoname]"), ordner, deck), bahn("mitte", kopf("Eingang", "{{kListe}}"), zeilen_m), bahn("rest", "", rechts_s)),
      WW, WH + BAND, (0, WH + BAND + 160),
      """{
      kMin: [{ icon: 'minus', art: 'ring' }],
      kListe: [{ icon: 'filter', art: 'ring' }, { icon: 'search', art: 'ring' }, { icon: 'grid', art: 'ring' }, { icon: 'expand', art: 'ring' }, { icon: 'minus', art: 'ring' }],
      kLesen: [{ icon: 'reply', art: 'fill second' }, { icon: 'replyAll', art: 'fill second' }, { icon: 'forward', art: 'fill second' }, { sep: true }, { icon: 'archive', art: 'fill second' }, { icon: 'trash', art: 'fill signal' }],
      kStapel: [{ sep: true }, { icon: 'grid', art: 'fill second' }, { icon: 'minus', art: 'fill second' }],
      kKarte: ['pin', 'close'],
      kEntwurf: [{ icon: 'save', art: 'fill second' }, { icon: 'trash', art: 'fill signal' }],
      kFussS: [{ icon: 'attach', art: 'fill second' }, { icon: 'textSize', art: 'fill second' }],
      kFussSR: [{ icon: 'more', art: 'fill second' }, { text: 'Senden', glyph: 'send' }],
      vorschlaege: [{ n: '[Name 1]', t: 'Absender' }, { n: '[Name 2]', t: 'Kontakt' }],
      kHinten: ['close'],
      kFussL: [{ icon: 'print', art: 'fill second' }, { icon: 'export', art: 'fill second' }, { icon: 'folder', art: 'fill second' }],
      kFussR: [{ icon: 'more', art: 'fill second' }],
      ordner: [{ icon: 'inbox', label: 'Eingang', sel: true, count: '12', ton: 'onInverseSecondary' }, { icon: 'flag', label: 'Markiert' }, { icon: 'sent', label: 'Gesendet' }, { icon: 'docText', label: 'Entwürfe', count: '2', ton: 'inkTertiary' }, { icon: 'allMail', label: 'Alle' }, { icon: 'junk', label: 'Spam' }, { icon: 'trash', label: 'Papierkorb' }],
      labels: [{ icon: 'tag', label: '[Label A]' }, { icon: 'tag', label: '[Label B]' }, { icon: 'tag', label: '[Label C]' }],
      konten: [{ mark: 'AB', name: '[Konto 2]', alarm: true }, { mark: 'CD', name: '[Konto 3]' }],
      post: [
        { mark: 'AB', wer: '[Absender 1]', datum: '09:41', neu: true, trenner: true, faden: '3' },
        { mark: 'CD', wer: '[Absender 2]', datum: '08:15', neu: true },
        { mark: 'EF', wer: '[Absender 3]', datum: 'Gestern', sel: true, anhaenge: ['[Datei].pdf', '[Bild].jpg'] },
        { mark: 'GH', wer: '[Absender 4]', datum: 'Mo', trenner: true, markiert: true },
        { mark: 'IJ', wer: '[Absender 5]', datum: '12. Nov', trenner: true },
        { mark: 'KL', wer: '[Absender 6]', datum: '11. Nov' }
      ],
      eintrag: [{ wer: '[Absender 3]', datum: 'Gestern, 16:20', text: '[Text der Nachricht. Platzhalter ohne echten Inhalt.]', zitat: 'Zitat zeigen · 12 Zeilen' }],
      dateien: [{ name: '[Datei].pdf', groesse: '240 KB' }, { name: '[Bild].jpg', groesse: '1,2 MB' }]
    }""")
