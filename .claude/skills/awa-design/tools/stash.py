# Stash als Archetyp: derselbe Aufbau für Lager, Katalog, Kontakte. Runs inside bau.py after etagen.py.

ROLLEN_W = 380


def rollen(titel, zeilen, neu, frage=""):
    tr = "".join(f'<tr><td>{r}</td><td class="{"weg" if w else ""}">{t}</td></tr>' for r, t, w in zeilen)
    neu_li = "".join(f'<li style="margin: 0 0 4px">{n}</li>' for n in neu)
    f = (f'<div style="margin-top: 16px; padding: 12px 14px; border-radius: 8px; background: var(--color-well); font-size: 12px; line-height: 1.5; color: var(--color-inkSecondary)">{frage}</div>' if frage else "")
    return (f'<div style="width: {ROLLEN_W}px; flex: none; padding: 20px 20px 20px 24px; border-left: 1px solid var(--color-line); background: var(--color-ground); overflow: hidden">'
            f'<div class="k-cap" style="margin-bottom: 6px">Welches Feld trägt welche Rolle</div><div style="font-size: 15px; font-weight: 500; color: var(--color-ink); margin-bottom: 10px">{titel}</div>'
            f'<table class="rollen" style="width: 100%; border-collapse: collapse"><tbody>{tr}</tbody></table>'
            f'<div class="k-cap" style="margin: 16px 0 6px">Teile, die hier neu sind</div><ul style="margin: 0; padding-left: 16px; font-size: 12px; line-height: 1.5; color: var(--color-inkSecondary)">{neu_li}</ul>{f}</div>')


def ordnen():
    return '<div style="padding: var(--spacing-step8) var(--spacing-step8) 0">' + K("K10-Segmente", optionen="{{ordnen}}") + '</div>'


def gruppen(items_hole):
    return liste(0, items_hole, "g", K("K04-Bahnzeile", icon="{{g.icon}}", label="{{g.label}}", count="{{g.n}}", countTon="inkTertiary"))


def links(titel_zeilen):
    return ('<div style="display: flex; flex-direction: column; padding: var(--spacing-step8)">'
            + K("K04-Bahnzeile", icon="grid", label="Alle", sel="{{ja}}", count="{{alle}}", countTon="onInverseSecondary")
            + '</div>' + ordnen() + '<div style="display: flex; flex-direction: column; padding: 0 var(--spacing-step8) var(--spacing-step8)">' + titel_zeilen + '</div>')


def reiter():
    return '<div style="display: flex; justify-content: center; padding: var(--spacing-step4) 0 var(--spacing-step8)">' + K("K10-Segmente", optionen="{{reiter}}") + '</div>'


def zeilen(items_hole):
    return liste(0, items_hole, "r", K("K30-Einstellzeile", label="{{r.l}}", wert="{{r.w}}", feld="{{r.f}}", auswahl="{{r.a}}", linie="{{r.linie}}"))


MITTE_KNOEPFE = "[{ icon: 'search', art: 'ring' }, { icon: '__ANSICHT__', art: '__ANSICHTART__' }, { icon: 'plus', art: 'ring' }, { icon: 'expand', art: 'ring' }, { icon: 'minus', art: 'ring' }]"
NEU_GEMEINSAM = ["K05 Kopf mit Unterzeile „x von y“", "K10 als „Ordnen nach“ und als Reiter", "K53 Herkunft (≈) und „Beispiel“"]

# ─────────── 1 · Lager: alle Rollen ───────────
lager_links = links(K("K31-Abschnittstitel", art="bahn", text="Kategorie") + gruppen("gruppen")
                    + K("K31-Abschnittstitel", art="bahn", text="Körbe") + K("K04-Bahnzeile", icon="s.basket", label="[Korb]", count="3", countTon="inkTertiary")
                    + K("K31-Abschnittstitel", art="bahn", text="Projekte") + K("K04-Bahnzeile", icon="s.hammer", label="[Projekt]", count="18", countTon="inkTertiary")
                    + '<div style="height: var(--spacing-step8)"></div>'
                    + K("K04-Bahnzeile", icon="s.cart", label="Nachbestellung", count="2", countTon="inkTertiary")
                    + K("K04-Bahnzeile", icon="inbox", label="Ausgaben", count="0", countTon="inkTertiary"))
lager_mitte = '<div style="padding: 0 var(--spacing-step8)">' + K("K50-Tabelle", spalten="{{spalten}}", zeilen="{{zeilen}}") + '</div>'
lager_rechts = ('<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{leer}}", ende="{{kEnde}}") + '<div class="karte-inhalt">'
                + K("K33-Detailkopf", bild="s.shippingbox", titel="[Titel]", use="[K-002] · [Gruppe] · [Ort]", aktionen="{{kAktionen}}")
                + reiter() + K("K31-Abschnittstitel", text="Stamm") + zeilen("stamm") + K("K31-Abschnittstitel", text="Bestand") + zeilen("bestand") + '</div></div>')
etage("E-Stash-Lager.dc.html", "Stash · Archetyp · Lager", "stash",
      band("ENTWURF", "Stash als Ansicht einer Tabelle · Fall 1: Lager, alle Rollen · nur Familienteile und Vorschläge · Zahlen sind Beispiele")
      + '<div style="display: flex; flex: 1; min-height: 0"><div style="flex: none">'
      + fenster(bahn("rest", kopf("[Lager]"), lager_links, K("K40-Stapel", kopf="Neuer Eintrag", kopfIcon="plus", karten="{{werkzeuge}}")),
                bahn("mitte", K("K05-Bahnkopf", titel="Alle", sub="1.284 von 1.284", knoepfe="{{kMitte}}"), lager_mitte), bahn("rest", "", lager_rechts))
      + '</div>' + rollen("Fall 1 · Lager",
                          [("Titel", "Bezeichnung → Zeile, Kopf im Detail", False), ("Kennung", "Pos → Spalte, Scan, Abgleich", False), ("Bild", "Hauptbild → Bildplatz in Zeile und Kopf", False),
                           ("Gruppe", "Kategorie, Ort, Hersteller → Seitenleiste, „Ordnen nach“", False), ("Status", "Status → Spalte, Schnellfilter", False),
                           ("Menge", "Menge, Mindest, Soll → Reiter Bestand, Körbe, Projekte, Nachbestellung, Ausgaben", False),
                           ("Medien", "Bilder, Anhänge → Reiter Medien", False), ("Beziehung", "Beziehungen → Abschnitt im Reiter Stamm", False)],
                          NEU_GEMEINSAM + ["K50 Tabelle", "K55 Bildplatz (aus Mail)"],
                          "Die Detailansicht ist selbst das Formular (Weg A): Werte als Einstellzeilen, beim Klick Feld. Offen im Gespräch.") + '</div>',
      WW + ROLLEN_W, WH + BAND, (0, 0),
      """{
      kMin: [{ icon: 'minus', art: 'ring' }],
      kMitte: """ + MITTE_KNOEPFE.replace("__ANSICHT__", "grid").replace("__ANSICHTART__", "ring") + """,
      kEnde: [{ icon: 'minus', art: 'fill second' }],
      kAktionen: [{ icon: 's.basket', art: 'ring' }, { icon: 'compose', art: 'ring' }, { icon: 'trash', art: 'ring signal' }],
      leer: [],
      alle: '1.284',
      ordnen: ['Kategorie', 'Ort', 'Hersteller'],
      reiter: ['Stamm', 'Bestand', 'Medien', 'Verlauf'],
      gruppen: [{ icon: 's.cpu', label: '[Gruppe A]', n: '412' }, { icon: 's.bolt.horizontal', label: '[Gruppe B]', n: '238' }, { icon: 's.lightbulb', label: '[Gruppe C]', n: '96' }, { icon: 's.wrench.and.screwdriver', label: '[Gruppe D]', n: '151' }, { icon: 'tag', label: '[Gruppe ohne Symbol]', n: '12' }],
      werkzeuge: [{ icon: 's.barcode.viewfinder', name: 'Einlesen' }, { icon: 's.tray.and.arrow.down', name: 'Importieren' }, { icon: 's.square.and.arrow.up', name: 'Exportieren' }],
      spalten: [{ t: '', eng: true }, { t: 'Kennung', dim: true, eng: true }, { t: 'Titel', h: true }, { t: 'Gruppe', dim: true }, { t: 'Ort', dim: true }, { t: 'Menge', r: true, eng: true }, { t: 'Status', dim: true, eng: true }],
      zeilen: [
        { c: ['#bild', '[K-001]', '[Titel]', '[Gruppe A]', '[Ort 1]', '2', 'Aktiv'] },
        { c: ['#bild', '[K-002]', '[Titel]', '[Gruppe A]', '[Ort 1]', '≈ 16', 'Aktiv'], sel: true },
        { c: ['#bild', '[K-003]', '[Titel]', '[Gruppe B]', '[Ort 1]', '5', 'Aktiv'] },
        { c: ['#bild', '[K-004]', '[Titel]', '[Gruppe B]', '[Ort 2]', '1', 'Aktiv'] },
        { c: ['#bild', '[K-005]', '[Titel]', '[Gruppe C]', '[Ort 2]', '≈ 2', 'Aktiv'] },
        { c: ['#bild', '[K-006]', '[Titel]', '[Gruppe D]', '[Ort 2]', '4', 'Entwurf'] },
        { c: ['#bild', '[K-007]', '[Titel]', '[Gruppe D]', '[Ort 3]', '30', 'Aktiv'] },
        { c: ['#bild', '[K-008]', '[Titel]', '[Gruppe A]', '[Ort 3]', '1', 'Gesperrt'] },
        { c: ['#bild', '[K-009]', '[Titel]', '[Gruppe C]', '[Ort 4]', '40', 'Aktiv'] },
        { c: ['#bild', '[K-010]', '[Titel]', '[Gruppe B]', '[Ort 4]', '≈ 20', 'Aktiv'] }
      ],
      stamm: [{ l: 'Kennung', w: '[K-002]' }, { l: 'Titel', f: '[Titel]' }, { l: 'Gruppe', a: '[Gruppe A]' }, { l: 'Ort', a: '[Ort 1]' }, { l: 'Status', a: 'Aktiv', linie: false }],
      bestand: [{ l: 'Menge', w: '≈ 16 Satz' }, { l: 'Mindest', f: '4' }, { l: 'Soll', f: '20', linie: false }]
    }""")

# ─────────── 2 · Katalog: ohne Menge, Übersicht ohne Auswahl ───────────
kat_links = links(K("K31-Abschnittstitel", art="bahn", text="Hersteller") + gruppen("gruppen")
                  + K("K31-Abschnittstitel", art="bahn", text="Zusammenstellungen") + K("K04-Bahnzeile", icon="folder", label="[Zusammenstellung]", count="24", countTon="inkTertiary"))
kat_mitte = ('<div style="padding: var(--spacing-step8)"><div class="bildkacheln">'
             + '<sc-for list="{{kacheln}}" as="t">' + K("K51-Bildkachel", titel="[Titel über höchstens zwei Zeilen]", meta="{{t.m}}") + '</sc-for></div></div>')
kat_rechts = ('<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{leer}}", ende="{{kEnde}}") + '<div class="karte-inhalt">'
              + K("K33-Detailkopf", bild="gridS", titel="[Katalog]", use="[Quelle] · zuletzt abgeglichen [Zeit]")
              + K("K31-Abschnittstitel", text="Übersicht")
              + '<div class="kennzahlen" style="padding: 0 var(--spacing-step16)"><sc-for list="{{zahlen}}" as="z">' + K("K52-Kennzahl", was="{{z.w}}", zahl="{{z.z}}", achtung="{{z.a}}") + '</sc-for></div>'
              + K("K31-Abschnittstitel", text="Import · Vorschau")
              + '<div style="display: flex; flex-direction: column; gap: var(--spacing-step4); padding: 0 var(--spacing-step8)"><sc-for list="{{pruef}}" as="q">' + K("K54-Pruefzeile", art="{{q.a}}", titel="[Titel]", detail="{{q.d}}", konflikt="{{q.k}}") + '</sc-for></div>'
              + '<div style="display: flex; justify-content: flex-end; gap: var(--spacing-step8); padding: var(--spacing-step12) var(--spacing-step16)">' + K("K07-Textknopf", label="Verwerfen", art="plain") + K("K07-Textknopf", label="Übernehmen", art="accent") + '</div></div></div>')
etage("E-Stash-Katalog.dc.html", "Stash · Archetyp · Katalog", "stash",
      band("ENTWURF", "Stash als Ansicht einer Tabelle · Fall 2: Katalog, ohne Menge · nichts gewählt: Übersicht und Import rechts · Zahlen sind Beispiele")
      + '<div style="display: flex; flex: 1; min-height: 0"><div style="flex: none">'
      + fenster(bahn("rest", kopf("[Katalog]"), kat_links, K("K40-Stapel", kopf="Neuer Eintrag", kopfIcon="plus", karten="{{werkzeuge}}")),
                bahn("mitte", K("K05-Bahnkopf", titel="Alle", sub="48.210 von 48.210", knoepfe="{{kMitte}}"), kat_mitte), bahn("rest", "", kat_rechts))
      + '</div>' + rollen("Fall 2 · Katalog",
                          [("Titel", "Artikelname → Bildkachel, Kopf", False), ("Kennung", "Artikelnummer → Scan, Abgleich", False), ("Bild", "Bild aus Mediathek-Zuordnung → Bildkachel", False),
                           ("Gruppe", "Hersteller, Kategorie → Seitenleiste, „Ordnen nach“", False), ("Status", "Status → Kennzahlen", False),
                           ("Menge", "keine → Reiter Bestand, Körbe, Nachbestellung, Ausgaben entfallen", True),
                           ("Beziehung", "Zusammenstellungen sind Gruppen von Hand", False)],
                          NEU_GEMEINSAM + ["K51 Bildkachel, Auswahl als Ring", "K52 Kennzahl", "K54 Prüfzeile: erst prüfen, dann übernehmen"],
                          "Ohne Auswahl zeigt die rechte Bahn die Übersicht und offene Prüfungen. Die Kennzahlen zählen Rollen, keine Fachfelder.") + '</div>',
      WW + ROLLEN_W, WH + BAND, (0, WH + BAND + 160),
      """{
      kMin: [{ icon: 'minus', art: 'ring' }],
      kMitte: """ + MITTE_KNOEPFE.replace("__ANSICHT__", "grid").replace("__ANSICHTART__", "sel") + """,
      kEnde: [{ icon: 'minus', art: 'fill second' }],
      leer: [],
      alle: '48.210',
      ordnen: ['Hersteller', 'Kategorie'],
      gruppen: [{ icon: 'tag', label: '[Hersteller A]', n: '9.412' }, { icon: 'tag', label: '[Hersteller B]', n: '6.238' }, { icon: 'tag', label: '[Hersteller C]', n: '3.096' }, { icon: 'tag', label: '[Hersteller D]', n: '1.151' }],
      werkzeuge: [{ icon: 's.barcode.viewfinder', name: 'Einlesen' }, { icon: 's.tray.and.arrow.down', name: 'Importieren' }, { icon: 's.square.and.arrow.up', name: 'Exportieren' }],
      kacheln: [{ m: '[Nr.] · [Hersteller A]' }, { m: '[Nr.] · [Hersteller A]' }, { m: '[Nr.] · [Hersteller B]' }, { m: '[Nr.] · [Hersteller B]' }, { m: '[Nr.] · [Hersteller C]' }, { m: '[Nr.] · [Hersteller C]' }, { m: '[Nr.] · [Hersteller D]' }, { m: '[Nr.] · [Hersteller D]' }, { m: '[Nr.] · [Hersteller A]' }, { m: '[Nr.] · [Hersteller B]' }, { m: '[Nr.] · [Hersteller C]' }, { m: '[Nr.] · [Hersteller D]' }],
      zahlen: [{ w: 'Einträge', z: '48.210' }, { w: 'Ohne Bild', z: '1.906' }, { w: 'Entwurf', z: '12' }, { w: 'Prüfen', z: '3', a: true }],
      pruef: [{ a: 'Neu', d: 'als Entwurf' }, { a: 'Aktualisiert', d: 'Preis geändert' }, { a: 'Konflikt', d: 'Artikelnummer doppelt', k: true }]
    }""")

# ─────────── 3 · Kontakte: ohne Bild, ohne Menge ───────────
kon_links = links(K("K31-Abschnittstitel", art="bahn", text="Firma") + gruppen("gruppen")
                  + K("K31-Abschnittstitel", art="bahn", text="Gruppen") + K("K04-Bahnzeile", icon="people", label="[Gruppe von Hand]", count="7", countTon="inkTertiary"))
kon_mitte = liste(0, "kontakte", "c", K("K23-Nachrichtenzeile", mark="{{c.m}}", titel="[Name]", detail="[Firma] · [Ort]", trenner="{{c.t}}", sel="{{c.s}}"),
                  "display: flex; flex-direction: column; padding: var(--spacing-step8)")
kon_rechts = ('<div class="detailstapel">' + K("K25-Befehlskopf", haupt="{{leer}}", ende="{{kEnde}}") + '<div class="karte-inhalt">'
              + K("K33-Detailkopf", marke="EF", titel="[Name]", use="[Firma] · [Rolle]", aktionen="{{kAktionen}}")
              + reiter() + K("K31-Abschnittstitel", text="Stamm") + zeilen("stamm") + '</div></div>')
etage("E-Stash-Kontakte.dc.html", "Stash · Archetyp · Kontakte", "stash",
      band("ENTWURF", "Stash als Ansicht einer Tabelle · Fall 3: Kontakte, ohne Bild und Menge · nur Familienteile und Vorschläge")
      + '<div style="display: flex; flex: 1; min-height: 0"><div style="flex: none">'
      + fenster(bahn("rest", kopf("[Kontakte]"), kon_links, K("K40-Stapel", kopf="Neuer Kontakt", kopfIcon="personAdd", karten="{{werkzeuge}}")),
                bahn("mitte", K("K05-Bahnkopf", titel="Alle", sub="312 von 312", knoepfe="{{kMitte}}"), kon_mitte), bahn("rest", "", kon_rechts))
      + '</div>' + rollen("Fall 3 · Kontakte",
                          [("Titel", "Name → Zeile, Kopf", False), ("Kennung", "Adresse → Abgleich, Dubletten", False),
                           ("Bild", "keins → Marke mit Kürzel statt Bildplatz", True), ("Gruppe", "Firma, Ort → Seitenleiste, „Ordnen nach“", False),
                           ("Status", "keiner → keine Spalte, keine Schnellfilter", True), ("Menge", "keine → kein Bestand", True),
                           ("Beziehung", "Firma ↔ Person, Projekt → Reiter Beziehungen", False)],
                          NEU_GEMEINSAM + ["K23 Nachrichtenzeile trägt die Liste, wie in Einstellungen"],
                          "Ohne Bild trägt die Marke das Kürzel. Dieselbe Zeile wie bei Abschnitten in den Einstellungen und bei Absendern in Mail.") + '</div>',
      WW + ROLLEN_W, WH + BAND, (0, 2 * (WH + BAND + 160)),
      """{
      kMin: [{ icon: 'minus', art: 'ring' }],
      kMitte: """ + MITTE_KNOEPFE.replace("__ANSICHT__", "grid").replace("__ANSICHTART__", "ring") + """,
      kEnde: [{ icon: 'minus', art: 'fill second' }],
      kAktionen: [{ icon: 'envelope', art: 'ring' }, { icon: 'compose', art: 'ring' }, { icon: 'trash', art: 'ring signal' }],
      leer: [],
      alle: '312',
      ordnen: ['Firma', 'Ort'],
      reiter: ['Stamm', 'Beziehungen', 'Verlauf'],
      gruppen: [{ icon: 'building', label: '[Firma A]', n: '24' }, { icon: 'building', label: '[Firma B]', n: '11' }, { icon: 'building', label: '[Firma C]', n: '6' }],
      werkzeuge: [{ icon: 's.tray.and.arrow.down', name: 'Importieren' }, { icon: 's.square.and.arrow.up', name: 'Exportieren' }],
      kontakte: [{ m: 'AB', t: true }, { m: 'CD', t: false }, { m: 'EF', s: true }, { m: 'GH', t: true }, { m: 'IJ', t: true }, { m: 'KL', t: true }, { m: 'MN', t: true }, { m: 'OP' }],
      stamm: [{ l: 'Name', f: '[Name]' }, { l: 'E-Mail', f: '[adresse@domain]' }, { l: 'Telefon', f: '[Nummer]' }, { l: 'Firma', a: '[Firma A]' }, { l: 'Ort', f: '[Ort]', linie: false }]
    }""")
