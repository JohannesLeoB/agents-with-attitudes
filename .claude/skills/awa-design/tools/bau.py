"""Bau-Canvas: writes project/*.dc.html and project/canvas.json.
Only scaffolding is generated; every body and every variant is written out below by hand."""
import json, os, datetime, re

ROOT = os.environ.get("CANVAS_ROOT", os.path.join(os.getcwd(), "canvas", "project"))
STAND = "0dd4214"
FONT = "/_blob/894a96a803e336b3ecf24593f7f41803"
SYM = json.load(open(os.path.join(os.path.dirname(__file__), "symbole.json")))
SYMBOLE = dict(SYM["icon"]); SYMBOLE.update({"s." + k: v for k, v in SYM["stash"].items()})
LOGOS = {
    "google": {"url": "/_blob/fdd5e540944cf0aa16670d6e850ca85a", "art": "mark", "grund": "var(--color-sheet)", "name": "Google", "use": "Mail, Dateien, Kalender, Kontakte"},
    "mailaccounts": {"url": "/_blob/3dc676dbcd8ad4c935eabe145739de74", "art": "mark", "grund": "var(--color-sheet)", "name": "Mail-Konten", "use": "Mail"},
    "clickup": {"url": "/_blob/0517cff46c8ab5b3526db2439a312b6f", "art": "mark", "grund": "var(--color-sheet)", "name": "ClickUp", "use": "Aufgaben"},
    "clockodo": {"url": "/_blob/2ae35e1912dfff3a9faeba357fddedb0", "art": "full", "grund": "var(--color-clockodoBlue)", "name": "Clockodo", "use": "Zeiten"},
    "claude": {"url": "/_blob/586b35dd5e40febe6a1f21778ada31ad", "art": "full", "grund": "var(--color-claudeClay)", "name": "Claude", "use": "Assistent"},
    "airtable": {"url": "/_blob/4e1c66a829ae7d14956d27f12d98fd19", "art": "mark", "grund": "var(--color-sheet)", "name": "Airtable", "use": "Projekte"},
    "sevdesk": {"url": "/_blob/bcce81ee9606a191ddb4c59c1d7710fc", "art": "full", "grund": "var(--color-sevdeskRed)", "name": "sevDesk", "use": "Belege"},
    "dhl": {"url": "/_blob/19a4c96be30e02c8d2f8ca47c416c413", "art": "wide", "grund": "var(--color-dhlYellow)", "name": "DHL", "use": "Sendungen"},
}

HEAD = """<!doctype html>
<html lang="de">
<head>
<meta charset="utf-8">
<title>{title}</title>
<script src="./support.js"></script>
<link rel="stylesheet" href="kasten/werte.css">
<link rel="stylesheet" href="kasten/bauteile.css">
</head>
<body>
<x-dc>
<helmet>
<style>
@font-face {{ font-family: "Geist"; src: url("{font}") format("truetype"); font-weight: 100 900; font-style: normal; }}
body {{ margin: 0; }}
</style>
</helmet>
"""
TAIL = """</x-dc>
<script type="text/x-dc" data-dc-script data-props='{props}'>
{script}
</script>
</body>
</html>
"""

BOARDS = {}  # file -> (page, w, h, title)


def imp(comp, **attrs):
    """dc-import of a Kasten part as a nested instance."""
    a = ['drin="{{ja}}"']
    for k, v in attrs.items():
        k = re.sub(r"([A-Z])", lambda m: "-" + m.group(1).lower(), k.replace("_", "-"))  # HTML lowercases attribute names
        a.append(f'{k}="{v}"')
    return f'<dc-import name="{comp}" {" ".join(a)}></dc-import>'


def G(icon_hole, klein=None):
    extra = {"klein": klein} if klein else {}
    return imp("K01-Symbol", nr="{{nein}}", icon=icon_hole, **extra)


def comp(nr, slug, name, quelle, art, w, h, body, varianten, einzeln, zelle="", look_prop=True, notiz="", bb="auto"):
    """One Kasten part: a .dc.html that is its own sheet (standalone) and its single instance (imported)."""
    file = f"K{nr:02d}-{slug}"
    neu = "neu" if art.startswith("neu") else ""
    kopf = (f'<div class="k-bogenkopf"><span class="k-bogennr {neu}">K{nr:02d}</span><span class="k-bogenname">{name}</span>'
            f'<span class="k-bogenquelle">{quelle}</span><span class="k-art">{art}</span></div>')
    if notiz:
        kopf += f'<p class="k-cap" style="margin: -10px 0 18px; max-width: 760px">{notiz}</p>'
    markup = f"""<div class="{{{{wurzel}}}}" data-look="{{{{look}}}}" style="{{{{stil}}}}">
<sc-if value="{{{{bogen}}}}" hint-placeholder-val="{{{{ja}}}}">{kopf}</sc-if>
<div class="{{{{zellen}}}}">
<sc-for list="{{{{items}}}}" as="v" hint-placeholder-count="1">
<div class="{{{{zelleKl}}}}" style="{{{{v.zs}}}}">
<sc-if value="{{{{bogen}}}}"><div class="k-cap">{{{{v.cap}}}}</div></sc-if>
<div class="k-box {{{{v.dunkel}}}}">
<sc-if value="{{{{nr}}}}"><span class="k-nr {neu}">K{nr:02d}</span></sc-if>
<sc-if value="{{{{v.h.nrx}}}}"><span class="k-nr">{{{{v.nrx}}}}</span></sc-if>
{body}
</div>
</div>
</sc-for>
</div>
</div>
"""
    script = f"""class Component extends DCLogic {{
  renderVals() {{
    const p = this.props;
    const drin = !!p.drin;
    const S = {json.dumps(SYMBOLE)};
    const L = {json.dumps(LOGOS)};
    const V = {varianten};
    const E = (function (p) {{ {einzeln} }})(p);
    const flags = (x) => {{ const h = {{}}; Object.keys(x).forEach((k) => {{ const val = x[k]; h[k] = Array.isArray(val) ? val.length > 0 : !!val; }}); return h; }};
    const items = (drin ? [E] : V).map((x) => {{ const y = Object.assign({{ zs: drin ? '' : {json.dumps(zelle)}, dunkel: '', breite: drin ? '100%' : {json.dumps(bb)} }}, x); y.h = flags(y); return y; }});
    return {{
      wurzel: drin ? 'k-box k-drin' : 'alfa k-bogen',
      look: p.look ?? 'light',
      bogen: !drin,
      nr: drin && (p.nr ?? true),
      stil: p.stil ?? '',
      zellen: drin ? 'k-eins' : 'k-zellen',
      zelleKl: drin ? 'k-eins' : 'k-zelle',
      items: items,
      ja: true,
      nein: false
    }};
  }}
}}"""
    props = {"look": {"editor": "enum", "options": ["light", "lightGray", "dark"], "default": "light"},
             "$preview": {"width": w, "height": h}}
    write(file + ".dc.html", HEAD.format(title=f"K{nr:02d} {name}", font=FONT) + markup + TAIL.format(props=json.dumps(props, ensure_ascii=False), script=script))
    BOARDS[file + ".dc.html"] = ("kasten", w, h, f"K{nr:02d} {name}")


def write(name, text):
    path = os.path.join(ROOT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    open(path, "w").write(text)


# ═════════════ Kasten: Chrome ═════════════
sym_var = "Object.keys(S).map((k) => ({ cap: k, kl: 'glyph', d: S[k] }))"
comp(1, "Symbol", "Symbol", "Sources/Shell/Model/AreaDirectory.swift:128 · Sources/Stash/Model/StashGlyph.swift (s.*)", f"Abzug · {STAND}", 960, 900,
     '<svg class="{{v.kl}}" viewBox="0 0 16 16" aria-hidden="true"><path d="{{v.d}}"></path></svg>',
     sym_var,
     "return { kl: 'glyph ' + (p.klein || ''), d: S[p.icon] || '' };",
     zelle="width: 92px; align-items: flex-start",
     notiz="16er-Box, Strich 1.3 bei 14 px (SheetValues). klein: 12 px / 1.5, tiny: 10 px / 1.8. Namen mit s. sind von Stash selbst gezeichnet.")

comp(2, "Marke", "Marke", "Mark · Sources/Chrome/Components/LaneRow.swift:169", f"Abzug · {STAND} · Bild: neu", 820, 260,
     '<span class="{{v.kl}}"><sc-if value="{{v.h.icon}}">' + G("{{v.icon}}") + '</sc-if><sc-if value="{{v.h.text}}">{{v.text}}</sc-if></span>',
     json.dumps([
         {"cap": "rest", "kl": "mark", "text": "AB"},
         {"cap": "rest · Symbol", "kl": "mark", "icon": "person"},
         {"cap": "small", "kl": "mark small", "text": "AB"},
         {"cap": "filled", "kl": "mark filled", "text": "AB"},
         {"cap": "signal", "kl": "mark signal", "text": "AB"},
         {"cap": "inverted", "kl": "mark inv", "text": "AB", "dunkel": "k-dunkel"},
         {"cap": "NEU · Bild (Platzhalter für Artikelbild)", "kl": "mark bild", "icon": "s.cpu", "zs": "width: 200px"},
     ]),
     "return { kl: 'mark ' + (p.art || ''), text: p.text, icon: p.icon };")

comp(3, "Zaehler", "Zähler", "Counter · LaneRow.swift:216", f"Abzug · {STAND}", 520, 200,
     '<span class="{{v.kl}}" style="{{v.st}}">{{v.text}}</span>',
     json.dumps([{"cap": "ohne Ring", "kl": "counter", "text": "12"},
                 {"cap": "mit Ring", "kl": "counter ringed", "text": "+2"},
                 {"cap": "Ton signal", "kl": "counter", "text": "1", "st": "color: var(--color-signal)"}]),
     "return { kl: 'counter' + (p.ring ? ' ringed' : ''), text: p.text, st: p.ton ? 'color: var(--color-' + p.ton + ')' : '' };")

comp(4, "Bahnzeile", "Zeile in der Bahn", "LaneRow · LaneRow.swift:6", f"Abzug · {STAND}", 960, 300,
     '<div class="{{v.kl}}" style="{{v.st}}"><sc-if value="{{v.h.lvl}}"><span class="indent"></span></sc-if>'
     '<sc-if value="{{v.h.icon}}"><span class="mark">' + G("{{v.icon}}") + '</span></sc-if>'
     '<span class="label">{{v.label}}</span><sc-if value="{{v.h.count}}"><span class="counter" style="{{v.cst}}">{{v.count}}</span></sc-if></div>',
     json.dumps([
         {"cap": "rest", "kl": "lanerow", "icon": "inbox", "label": "Eingang", "zs": "width: 264px"},
         {"cap": "hover", "kl": "lanerow hover", "icon": "inbox", "label": "Eingang", "zs": "width: 264px"},
         {"cap": "selected · Zähler", "kl": "lanerow sel", "icon": "inbox", "label": "Eingang", "count": "12", "cst": "color: var(--color-onInverseSecondary)", "zs": "width: 264px"},
         {"cap": "Zähler signal", "kl": "lanerow", "icon": "plug", "label": "Verbindungen", "count": "1", "cst": "color: var(--color-signal)", "zs": "width: 264px"},
         {"cap": "Ebene 1 · ohne Symbol", "kl": "lanerow", "label": "Unterkategorie", "lvl": 1, "st": "--lvl: 1", "count": "4", "zs": "width: 264px"},
     ]),
     "return { kl: 'lanerow' + (p.sel ? ' sel' : ''), icon: p.icon, label: p.label, count: p.count, cst: p.countTon ? 'color: var(--color-' + p.countTon + ')' : '', lvl: p.ebene, st: p.ebene ? '--lvl: ' + p.ebene : '' };")

knopf_loop = ('<sc-for list="{{v.knoepfe}}" as="b">' + imp("K08-Symbolknopf", nr="{{nein}}", icon="{{b.icon}}", art="{{b.art}}", help="{{b.help}}") + '</sc-for>')
comp(5, "Bahnkopf", "Kopf der Bahn", "LaneHead + HeaderTitle · LaneRow.swift:63/89", f"Abzug · {STAND}", 960, 260,
     '<div class="{{v.kl}}"><sc-if value="{{v.h.title}}"><span class="{{v.tkl}}">{{v.title}}</span></sc-if><sc-if value="{{v.h.sub}}"><span class="headsub">{{v.sub}}</span></sc-if><sc-if value="{{v.h.leer}}"><span class="spacer"></span></sc-if>' + knopf_loop + '</div>',
     json.dumps([
         {"cap": "Liste · Titel und Knöpfe", "kl": "lanehead", "title": "Eingang", "knoepfe": [{"icon": "filter", "art": "ring"}, {"icon": "search", "art": "ring"}, {"icon": "expand", "art": "ring"}, {"icon": "minus", "art": "ring"}], "zs": "width: 420px; box-shadow: 0 0 0 1px var(--color-line)"},
         {"cap": "Titel verborgen · Falten", "kl": "lanehead", "leer": True, "knoepfe": [{"icon": "minus", "art": "ring"}], "zs": "width: 280px; box-shadow: 0 0 0 1px var(--color-line)"},
         {"cap": "NEU · mit Unterzeile", "kl": "lanehead", "title": "Alle", "tkl": "headtitle knapp", "sub": "75 von 75", "leer": True, "knoepfe": [{"icon": "search", "art": "ring"}, {"icon": "grid", "art": "ring"}], "zs": "width: 420px; box-shadow: 0 0 0 1px var(--color-line)"},
         {"cap": "gescrollt · Linie", "kl": "lanehead scrolled", "title": "Integrationen", "knoepfe": [{"icon": "expand", "art": "ring"}], "zs": "width: 280px; box-shadow: 0 0 0 1px var(--color-line)"},
     ]),
     "return { kl: 'lanehead' + (p.stapel ? ' stack' : '') + (p.gescrollt ? ' scrolled' : ''), title: p.titel, tkl: p.sub ? 'headtitle knapp' : 'headtitle', sub: p.sub, leer: !p.titel || !!p.sub, knoepfe: p.knoepfe || [] };",
     notiz="Knöpfe sind K08. Abstand 8, links 16, rechts 8, Höhe 44.")

comp(6, "Haarlinie", "Haarlinie", "Hairline · LaneRow.swift:106 · Trenner CommandHead MenuPanel.swift:270", f"Abzug · {STAND}", 520, 180,
     '<div class="{{v.kl}}"></div>',
     json.dumps([{"cap": "waagrecht", "kl": "hairline", "zs": "width: 200px"}, {"cap": "Trenner im Kopf", "kl": "hairline v"}]),
     "return { kl: 'hairline' + (p.senkrecht ? ' v' : '') };")

comp(7, "Textknopf", "Textknopf", "TextButton · TextButton.swift:21", f"Abzug · {STAND}", 960, 330,
     '<button class="{{v.kl}}" type="button"><sc-if value="{{v.h.icon}}">' + G("{{v.icon}}") + '</sc-if>{{v.label}}</button>',
     json.dumps([
         {"cap": "accent", "kl": "tbtn accent", "label": "Verbinden"},
         {"cap": "neutral", "kl": "tbtn", "label": "Konto hinzufügen"},
         {"cap": "neutral · hover", "kl": "tbtn hover", "label": "Konto hinzufügen"},
         {"cap": "signal", "kl": "tbtn signal", "label": "Trennen"},
         {"cap": "plain", "kl": "tbtn plain", "label": "Abbrechen"},
         {"cap": "quiet", "kl": "tbtn quiet", "label": "Mehr laden"},
         {"cap": "sheet", "kl": "tbtn sheet", "label": "Bilder laden"},
         {"cap": "inverse", "kl": "tbtn inverse", "label": "Rückgängig", "dunkel": "k-dunkel"},
         {"cap": "compact", "kl": "tbtn quiet compact", "label": "Überall"},
         {"cap": "mit Symbol", "kl": "tbtn accent glyphed", "icon": "filter", "label": "Ungelesen"},
         {"cap": "disabled", "kl": "tbtn accent off", "label": "Verbinden"},
     ]),
     "return { kl: 'tbtn ' + (p.art || '') + (p.icon ? ' glyphed' : '') + (p.kompakt ? ' compact' : '') + (p.aus ? ' off' : ''), icon: p.icon, label: p.label };")

comp(8, "Symbolknopf", "Symbolknopf", "SymbolButton · TextButton.swift:129", f"Abzug · {STAND}", 760, 220,
     '<button class="{{v.kl}}" type="button" aria-label="{{v.help}}">' + G("{{v.icon}}") + '</button>',
     json.dumps([
         {"cap": "rest · Ring", "kl": "sbtn ring", "icon": "search"},
         {"cap": "hover .ring", "kl": "sbtn ring hover", "icon": "search"},
         {"cap": "hover .fill", "kl": "sbtn fill second hover", "icon": "reply"},
         {"cap": "selected", "kl": "sbtn sel", "icon": "grid"},
         {"cap": "signal", "kl": "sbtn fill signal", "icon": "trash"},
         {"cap": "disabled", "kl": "sbtn ring off", "icon": "link"},
         {"cap": "Teller lane", "kl": "sbtn fill plate", "icon": "archive", "dunkel": "k-dunkel"},
     ]),
     "return { kl: 'sbtn ' + (p.art || 'ring'), icon: p.icon, help: p.help || p.icon };")

comp(9, "Schalter", "Schalter", "ToggleSwitch · InputField.swift:87", f"Abzug · {STAND}", 420, 180,
     '<button class="{{v.kl}}" type="button" aria-label="Schalter"></button>',
     json.dumps([{"cap": "aus", "kl": "toggle"}, {"cap": "an", "kl": "toggle on"}]),
     "return { kl: 'toggle' + (p.an ? ' on' : '') };")

comp(10, "Segmente", "Segmente", "SegmentedControl · InputField.swift:132", f"Abzug · {STAND}", 520, 180,
     '<div class="segments"><sc-for list="{{v.opts}}" as="o"><button class="{{o.kl}}" type="button">{{o.label}}</button></sc-for></div>',
     json.dumps([{"cap": "Erscheinung", "opts": [{"label": "Hell", "kl": ""}, {"label": "Dunkel", "kl": ""}, {"label": "Automatisch", "kl": "sel"}]}]),
     "return { opts: (p.optionen || []).map((o, i) => ({ label: o, kl: i === (p.wahl ?? 0) ? 'sel' : '' })) };")

comp(11, "Eingabefeld", "Eingabefeld", "InputField · InputField.swift:4", f"Abzug · {STAND}", 760, 200,
     '<label class="field"><input type="text" placeholder="{{v.ph}}" defaultValue="{{v.wert}}" aria-label="{{v.ph}}"><sc-if value="{{v.h.trail}}"><span class="trailing">'
     + imp("K07-Textknopf", nr="{{nein}}", label="{{v.trail}}", art="quiet", kompakt="{{ja}}") + '</span></sc-if></label>',
     json.dumps([{"cap": "leer", "ph": "In Eingang suchen", "zs": "width: 300px"},
                 {"cap": "mit Knopf hinten", "ph": "In Eingang suchen", "trail": "Nur Eingang", "zs": "width: 300px"}]),
     "return { ph: p.platzhalter || '', wert: p.wert || '', trail: p.hinten };")

comp(12, "Chip", "Chip", "Chip + AttachmentChip · Chip.swift:5/39", f"Abzug · {STAND}", 760, 200,
     '<span class="{{v.kl}}"><sc-if value="{{v.h.icon}}">' + G("{{v.icon}}", "small") + '</sc-if><span>{{v.name}}</span>'
     '<sc-if value="{{v.h.size}}"><span class="size">{{v.size}}</span></sc-if><sc-if value="{{v.h.x}}"><span class="x">' + G("close", "tiny") + '</span></sc-if></span>',
     json.dumps([
         {"cap": "Empfänger", "kl": "chip", "name": "[Name]", "x": True},
         {"cap": "Anhang", "kl": "chip att", "icon": "doc", "name": "[Datei].pdf", "size": "240 KB"},
         {"cap": "Anhang · entfernbar", "kl": "chip att removable", "icon": "doc", "name": "[Datei].pdf", "size": "240 KB", "x": True},
         {"cap": "Anhang · inverted", "kl": "chip att inv", "icon": "doc", "name": "[Datei].pdf", "dunkel": "k-dunkel"},
     ]),
     "return { kl: p.anhang ? 'chip att' + (p.x ? ' removable' : '') + (p.inv ? ' inv' : '') : 'chip', icon: p.anhang ? 'doc' : '', name: p.text, size: p.groesse, x: p.x };")

comp(13, "Aufklapper", "Aufklapper", "Disclosure · Chip.swift:172", f"Abzug · {STAND}", 520, 180,
     '<button class="{{v.kl}}" type="button"><span>{{v.label}}</span>' + G("chevron", "small") + '</button>',
     json.dumps([{"cap": "zu", "kl": "disclosure", "label": "Kategorien"}, {"cap": "offen · hover", "kl": "disclosure open hover", "label": "Kategorien"}]),
     "return { kl: 'disclosure' + (p.offen ? ' open' : ''), label: p.label };")

aktion_loop = ('<sc-if value="{{v.h.aktionen}}"><div class="actions"><sc-for list="{{v.aktionen}}" as="a">'
               + imp("K07-Textknopf", nr="{{nein}}", label="{{a.label}}", art="{{a.art}}") + '</sc-for></div></sc-if>')
comp(14, "Hinweis", "Hinweis", "Notice · Notice.swift:11", f"Abzug · {STAND}", 960, 360,
     '<div class="{{v.kl}}"><span class="sym">' + G("{{v.icon}}") + '</span><div class="body"><span class="title">{{v.title}}</span>'
     '<sc-if value="{{v.h.text}}"><span class="text">{{v.text}}</span></sc-if>' + aktion_loop + '</div></div>',
     json.dumps([
         {"cap": "failure", "kl": "notice failure", "icon": "alert", "title": "Fehler · [Grund]", "text": "Der Assistent bleibt aus, bis die Verbindung wieder steht.", "aktionen": [{"label": "Erneut verbinden", "art": "accent"}], "zs": "width: 300px"},
         {"cap": "success", "kl": "notice success", "icon": "check", "title": "Verbindung steht.", "zs": "width: 300px"},
         {"cap": "warning", "kl": "notice warning", "icon": "alert", "title": "Keine Verbindung", "text": "Die zuletzt geladenen Mails bleiben lesbar.", "zs": "width: 300px"},
         {"cap": "auf dem Bogen", "kl": "notice warning sheet", "icon": "alert", "title": "Externe Bilder blockiert", "text": "Beim Laden erfährt der Absender, dass die Mail geöffnet wurde.", "aktionen": [{"label": "Bilder laden", "art": "sheet"}], "zs": "width: 300px"},
     ]),
     "return { kl: 'notice ' + (p.art || 'warning') + (p.bogen ? ' sheet' : ''), icon: p.icon || (p.art === 'success' ? 'check' : 'alert'), title: p.titel, text: p.text, aktionen: p.aktionen || [] };")

comp(15, "Toast", "Toast", "ToastView · Notice.swift:72", f"Abzug · {STAND}", 620, 180,
     '<div class="toast"><sc-if value="{{v.h.fehler}}">' + G("alert") + '</sc-if><span>{{v.text}}</span><sc-if value="{{v.h.undo}}"><button class="undo" type="button">{{v.undo}}</button></sc-if></div>',
     json.dumps([{"cap": "mit Rückgängig", "text": "Archiviert", "undo": "Rückgängig"}, {"cap": "Fehler", "text": "Abgleich fehlgeschlagen.", "fehler": True}]),
     "return { text: p.text, undo: p.undo, fehler: p.fehler };")

comp(16, "Platzhalter", "Platzhalter", "ContentPlaceholder · Notice.swift:132", f"Abzug · {STAND}", 760, 300,
     '<div class="placeholder"><span class="sym"><sc-if value="{{v.h.laden}}"><span class="spinner gross"></span></sc-if><sc-if value="{{v.h.icon}}">' + G("{{v.icon}}") + '</sc-if></span>'
     '<sc-if value="{{v.h.title}}"><span class="title">{{v.title}}</span></sc-if><span class="text">{{v.text}}</span>'
     '<sc-if value="{{v.h.aktion}}">' + imp("K07-Textknopf", nr="{{nein}}", label="{{v.aktion}}", art="accent") + '</sc-if></div>',
     json.dumps([
         {"cap": "leer", "icon": "inbox", "text": "Keine Nachrichten im Eingang.", "aktion": "Neue Mail", "zs": "width: 300px"},
         {"cap": "laden", "laden": True, "title": "Nachrichten werden geladen", "text": "12 von 40", "zs": "width: 300px"},
     ]),
     "return { icon: p.icon, laden: p.laden, title: p.titel, text: p.text, aktion: p.aktion };")

comp(17, "Status", "Verbindungsstatus", "ConnectionStatus · ConfirmPill.swift:298", f"Abzug · {STAND}", 760, 180,
     '<span class="{{v.kl}}"><sc-if value="{{v.h.dreht}}"><span class="spinner"></span></sc-if><sc-if value="{{v.h.punkt}}"><span class="dot"></span></sc-if><span class="label">{{v.label}}</span></span>',
     json.dumps([
         {"cap": "connected", "kl": "status connected", "punkt": True, "label": "Verbunden"},
         {"cap": "connecting", "kl": "status", "dreht": True, "label": "Verbindet …"},
         {"cap": "notConnected", "kl": "status notConnected", "punkt": True, "label": "Nicht verbunden"},
         {"cap": "failed", "kl": "status failed", "punkt": True, "label": "Fehler"},
         {"cap": "unreadable", "kl": "status unreadable", "punkt": True, "label": "Schlüsselbund nicht lesbar"},
     ]),
     "const z = p.zustand || 'notConnected'; const dreht = z === 'connecting' || z === 'working'; return { kl: 'status ' + z, dreht: dreht, punkt: !dreht, label: p.label };",
     notiz="connecting: Bogen mit 12 px und Strich 1.3 statt Punkt (SheetValues.statusArcBox, iconStroke).")

comp(18, "Pille", "Bestätigungspille", "ConfirmPill · ConfirmPill.swift:12", f"Abzug · {STAND}", 960, 200,
     '<sc-if value="{{v.h.ruhe}}"><span class="confirm"><button class="inner" type="button">' + G("{{v.icon}}") + '{{v.label}}</button></span></sc-if>'
     '<sc-if value="{{v.h.frage}}"><span class="confirm ask"><span>{{v.frage}}</span><button class="inner" type="button">Nein</button><button class="yes" type="button">{{v.ja}}</button></span></sc-if>'
     '<sc-if value="{{v.h.lauf}}"><span class="confirm"><span class="run"><span class="spinner"></span>{{v.lauf}}</span></span></sc-if>',
     json.dumps([
         {"cap": "Ruhe", "ruhe": True, "icon": "trash", "label": "Entfernen"},
         {"cap": "Frage", "frage": "Konto entfernen?", "ja": "Entfernen"},
         {"cap": "läuft", "lauf": "Entfernt …"},
     ]),
     "return { ruhe: !p.frage && !p.lauf, icon: p.icon || 'trash', label: p.label, frage: p.frage, ja: p.ja, lauf: p.lauf };",
     notiz="Halten zum Bestätigen: Schrift löscht sich von links (confirm.eraseEdge 0.2, eraseBlur 0.6), Zittern ab 0.7. Nicht gezeichnet, nur Ruhebilder.")

comp(19, "Menue", "Menü", "AnchoredMenu + MenuRow · MenuPanel.swift:126/184", f"Abzug · {STAND}", 520, 300,
     '<div class="menu" style="width: 220px"><sc-for list="{{v.zeilen}}" as="z"><sc-if value="{{z.kopf}}"><div class="head">{{z.kopf}}</div></sc-if>'
     '<sc-if value="{{z.trenner}}"><div class="sep"></div></sc-if><sc-if value="{{z.label}}"><div class="{{z.kl}}"><span class="check">{{z.check}}</span><span class="label">{{z.label}}</span><span class="meta">{{z.meta}}</span></div></sc-if></sc-for></div>',
     json.dumps([{"cap": "Kopf, Zeilen, Trenner, hover, Gefahr", "zeilen": [
         {"kopf": "Beim Öffnen"}, {"label": "Mail", "check": "✓", "kl": "menurow"}, {"label": "Einstellungen", "kl": "menurow hover"},
         {"label": "Zuletzt offen", "kl": "menurow"}, {"trenner": True}, {"label": "Endgültig löschen", "kl": "menurow danger"}]}]),
     "return { zeilen: p.zeilen || [] };")

hk_loop = ('<sc-for list="{{v.knoepfe}}" as="b"><button class="hbtn" type="button" aria-label="{{b}}">' + G("{{b}}") + '</button></sc-for>')
comp(20, "Kartenkopf", "Kartenkopf", "CardHeader + CardHeadButton · CardFace.swift:111/150", f"Abzug · {STAND}", 760, 200,
     '<div class="cardhead"><span class="mark"><sc-if value="{{v.h.icon}}">' + G("{{v.icon}}") + '</sc-if>{{v.mark}}</span><span class="ctitle">{{v.title}}</span><sc-if value="{{v.h.meta}}"><span class="meta">{{v.meta}}</span></sc-if>' + hk_loop + '</div>',
     json.dumps([{"cap": "Entwurf · Symbol als Marke", "icon": "compose", "title": "An [Name]", "meta": "Entwurf gesichert", "knoepfe": ["close"], "zs": "width: 460px"},
         {"cap": "vorn · Anheften, Schließen", "mark": "AB", "title": "[Absender]", "meta": "[adresse@domain]", "knoepfe": ["pin", "close"], "zs": "width: 460px"}]),
     "return { mark: p.mark, icon: p.icon, title: p.titel, meta: p.meta, knoepfe: p.knoepfe || [] };",
     notiz="Marke mit Ring in Tinte × 0.22 (opacity.ringOnMark), Knöpfe 0.7 (SheetValues.closeOpacity), hover 1 mit Fläche hover.")

comp(21, "Karte", "Karte", "CardFace + lacquer · CardFace.swift:5/247", f"Abzug · {STAND}", 960, 420,
     '<div class="{{v.kl}}" style="{{v.kst}}">' + imp("K20-Kartenkopf", nr="{{nein}}", mark="{{v.mark}}", icon="{{v.icon}}", titel="{{v.title}}", meta="{{v.meta}}", knoepfe="{{v.knoepfe}}") + '</div>',
     json.dumps([
         {"cap": "vorn · flach", "kl": "card", "mark": "AB", "title": "[Karte vorn]", "kst": "width: 280px; height: 120px"},
         {"cap": "hinten · Tiefe 1–3 · flach", "kl": "card back d1", "mark": "CD", "title": "[Karte hinten]", "kst": "width: 280px"},
         {"cap": "vorn · Lack", "kl": "card lack", "mark": "AB", "title": "[Karte vorn]", "kst": "width: 280px; height: 120px"},
         {"cap": "hinten · Lack · Tiefe 2 · Schließen", "kl": "card lack back d2", "mark": "EF", "title": "[Karte hinten]", "kst": "width: 280px", "knoepfe": ["close"]},
         {"cap": "hinten · Lack · Tiefe 5", "kl": "card lack back d5", "mark": "GH", "title": "[Karte hinten]", "kst": "width: 280px"},
         {"cap": "hinten · hover", "kl": "card lack back d1 hover", "mark": "CD", "title": "[Karte hinten]", "kst": "width: 280px"},
     ]),
     "return { kl: 'card' + (p.lack ? ' lack' : '') + (p.tiefe ? ' back d' + p.tiefe : '') + (p.letzte ? ' last' : ''), kst: p.kst || '', mark: p.mark, icon: p.icon, title: p.titel, meta: p.meta, knoepfe: p.knoepfe || [] };",
     notiz="Hintere Karten zeigen nur den Kopf (K20). Lage im Stapel: erste Karte bei 8, jede der letzten drei +44, frühere +8 (Shell/Logic/TileGrid.swift:61). Vordere Karte mit Inhalt setzt die Etage aus .card und K20 zusammen.")

ov_cmds = '<div class="ovcmds"><sc-for list="{{v.cmds}}" as="c">' + imp("K08-Symbolknopf", nr="{{nein}}", icon="{{c}}", art="fill plate") + '</sc-for></div>'
comp(22, "Kachel", "Übersichtskachel", "OverviewTile · OverviewGrid.swift:88", f"Abzug · {STAND} · Bild: neu", 960, 300,
     '<div class="{{v.kl}}" style="width: {{v.breite}}"><div class="ovhead"><span class="{{v.markKl}}"><sc-if value="{{v.h.bildIcon}}">' + G("{{v.bildIcon}}") + '</sc-if>{{v.mark}}</span>'
     '<span class="ovtitle">{{v.title}}</span><span class="ovdate">{{v.date}}</span></div><div class="ovbody"><span class="ovsubject">{{v.subject}}</span><span class="ovpreview">{{v.preview}}</span></div>' + ov_cmds + '</div>',
     json.dumps([
         {"cap": "rest", "kl": "ovtile", "markKl": "mark", "mark": "AB", "title": "[Absender]", "date": "09:41", "subject": "[Betreff]", "preview": "[Vorschau, bis vier Zeilen]", "cmds": ["reply", "archive", "trash"]},
         {"cap": "hot", "kl": "ovtile hot", "markKl": "mark unread", "mark": "AB", "title": "[Absender]", "date": "09:41", "subject": "[Betreff]", "preview": "[Vorschau]", "cmds": ["reply", "archive", "trash"]},
         {"cap": "current", "kl": "ovtile current", "markKl": "mark", "mark": "AB", "title": "[Absender]", "date": "Gestern", "subject": "[Betreff]", "preview": "[Vorschau]", "cmds": []},
         {"cap": "NEU · Artikel mit Bild als Marke", "kl": "ovtile", "markKl": "mark bild", "bildIcon": "s.cpu", "title": "[Artikel]", "date": "12 Stk", "subject": "[Bezeichnung]", "preview": "[Container] · [Kategorie]", "cmds": []},
     ]),
     "return { kl: 'ovtile' + (p.hot ? ' hot' : ''), markKl: 'mark' + (p.bild ? ' bild' : '') + (p.neu ? ' unread' : ''), bildIcon: p.bild, mark: p.mark, title: p.titel, date: p.datum, subject: p.betreff, preview: p.vorschau, cmds: p.befehle || [] };", bb="232px")

comp(23, "Nachrichtenzeile", "Nachrichtenzeile", "MessageRow · LaneRow.swift:119 · SectionRow SettingsPane.swift:268", f"Abzug · {STAND} · Bild: neu", 960, 300,
     '<div class="{{v.kl}}" style="width: {{v.breite}}; {{v.st}}"><span class="{{v.markKl}}"><sc-if value="{{v.h.icon}}">' + G("{{v.icon}}") + '</sc-if>{{v.mark}}</span>'
     '<div class="content"><div style="display: flex; align-items: center; gap: var(--spacing-step8); height: var(--typography-lineHeight-notice)"><span style="flex: 1; min-width: 0; font-weight: var(--typography-weight-medium); white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{{v.title}}</span>'
     '<span style="font-size: var(--typography-size-small); color: var(--color-inkTertiary); font-variant-numeric: tabular-nums">{{v.wert}}</span></div>'
     '<span style="height: var(--typography-lineHeight-notice); color: var(--color-inkTertiary); white-space: nowrap; overflow: hidden; text-overflow: ellipsis">{{v.detail}}</span></div></div>',
     json.dumps([
         {"cap": "Abschnitt · rest", "kl": "msgrow", "markKl": "mark", "mark": "D", "title": "Darstellung", "wert": "Automatisch", "detail": "Erscheinung, Startansicht, App-Sperre"},
         {"cap": "Abschnitt · selected", "kl": "msgrow", "markKl": "mark inv", "mark": "S", "title": "System", "detail": "Version, Build, Datenbank", "st": "background: var(--color-inverse); color: var(--color-onInverse)"},
         {"cap": "NEU · Artikel mit Bild als Marke", "kl": "msgrow separated", "markKl": "mark bild", "icon": "s.cpu", "title": "[Bezeichnung]", "wert": "12 Stk", "detail": "#[Pos] · [Container]"},
     ]),
     "return { kl: 'msgrow' + (p.trenner ? ' separated' : ''), markKl: 'mark' + (p.bild ? ' bild' : '') + (p.sel ? ' inv' : ''), icon: p.bild || p.icon, mark: p.mark, title: p.titel, wert: p.wert, detail: p.detail, st: p.sel ? 'background: var(--color-inverse); color: var(--color-onInverse)' : '' };",
     notiz="Hülle für K42 Posteingangszeile und für Abschnittszeilen. Marke links, Inhalt oben 4, Zeile 12/8, Radius row.", bb="320px")

comp(24, "Markenleiste", "Markenleiste", "StripMarks · LaneRow.swift:264/286", f"Abzug · {STAND}", 420, 340,
     '<div class="strip" style="height: 240px; width: 56px; box-shadow: 0 0 0 1px var(--color-line); border-radius: var(--radius-lane)"><sc-for list="{{v.marken}}" as="m"><sc-if value="{{m.leer}}"><span class="spacer"></span></sc-if><sc-if value="{{m.text}}"><span class="{{m.kl}}">{{m.text}}</span></sc-if></sc-for></div>',
     json.dumps([{"cap": "gefaltete Bahn", "marken": [{"text": "E", "kl": "stripmark on"}, {"text": "G", "kl": "stripmark"}, {"text": "A", "kl": "stripmark dot"}, {"leer": True}, {"text": "+", "kl": "stripmark on"}]}]),
     "return { marken: p.marken || [] };")

def slot_loop(key):
    return (f'<sc-for list="{{{{v.{key}}}}}" as="b"><sc-if value="{{{{b.sep}}}}"><span class="hairline v"></span></sc-if><sc-if value="{{{{b.icon}}}}">'
            + imp("K08-Symbolknopf", nr="{{nein}}", icon="{{b.icon}}", art="{{b.art}}") + '</sc-if><sc-if value="{{b.text}}">' + imp("K07-Textknopf", nr="{{nein}}", label="{{b.text}}", art="accent", icon="{{b.glyph}}") + '</sc-if></sc-for>')
comp(25, "Befehlskopf", "Befehlskopf", "CommandHead · MenuPanel.swift:270 · Kartenfuß MessageCard.swift:197 · Mail: Sources/Mail/Logic/CommandEngine.swift", f"Abzug · {STAND}", 760, 320,
     '<div class="cmdhead" style="width: {{v.breite}}; {{v.fst}}"><div class="grp">' + slot_loop("haupt") + '</div><span class="spacer"></span><div class="grp">' + slot_loop("ende") + '</div></div>',
     json.dumps([
         {"cap": "Mail · Lesen", "breite": "420px", "fst": "box-shadow: 0 0 0 1px var(--color-line)", "haupt": [{"icon": "reply", "art": "fill second"}, {"icon": "replyAll", "art": "fill second"}, {"icon": "forward", "art": "fill second"}, {"sep": True}, {"icon": "archive", "art": "fill second"}, {"icon": "trash", "art": "fill signal"}], "ende": [{"sep": True}, {"icon": "grid", "art": "fill second"}, {"icon": "minus", "art": "fill second"}]},
         {"cap": "Einstellungen · Verbindung", "breite": "420px", "fst": "box-shadow: 0 0 0 1px var(--color-line)", "haupt": [{"icon": "link", "art": "fill second"}], "ende": [{"sep": True}, {"icon": "minus", "art": "fill second"}]},
         {"cap": "Kartenfuß · Linie oben", "breite": "420px", "fst": "box-shadow: inset 0 1px 0 var(--color-line), 0 0 0 1px var(--color-line)", "haupt": [{"icon": "print", "art": "fill second"}, {"icon": "export", "art": "fill second"}], "ende": [{"icon": "more", "art": "fill second"}]},
     ]),
     "return { breite: '100%', fst: p.fuss ? 'box-shadow: inset 0 1px 0 var(--color-line)' : '', haupt: p.haupt || [], ende: p.ende || [] };",
     notiz="Knöpfe sind K08 mit hover .fill, Ton inkSecondary oder signal. Was nicht passt, geht in „Mehr“. Der Kartenfuß hat dieselben Maße, Höhe size.footerHeight 44, Linie oben.")

# ═════════════ Kasten: Schale ═════════════
comp(26, "Schale", "Fenster, Bahn, Griff", "Frame.swift · AreaRules.swift:100-131 · DeskLane Frame.swift:145 · LaneHandle Frame.swift:232 · SyncButton Frame.swift:390", f"Abzug · {STAND} · Blob: nicht übertragen", 960, 420,
     '<sc-if value="{{v.h.oben}}"><div style="position: relative; width: 600px; height: 72px; background: var(--color-ground); box-shadow: 0 0 0 1px var(--color-line)"><div class="fenster" style="width: 100%; height: 100%"><div class="blob-ort">' + imp("K29-Blob", nr="{{nein}}") + '</div><div class="sync"><span class="ring">AB</span></div></div></div></sc-if>'
     '<sc-if value="{{v.h.bahn}}"><div style="display: flex; height: 220px; padding: 16px; background: var(--color-ground)"><div class="bahn rest"><div class="lanehead"><span class="headtitle">[Titel]</span></div></div><div class="{{v.griff}}"></div><div class="bahn rest" style="width: 120px"></div></div></sc-if>',
     json.dumps([
         {"cap": "K26 Fenster · obere Leiste: Blob (K29) in Ruhe, Sync-Knopf", "oben": True, "nrx": "K26"},
         {"cap": "K27 Bahn · K28 Griff in Ruhe", "bahn": True, "griff": "griff", "nrx": "K27 · K28"},
         {"cap": "K28 Griff · hover", "bahn": True, "griff": "griff hover", "nrx": "K28"},
     ]),
     "return {};",
     notiz="Bahnen beginnen bei edge + blobHeight + gutter = 68, Rand 16, Lücke 12. Etagen setzen Fenster, Bahn und Griff als Klassen .fenster, .bahn, .griff ein. Der Blob wandert frei und ist hier nur als Platz gezeichnet.")

# ═════════════ Kasten: Einstellungen ═════════════
rechts = ('<div class="rechts">'
          '<sc-if value="{{v.h.wert}}"><span class="{{v.wertKl}}">{{v.wert}}</span></sc-if>'
          '<sc-if value="{{v.h.feld}}"><input class="wertfeld" type="text" placeholder="{{v.feld}}" aria-label="{{v.label}}"></sc-if>'
          '<sc-if value="{{v.h.status}}">' + imp("K17-Status", nr="{{nein}}", zustand="{{v.status}}", label="{{v.statusLabel}}") + '</sc-if>'
          '<sc-if value="{{v.h.schalter}}">' + imp("K09-Schalter", nr="{{nein}}", an="{{v.an}}") + '</sc-if>'
          '<sc-if value="{{v.h.auswahl}}">' + imp("K34-Auswahlknopf", nr="{{nein}}", label="{{v.auswahl}}") + '</sc-if>'
          '<sc-if value="{{v.h.knopf}}">' + imp("K07-Textknopf", nr="{{nein}}", label="{{v.knopf}}", art="{{v.knopfArt}}") + '</sc-if>'
          '<sc-if value="{{v.h.pille}}">' + imp("K18-Pille", nr="{{nein}}", label="{{v.pille}}") + '</sc-if>'
          '</div>')
comp(30, "Einstellzeile", "Einstellzeile", "SettingsRow · App/Settings/SettingsRow.swift:7-162", f"Abzug · {STAND}", 960, 520,
     '<div class="{{v.kl}}"><div class="links"><span class="label">{{v.label}}</span><sc-if value="{{v.h.sub}}"><span class="sub">{{v.sub}}</span></sc-if></div>' + rechts + '</div>',
     json.dumps([
         {"cap": "Wert", "kl": "einstellzeile linie", "label": "Anmeldung", "wert": "Anmeldung im Browser · persönlich", "wertKl": "wert", "zs": "width: 420px"},
         {"cap": "leerer Wert · kompakt", "kl": "einstellzeile linie", "label": "Schlüssel", "wert": "Nicht eingetragen", "wertKl": "wert leer kompakt", "zs": "width: 420px"},
         {"cap": "mit Unterzeile · Status", "kl": "einstellzeile linie", "label": "Zustand", "sub": "Beim Anbieter geprüft · gerade eben", "status": "connected", "statusLabel": "Verbunden", "zs": "width: 420px"},
         {"cap": "Schalter", "kl": "einstellzeile linie", "label": "Anhänge lokal", "schalter": "an", "an": True, "zs": "width: 420px"},
         {"cap": "Auswahlknopf (K34)", "kl": "einstellzeile linie", "label": "Zeitraum", "auswahl": "90 Tage", "zs": "width: 420px"},
         {"cap": "Wertfeld", "kl": "einstellzeile linie", "label": "Name", "feld": "Nicht eingetragen", "zs": "width: 420px"},
         {"cap": "nur Knopf · ohne Linie", "kl": "einstellzeile", "label": "", "knopf": "Verbinden", "knopfArt": "accent", "zs": "width: 420px"},
         {"cap": "Pille", "kl": "einstellzeile", "label": "Konto entfernen", "pille": "Entfernen", "zs": "width: 420px"},
     ]),
     "return { kl: 'einstellzeile' + (p.linie === false ? '' : ' linie'), label: p.label || '', sub: p.sub, wert: p.wert, wertKl: 'wert' + (p.leer ? ' leer' : '') + (p.kompakt ? ' kompakt' : ''), feld: p.feld, status: p.status, statusLabel: p.statusLabel, schalter: p.schalter ? 'ja' : '', an: !!p.an, auswahl: p.auswahl, knopf: p.knopf, knopfArt: p.knopfArt || '', pille: p.pille };",
     notiz="Spalten: rechts höchstens 0.6 der Breite (ratio.fieldValueMax), links mindestens 96 (size.fieldLabelMinWidth). Linie innen 16 links und rechts.")

comp(31, "Abschnittstitel", "Abschnittstitel", "BlockHead · SettingsRow.swift:164 · BlockNote :178 · Kachelgruppe IntegrationList.swift:93", f"Abzug · {STAND}", 760, 260,
     '<div class="{{v.kl}}">{{v.text}}</div>',
     json.dumps([
         {"cap": "Abschnittstitel", "kl": "abschnittstitel", "text": "Abgleich", "zs": "width: 320px"},
         {"cap": "Notiz", "kl": "abschnittsnotiz", "text": "Für dieses Postfach gibt es keine Signatur.", "zs": "width: 320px"},
         {"cap": "Kachelgruppe", "kl": "kachelgruppe", "text": "Schlüssel", "zs": "width: 320px"},
         {"cap": "Überschrift in der Bahn (Mail: Labels, InboxLane.swift)", "kl": "bahnueberschrift", "text": "Labels", "zs": "width: 280px"},
     ]),
     "return { kl: p.art === 'notiz' ? 'abschnittsnotiz' : p.art === 'gruppe' ? 'kachelgruppe' : p.art === 'bahn' ? 'bahnueberschrift' : 'abschnittstitel', text: p.text };",
     notiz="Im Code heißt er BlockHead. Stash zeichnet seine Gruppen heute selbst: Großbuchstaben, Laufweite 0.6 (SidebarView.swift:153). Im Entwurf trägt K31 sie.")

kachel_body = ('<button class="{{v.kl}}" type="button"><span class="{{v.abKl}}" style="{{v.abSt}}"><sc-if value="{{v.h.logo}}"><img src="{{v.logo}}" alt="" style="{{v.logoSt}}"></sc-if>{{v.buchstabe}}</span>'
               '<span class="fuss"><span class="name">{{v.name}}</span><sc-if value="{{v.h.sub}}"><span class="{{v.subKl}}">{{v.sub}}</span></sc-if></span></button>')
kachel_fn = """const side = { full: '44px', wide: '36px', mark: '24px' };
const bau = (key, sub, sel, schlecht, cap) => { const l = L[key]; const o = { cap: cap, kl: 'kachel' + (sel ? ' sel' : ''), name: l ? l.name : key, sub: sub, subKl: 'sub' + (schlecht ? ' schlecht' : '') };
  if (l) { o.abKl = 'abzeichen logo'; o.abSt = '--logo-grund: ' + l.grund; o.logo = l.url; o.logoSt = 'width: ' + side[l.art] + '; height: ' + side[l.art] + '; object-fit: contain'; } else { o.abKl = 'abzeichen'; o.buchstabe = (p.buchstabe || key || '').slice(0, 1); }
  return o; };"""
comp(32, "Kachel", "Kachel", "SettingsTile · App/Settings/SettingsTile.swift:8-87, 218-231", f"Abzug · {STAND}", 960, 340,
     kachel_body,
     "(function () { const p = {}; " + kachel_fn + " return [bau('google', 'Nicht verbunden', false, false, 'rest · Logo .mark'), bau('claude', 'Verbunden', false, false, 'Logo .full · Grund claudeClay'), bau('dhl', 'Fehler', false, true, 'Logo .wide · schlecht'), Object.assign(bau('clockodo', 'Verbunden', true, false, 'selected'), {}), Object.assign(bau('Schlüssel-Inventar', '', false, false, 'ohne Logo'), { name: 'Schlüssel-Inventar' })].map((x) => Object.assign(x, { zs: 'width: 136px' })); })()",
     kachel_fn + " const o = bau(p.dienst, p.sub, p.sel, p.schlecht, ''); if (p.titel) o.name = p.titel; return o;",
     notiz="Hover: 1 hoch, Schatten shadow.light.overviewHover, auch im Dunkeln. Gedrückt 0.98.")

aktionen_kopf = ('<sc-if value="{{v.h.aktionen}}"><span class="aktionen unten"><sc-for list="{{v.aktionen}}" as="a">' + imp("K08-Symbolknopf", nr="{{nein}}", icon="{{a.icon}}", art="{{a.art}}") + '</sc-for></span></sc-if>')
comp(33, "Detailkopf", "Kopf im Detail", "IntegrationHero · App/Settings/SettingsTile.swift:170-213", f"Abzug · {STAND} · Bild und Aktionen: neu", 960, 300,
     '<div class="detailkopf" style="width: {{v.breite}}"><span class="{{v.abKl}}" style="{{v.abSt}}"><sc-if value="{{v.h.logo}}"><img src="{{v.logo}}" alt="" style="{{v.logoSt}}"></sc-if>'
     '<sc-if value="{{v.h.bildIcon}}"><span style="display: flex; align-items: center; justify-content: center; width: 100%; height: 100%; color: var(--color-inkTertiary)">' + G("{{v.bildIcon}}") + '</span></sc-if>{{v.buchstabe}}</span>'
     '<span class="text"><span class="name">{{v.name}}</span><span class="use">{{v.use}}</span></span>' + aktionen_kopf + '</div>',
     "(function () { const side = { full: '56px', wide: '48px', mark: '32px' }; const g = L.google; return ["
     "{ cap: 'Integration · Logo', abKl: 'abzeichen logo', abSt: '--logo-grund: ' + g.grund, logo: g.url, logoSt: 'width: 32px; height: 32px; object-fit: contain', name: g.name, use: g.use },"
     "{ cap: 'ohne Logo', abKl: 'abzeichen', buchstabe: 'S', name: 'Schlüssel-Inventar', use: '' },"
     "{ cap: 'NEU · Artikel: Bild (Platzhalter), Aktionen als runde Knöpfe (K08) in eigener Zeile wie im Bau 1012', abKl: 'abzeichen', bildIcon: 's.cpu', name: '[Bezeichnung]', use: '#[Pos] · [Kategorie] › [Unterkategorie]', aktionen: [{ icon: 'compose', art: 'ring' }, { icon: 's.basket', art: 'ring' }, { icon: 'trash', art: 'ring signal' }] }"
     "]; })()",
     "const side = { full: '56px', wide: '48px', mark: '32px' }; const l = L[p.dienst]; if (l) return { abKl: 'abzeichen logo', abSt: '--logo-grund: ' + l.grund, logo: l.url, logoSt: 'width: ' + side[l.art] + '; height: ' + side[l.art] + '; object-fit: contain', name: l.name, use: l.use, aktionen: p.aktionen || [] }; return { abKl: 'abzeichen', bildIcon: p.bild, buchstabe: p.marke || (p.bild ? '' : (p.titel || '').slice(0, 1)), name: p.titel, use: p.use, aktionen: p.aktionen || [] };",
     notiz="Der Befehlskopf darüber ist K25. Neu für Stash: ein Bild im Abzeichen und Aktionen als K08 rechts im Kopf. Beides gibt es in Einstellungen nicht.", bb="420px")

comp(34, "Auswahlknopf", "Auswahlknopf", "ChoiceButton · App/Settings/SettingsRow.swift:109-138", f"Abzug · {STAND}", 520, 180,
     '<button class="auswahl" type="button">{{v.label}}' + G("chevron", "small") + '</button>',
     json.dumps([{"cap": "Ruhe", "label": "Alle 15 Minuten"}]),
     "return { label: p.label };",
     notiz="Öffnet K19 Menü. Kein Hover, kein Druckbild.")

# ═════════════ Kasten: Mail ═════════════
umschlag = ('<svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true">'
            '<rect x="3" y="8.4" width="14" height="10" rx="2"></rect><rect x="3" y="6.2" width="14" height="10" rx="2"></rect><rect x="3" y="4" width="14" height="10" rx="2"></rect>'
            '<path d="{{v.lasche}}"></path></svg>')
deck_body = ('<div class="deck" style="{{v.dst}}">'
             '<sc-for list="{{v.karten}}" as="c"><div class="{{c.kl}}" style="{{c.st}}"><div style="position: absolute; left: 0; right: 0; bottom: 0"><div class="deckzeile">'
             '<sc-if value="{{c.zeichen}}"><span class="mark" style="position: relative">{{c.mark}}<sc-if value="{{c.alarm}}"><span class="alarm"></span></sc-if></span></sc-if>'
             '<sc-if value="{{c.icon}}"><span class="mark">' + G("{{c.icon}}") + '</span></sc-if><span class="name">{{c.name}}</span></div></div></div></sc-for>'
             '<div class="{{v.kopfKl}}" style="position: absolute; left: 0; right: 0; top: 0; z-index: 20"><div class="neu"><span class="mark">' + G("{{v.kopfIcon}}") + '</span><span class="name">{{v.kopfLabel}}</span></div>'
             '<span class="konto">{{v.konto}}</span><sc-if value="{{v.h.umschlag}}"><span class="umschlag">' + umschlag + '</span></sc-if></div></div>')
deck_fn = """const bau = (kopfLabel, kopfIcon, konto, karten, offen, cap, zs) => {
  const n = karten.length; const h = offen ? 44 * (n + 1) : 44;
  return { cap: cap, zs: zs || 'width: 280px', kopfLabel: kopfLabel, kopfIcon: kopfIcon, konto: konto, umschlag: n > 0 ? 'ja' : '',
    lasche: offen ? 'M4 5.4L10 1.2L16 5.4' : 'M4 5.4L10 9.6L16 5.4',
    kopfKl: 'deckkopf' + (offen ? ' offen' : ''), dst: 'height: ' + h + 'px',
    karten: karten.map((c, i) => ({ kl: 'deckkarte' + (i === n - 1 ? ' letzte' : '') + (i < 3 ? ' hell' : ''),
      st: 'position: absolute; left: 0; right: 0; top: 0; height: ' + (offen ? 44 * (i + 2) : 44) + 'px; z-index: ' + (n - i) + '; background: var(--stack-' + Math.min(i, 4) + '-surface); color: var(--stack-' + Math.min(i, 4) + '-ink)',
      mark: c.icon ? '' : c.mark, zeichen: !c.icon, icon: c.icon || '', name: c.name, alarm: !!c.alarm })) };
};"""
comp(40, "Stapel", "Stapel unten links", "AccountDeck · App/Mail/AccountDeck.swift · ComposeHead DraftEditor.swift:274", f"Abzug · {STAND} · mit Symbol: neu", 960, 380,
     deck_body,
     "(function () { const p = {}; " + deck_fn + " return ["
     "bau('Neue Mail', 'compose', '[Konto]', [{ mark: 'AB', name: '[Konto 2]', alarm: true }, { mark: 'CD', name: '[Konto 3]' }], true, 'offen · zwei weitere Konten · Alarm'),"
     "bau('Neue Mail', 'compose', '[Konto]', [{ mark: 'AB', name: '[Konto 2]' }, { mark: 'CD', name: '[Konto 3]' }], false, 'zu'),"
     "bau('Neuer Artikel', 'plus', '', [{ icon: 's.cart', name: 'Nachbestellung' }, { icon: 'inbox', name: 'Ausgaben' }, { icon: 's.barcode.viewfinder', name: 'Einlesen' }], true, 'NEU · Werkzeuge als Stapel, Marke mit Symbol')"
     "]; })()",
     deck_fn + " return bau(p.kopf || 'Neue Mail', p.kopfIcon || 'compose', p.konto || '', p.karten || [], p.offen !== false, '', '');",
     notiz="Zeile 44, Einzug radius.card − symbolSize/2 = 6, rechts 48 frei für den Umschlag. Karten hängen unter dem Kopf, unten gerundet, Lack mit Glanz unten, Naht und Wurf darunter (+8).")

comp(41, "Anhangzeile", "Anhang-Zeile", "AttachmentRow · App/Mail/ThreadItemRow.swift:388-449", f"Abzug · {STAND}", 760, 200,
     '<div class="{{v.kl}}" style="width: {{v.breite}}"><span class="sym">' + G("doc") + '</span><span class="name">{{v.name}}</span><span class="groesse">{{v.groesse}}</span><span class="spacer"></span>' + G("chevron", "small") + '</div>',
     json.dumps([{"cap": "Ruhe", "kl": "anhangzeile", "name": "[Datei].pdf", "groesse": "240 KB", "grund": ""},
                 {"cap": "hover", "kl": "anhangzeile hover", "name": "[Datei].pdf", "groesse": "240 KB", "grund": ""}]),
     "return { kl: 'anhangzeile', name: p.datei, groesse: p.groesse, grund: '' };",
     notiz="Steht auf dem Lesebogen (K43), Farben sheet*, in beiden Erscheinungen hell.", bb="360px")

eingang_body = ('<div class="{{v.kl}}" style="width: {{v.breite}}"><span class="mark">{{v.mark}}</span><div class="content">'
                '<div class="kopf"><span class="absender">{{v.absender}}</span><sc-if value="{{v.h.faden}}"><span class="counter" style="color: var(--t3)">{{v.faden}}</span></sc-if>'
                '<sc-if value="{{v.h.markiert}}"><span style="color: var(--t2)">' + G("flag", "small") + '</span></sc-if><span class="datum">{{v.datum}}</span></div>'
                '<span class="betreff">{{v.betreff}}</span><span class="vorschau">{{v.vorschau}}</span>'
                '<sc-if value="{{v.h.anhaenge}}"><div class="chips"><sc-for list="{{v.anhaenge}}" as="a">' + imp("K12-Chip", nr="{{nein}}", anhang="{{ja}}", text="{{a}}", inv="{{v.sel}}") + '</sc-for></div></sc-if></div></div>')
comp(42, "Eingangszeile", "Posteingangszeile", "InboxRow · App/Mail/InboxRow.swift · Hülle K23", f"Abzug · {STAND}", 960, 460,
     eingang_body,
     json.dumps([
         {"cap": "gelesen · Trenner", "kl": "msgrow eingang separated", "breite": "380px", "mark": "AB", "absender": "[Absender]", "datum": "09:41", "betreff": "[Betreff]", "vorschau": "[Vorschau, zwei Zeilen in leichter Schrift]"},
         {"cap": "ungelesen · Unterhaltung · markiert", "kl": "msgrow eingang neu", "breite": "380px", "mark": "CD", "absender": "[Absender]", "faden": "3", "markiert": True, "datum": "Gestern", "betreff": "[Betreff]", "vorschau": "[Vorschau]"},
         {"cap": "gewählt · Anhänge", "kl": "msgrow eingang sel", "sel": True, "breite": "380px", "mark": "EF", "absender": "[Absender]", "datum": "Mo", "betreff": "[Betreff]", "vorschau": "[Vorschau]", "anhaenge": ["[Datei].pdf", "[Bild].jpg"]},
         {"cap": "hover", "kl": "msgrow eingang hover", "breite": "380px", "mark": "GH", "absender": "[Absender]", "datum": "12. Nov", "betreff": "[Betreff]", "vorschau": "[Vorschau]"},
     ]),
     "return { kl: 'msgrow eingang' + (p.neu ? ' neu' : '') + (p.sel ? ' sel' : '') + (p.trenner ? ' separated' : ''), sel: !!p.sel, breite: '100%', mark: p.mark, absender: p.absender, faden: p.faden, markiert: p.markiert, datum: p.datum, betreff: p.betreff, vorschau: p.vorschau, anhaenge: p.anhaenge || [] };",
     notiz="Kopf und Betreff je 20 hoch (SheetValues.rowTextLine). Vorschau leicht (300), zwei Zeilen. Fahrt die Maus darüber, decken die Zeilenknöpfe Datum und Fahne ab (nicht gezeichnet).")

bogen_body = ('<div class="lesebogen" style="width: {{v.breite}}"><span class="betreff">{{v.betreff}}</span>'
              '<sc-for list="{{v.eintraege}}" as="e"><div class="eintrag"><div class="kopf"><span class="wer">{{e.wer}}</span><span class="datum">{{e.datum}}</span></div><span class="text">{{e.text}}</span><sc-if value="{{e.zitat}}"><span><button class="zitatknopf" type="button">{{e.zitat}}</button></span></sc-if></div></sc-for>'
              '<sc-if value="{{v.h.anhaenge}}"><div class="anhaenge"><sc-for list="{{v.anhaenge}}" as="a">' + imp("K41-Anhangzeile", nr="{{nein}}", datei="{{a.name}}", groesse="{{a.groesse}}") + '</sc-for></div></sc-if></div>')
comp(43, "Lesebogen", "Lesebogen", "SheetDetail + ThreadItemRow · App/Mail/StackLane.swift:239 · ThreadItemRow.swift:12", f"Abzug · {STAND}", 760, 420,
     bogen_body,
     json.dumps([{"cap": "Nachricht mit Anhängen", "breite": "440px", "betreff": "[Betreff]", "eintraege": [{"wer": "[Absender]", "datum": "Heute, 09:41", "text": "[Text der Nachricht. Zeilenhöhe 1.6 der Schrift.]", "zitat": "Zitat zeigen · 12 Zeilen"}], "anhaenge": [{"name": "[Datei].pdf", "groesse": "240 KB"}, {"name": "[Bild].jpg", "groesse": "1,2 MB"}]}]),
     "return { breite: 'auto', betreff: p.betreff, eintraege: p.eintraege || [], anhaenge: p.anhaenge || [] };")

comp(44, "Empfaenger", "Empfängerzeile", "RecipientDetail · App/Mail/RecipientEditor.swift:273-333", f"Abzug · {STAND}", 620, 180,
     '<div class="empfaenger" style="width: {{v.breite}}"><span class="lab">An</span><button class="disclosure" type="button" style="margin-left: 0"><span class="wer">{{v.wer}}</span><span class="mehr">{{v.mehr}}</span>' + G("chevron", "small") + '</button></div>',
     json.dumps([{"cap": "zu", "wer": "[Name]", "mehr": "und 2 weitere"}]),
     "return { wer: p.wer, mehr: p.mehr };", bb="380px")

# ═════════════ Übersicht ═════════════
TEILE = [
    ("K01", "Symbol", "Glyph", "Abzug"), ("K02", "Marke", "Mark", "Abzug · Bild neu"), ("K03", "Zähler", "Counter", "Abzug"),
    ("K04", "Zeile in der Bahn", "LaneRow", "Abzug"), ("K05", "Kopf der Bahn", "LaneHead", "Abzug · Unterzeile neu"), ("K06", "Haarlinie", "Hairline", "Abzug"),
    ("K07", "Textknopf", "TextButton", "Abzug"), ("K08", "Symbolknopf", "SymbolButton", "Abzug"), ("K09", "Schalter", "ToggleSwitch", "Abzug"),
    ("K10", "Segmente", "SegmentedControl", "Abzug"), ("K11", "Eingabefeld", "InputField", "Abzug"), ("K12", "Chip", "Chip, AttachmentChip", "Abzug"),
    ("K13", "Aufklapper", "Disclosure", "Abzug"), ("K14", "Hinweis", "Notice", "Abzug"), ("K15", "Toast", "ToastView", "Abzug"),
    ("K16", "Platzhalter", "ContentPlaceholder", "Abzug"), ("K17", "Verbindungsstatus", "ConnectionStatus", "Abzug"), ("K18", "Bestätigungspille", "ConfirmPill", "Abzug"),
    ("K19", "Menü", "AnchoredMenu", "Abzug"), ("K20", "Kartenkopf", "CardHeader", "Abzug"), ("K21", "Karte", "CardFace", "Abzug"),
    ("K22", "Übersichtskachel", "OverviewTile", "Abzug · Bild neu"), ("K23", "Nachrichtenzeile", "MessageRow", "Abzug · Bild neu"), ("K24", "Markenleiste", "StripMarks", "Abzug"),
    ("K25", "Befehlskopf", "CommandHead", "Abzug"), ("K26–K28", "Fenster, Bahn, Griff", "Frame, DeskLane, LaneHandle", "Abzug"), ("K29", "Blob", "Blob", "Abzug · Menü fehlt"),
    ("K30", "Einstellzeile", "SettingsRow", "Abzug"), ("K31", "Abschnittstitel", "BlockHead", "Abzug"), ("K32", "Kachel", "SettingsTile", "Abzug"),
    ("K33", "Kopf im Detail", "IntegrationHero", "Abzug · Bild, Aktionen neu"), ("K34", "Auswahlknopf", "ChoiceButton", "Abzug"),
    ("K40", "Stapel unten links", "AccountDeck", "Abzug · Symbol neu"), ("K41", "Anhang-Zeile", "AttachmentRow", "Abzug"), ("K42", "Posteingangszeile", "InboxRow", "Abzug"),
    ("K43", "Lesebogen", "SheetDetail", "Abzug"), ("K44", "Empfängerzeile", "RecipientDetail", "Abzug"),
    ("K45", "Feldzeile", "FieldRow", "Abzug"), ("K46", "Vorschlagszeile", "SuggestionRow", "Abzug"), ("K47", "Schreibblatt", "BodyEditor", "Abzug"),
    ("K50", "Tabelle", "RecordTable", "neu"), ("K51", "Bildkachel", "RecordTile", "neu"), ("K52", "Kennzahl", "Metric", "neu"),
    ("K53", "Herkunft einer Zahl", "Provenance", "neu"), ("K54", "Prüfzeile", "ReviewRow", "neu"), ("K55", "Bildplatz", "ImagePlaceholder", "neu · Form aus Mail"),
]
VORSCHLAEGE = [
    ("sheet.iconSize 14 · iconStroke 1.3 · iconBox 16", "SheetValues.swift", "Symbolgröße und Strich"),
    ("sheet.smallIcon 12 / 1.5 · tinyIcon 10 / 1.8", "SheetValues.swift", "kleine Symbole"),
    ("opacity.closeIdle 0.7", "SheetValues.closeOpacity", "Kartenkopf-Knopf in Ruhe"),
    ("motion.easing.css [0.25, 0.1, 0.25, 1]", "SheetValues.cssEase", "Griff, Kacheln"),
    ("ratio.laneIndent 0.6", "LaneRow.swift:37", "Einzug je Ebene"),
    ("size.compactValue 12", "SheetValues.compactValueSize", "Schlüssel, Version"),
    ("size.rowTextLine 20", "SheetValues.rowTextLine", "Posteingangszeile"),
    ("motion.duration.deckLift 320", "SheetValues.deckLift", "Stapel hover"),
    ("typography.tracking.stashSection 0.6 px", "Stash SidebarView.swift:153", "entfällt, wenn K31 Stash trägt"),
    ("shadow.dark.overviewHover", "fehlt", "Kachel nutzt im Dunkeln den hellen Schatten"),
]
rows = "".join(f'<tr><td><span class="k-bogennr{" neu" if "neu" in s else ""}" style="font-size: 11px">{n}</span></td><td>{t}</td><td class="k-cap">{c}</td><td style="font-size: 12px; color: var(--color-inkSecondary)">{s}</td></tr>' for n, t, c, s in TEILE)
vrows = "".join(f'<tr><td class="k-cap" style="color: var(--color-ink)">{a}</td><td class="k-cap">{b}</td><td style="font-size: 12px; color: var(--color-inkSecondary)">{c}</td></tr>' for a, b, c in VORSCHLAEGE)
main = HEAD.format(title="Schablonenkasten", font=FONT) + f"""<div class="alfa k-bogen" data-look="{{{{look}}}}" style="width: 1100px; box-sizing: border-box">
<div style="display: flex; flex-direction: column; gap: 6px; padding-bottom: 20px; border-bottom: 1px solid var(--color-line)">
<span class="k-cap">ALFA OS · Bau-Canvas · #37</span>
<h1 style="margin: 0; font-size: 32px; font-weight: 500; letter-spacing: -0.02em; color: var(--color-ink)">Schablonenkasten</h1>
<p style="margin: 0; max-width: 680px; line-height: 1.5; color: var(--color-inkSecondary)">Alle Bauteile und Werte für die Etagen. Werte aus <code>Resources/tokens.json</code>, Formen aus <code>Sources/Chrome</code>, <code>App/Settings</code>, <code>App/Mail</code>, Schrift Geist. Code-Stand <b>{STAND}</b>. Jede Etage lädt dieselben zwei Dateien <code>kasten/werte.css</code> und <code>kasten/bauteile.css</code> und setzt die Bauteile als Bausteine ein. Ändert sich hier etwas, ändert es sich auf jeder Etage.</p>
</div>
<div style="display: grid; grid-template-columns: minmax(0, 1fr) minmax(0, 1fr); gap: 32px; padding-top: 24px">
<div style="min-width: 0"><div class="abschnittstitel" style="padding-left: 0">Bauteile</div>
<table style="width: 100%; border-collapse: collapse; font-size: 13px; color: var(--color-ink)"><tbody>{rows}</tbody></table></div>
<div style="min-width: 0; display: flex; flex-direction: column; gap: 24px">
<div><div class="abschnittstitel" style="padding-left: 0">Zeichen</div>
<div style="display: flex; flex-direction: column; gap: 10px; font-size: 12px; color: var(--color-inkSecondary); line-height: 1.5">
<span><span class="k-bogennr" style="font-size: 11px">K07</span> blau: Bauteil aus dem Code, als Abzug übertragen.</span>
<span><span class="k-bogennr neu" style="font-size: 11px">K02</span> orange oder <b style="color: #b4580a">neu</b>: Vorschlag, im Code noch nicht da.</span>
<span>[Eckige Klammern]: Platzhalter. Keine echten Absender, Kunden oder Betreffzeilen.</span>
<span>Die Kurznummer ist das Ziel für Kommentare: „K30 Linie zu kräftig“.</span>
</div></div>
<div><div class="abschnittstitel" style="padding-left: 0">Etagen</div>
<div style="display: flex; flex-direction: column; gap: 6px; font-size: 13px; color: var(--color-ink)">
<span>Einstellungen · Abzug · {STAND}</span><span>Mail · Abzug · {STAND}</span><span>Stash · Entwurf · Archetyp in drei Fällen: Lager, Katalog, Kontakte</span></div></div>
<div><div class="abschnittstitel" style="padding-left: 0">Vorschläge für tokens.json</div>
<p class="k-cap" style="margin: 0 0 8px">Werte, die der Code nutzt, die aber nicht in der Token-Datei stehen. Im Kasten heißen sie --sv-*.</p>
<table style="width: 100%; border-collapse: collapse"><tbody>{vrows}</tbody></table></div>
<div><div class="abschnittstitel" style="padding-left: 0">Stichprobe · Abzug Build 1012</div>
<p style="margin: 0 0 8px; font-size: 12px; line-height: 1.5; color: var(--color-inkSecondary)">Das Maßblatt nennt nur das Fenster, 1800 × 1130. Benannte Elemente fehlen, Nachmessen geht damit noch nicht. Die Bilder stimmen in der Anordnung mit dem Code überein:</p>
<table style="width: 100%; border-collapse: collapse; font-size: 12px; color: var(--color-inkSecondary)"><tbody>
<tr><td class="k-cap" style="color: var(--color-ink)">Rand 16 · Lücke 12 · Bahnen ab 68</td><td>stimmt</td></tr>
<tr><td class="k-cap" style="color: var(--color-ink)">Zeile in der Bahn 36 · Kachel 112</td><td>stimmt</td></tr>
<tr><td class="k-cap" style="color: var(--color-ink)">Sync-Knopf 56 × 40 · Blob in Ruhe oben links</td><td>stimmt</td></tr>
<tr><td class="k-cap" style="color: var(--color-ink)">Mail: Ordnerfolge, Labels, Schließen auf hinteren Karten, Zitat zeigen</td><td>nachgetragen</td></tr>
<tr><td class="k-cap" style="color: var(--color-ink)">Stash: Werkzeuge, Nachbestellung, Aktionen unter dem Namen</td><td>nachgetragen</td></tr>
</tbody></table></div>
<div><div class="abschnittstitel" style="padding-left: 0">Nicht übertragen</div>
<p style="margin: 0; font-size: 12px; line-height: 1.5; color: var(--color-inkSecondary)">Menü und Suche des Blobs. Halten-Bewegung der Pille. Formatleiste im Schreibblatt. Nachmessen mit „Abzug sichern …“ steht aus, dafür braucht es den Mac.</p></div>
</div></div>
</div>
""" + TAIL.format(props=json.dumps({"look": {"editor": "enum", "options": ["light", "lightGray", "dark"], "default": "light"}, "$preview": {"width": 1100, "height": 1500}}),
                  script="class Component extends DCLogic {\n  renderVals() { return { look: this.props.look ?? 'light' }; }\n}")
write("Main.dc.html", main)
BOARDS["Main.dc.html"] = ("kasten", 1100, 1500, "Schablonenkasten")

exec(open(os.path.join(os.path.dirname(__file__), "teile2.py")).read())
exec(open(os.path.join(os.path.dirname(__file__), "teile3.py")).read())
exec(open(os.path.join(os.path.dirname(__file__), "etagen.py")).read())
exec(open(os.path.join(os.path.dirname(__file__), "stash.py")).read())
exec(open(os.path.join(os.path.dirname(__file__), "atlas.py")).read())
exec(open(os.path.join(os.path.dirname(__file__), "familie.py")).read())

# ═════════════ canvas.json ═════════════
order = ["Main.dc.html"] + sorted(k for k in BOARDS if k.startswith("K")) + [k for k in BOARDS if k.startswith("E-")] + sorted(k for k in BOARDS if k.startswith("A") and BOARDS[k][0] == "atlas") + sorted(k for k in BOARDS if BOARDS[k][0] == "familie")
boards = {}
x, y, rowh = 1180, 0, 0
for f in order:
    page, w, h, title = BOARDS[f]
    if page == "kasten" and f != "Main.dc.html":
        if x + w > 4400:
            x, y, rowh = 1180, y + rowh + 120, 0
        boards[f] = {"x": x, "y": y, "w": w, "h": h, "title": title, "page": page}
        x += w + 80; rowh = max(rowh, h)
    elif f == "Main.dc.html":
        boards[f] = {"x": 0, "y": 0, "w": w, "h": h, "title": title, "page": page}
for f, pos in ETAGEN_LAGE.items():
    page, w, h, title = BOARDS[f]
    boards[f] = {"x": pos[0], "y": pos[1], "w": w, "h": h, "title": title, "page": page}
canvas = {"v": 3, "createdOnFiles": {"v": 1, "at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")},
          "title": "ALFA OS Bau-Canvas",
          "launch": {"view": "canvas", "page": "kasten"},
          "pages": [{"id": "kasten", "name": "Schablonenkasten"}, {"id": "einstellungen", "name": "Einstellungen"}, {"id": "mail", "name": "Mail"}, {"id": "stash", "name": "Stash"}] + ([{"id": "atlas", "name": "Atlas"}] if any(b[0] == "atlas" for b in BOARDS.values()) else []) + [{"id": "familie", "name": "Familie"}],
          "boards": boards, "order": order, "notes": {}, "designSystems": []}
write("canvas.json", json.dumps(canvas, ensure_ascii=False, indent=1))
print(len(order), "boards")
