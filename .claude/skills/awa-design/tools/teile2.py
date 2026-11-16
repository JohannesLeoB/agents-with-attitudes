# Zweite Runde: Blob, Schreibblatt-Teile. Runs inside bau.py (exec).

blob_body = ('<div class="{{v.kl}}"><span class="augen"><span class="{{v.lid}}"><span class="auge"></span><span class="auge"></span></span></span>'
             '<sc-if value="{{v.h.label}}"><span class="label">{{v.label}}</span></sc-if><sc-if value="{{v.h.punkt}}"><span class="punkt"></span></sc-if></div>')
comp(29, "Blob", "Blob", "Blob, BlobEyes, NoticeDot · App/Shell/Blob.swift:7-300", f"Abzug · {STAND} · Menü und Suche: nicht übertragen", 760, 220,
     blob_body,
     json.dumps([
         {"cap": "Ruhe · Lid 0.45, 1.4 tiefer", "kl": "blob", "lid": "lid ruhe"},
         {"cap": "Wach · Name des Bereichs", "kl": "blob wach", "lid": "lid", "label": "Mail"},
         {"cap": "angedockt links", "kl": "blob dock", "lid": "lid ruhe"},
         {"cap": "Hinweispunkt", "kl": "blob", "lid": "lid ruhe", "punkt": True},
     ]),
     "return { kl: 'blob' + (p.wach ? ' wach' : '') + (p.dock ? ' dock' : ''), lid: p.wach ? 'lid' : 'lid ruhe', label: p.wach ? p.label : '', punkt: !!p.punkt };",
     notiz="Kapsel blobWidth × blobHeight, Radius blob, Grund inverse, Schatten floating. Augen blobEye 4 × 8, Abstand 4, Ring 28 (ohne Ring angedockt). Ruhe: SheetValues.lidRestScale 0.45, blobLidOffset 1.4. Wach: blobAwakeWidth 124, Name 13/500 nach menuRowGap 8. Punkt 4, Abstand 8.")

feld_body = ('<div class="feldzeile" style="width: {{v.breite}}"><span class="flabel" style="width: {{v.lw}}">{{v.label}}</span>'
             '<sc-if value="{{v.h.von}}"><span class="von"><span class="name">{{v.von}}</span><span class="adresse">{{v.adresse}}</span>' + G("chevron", "small") + '</span></sc-if>'
             '<sc-if value="{{v.h.chips}}"><span class="chips"><sc-for list="{{v.chips}}" as="c">' + imp("K12-Chip", nr="{{nein}}", text="{{c}}", x="{{ja}}") + '</sc-for></span></sc-if>'
             '<sc-if value="{{v.h.eingabe}}"><input class="{{v.ekl}}" type="text" placeholder="{{v.platz}}" defaultValue="{{v.eingabe}}" aria-label="{{v.label}}"></sc-if>'
             '<sc-if value="{{v.h.leer}}"><input class="{{v.ekl}}" type="text" placeholder="{{v.platz}}" aria-label="{{v.label}}"></sc-if>'
             '<sc-if value="{{v.h.kopie}}"><span style="margin-left: auto">' + imp("K08-Symbolknopf", nr="{{nein}}", icon="people", art="ring") + '</span></sc-if></div>')
comp(45, "Feldzeile", "Feldzeile", "FieldRow, FromButton · App/Mail/DraftEditor.swift:166-230 · RecipientEditor.swift:33-104", f"Abzug · {STAND}", 960, 330,
     feld_body,
     json.dumps([
         {"cap": "Von", "label": "Von", "lw": "48px", "von": "[Name]", "adresse": "[adresse@domain]", "breite": "420px"},
         {"cap": "An · Chip · Cc und Bcc", "label": "An", "lw": "40px", "chips": ["[Name]"], "kopie": True, "breite": "420px"},
         {"cap": "An · leer", "label": "An", "lw": "40px", "leer": True, "platz": "Name oder Adresse", "ekl": "feld", "kopie": True, "breite": "420px"},
         {"cap": "Betreff", "label": "Betreff", "lw": "40px", "eingabe": "[Betreff]", "ekl": "feld betreff", "platz": "Betreff", "breite": "420px"},
     ]),
     "return { label: p.label, lw: p.label === 'Von' ? '48px' : '40px', von: p.von, adresse: p.adresse, chips: p.chips || [], eingabe: p.eingabe, leer: !p.von && !(p.chips || []).length && !p.eingabe, platz: p.platz || '', ekl: 'feld' + (p.betreff ? ' betreff' : ''), kopie: !!p.kopie };",
     notiz="Bezeichnung small, inkTertiary, Spalte 48 (Von) oder 40 (recipientLabelColumn). Zeile 44, innen links edge 16, rechts 8, Linie unten innen 16. Betreff 13/500.")

vorschlag_body = ('<div class="vorschlag" style="width: {{v.breite}}"><span class="mark small">' + G("person") + '</span>'
                  '<span class="wer"><span class="n">{{v.name}}</span><span class="a">{{v.adresse}}</span></span><span class="tag">{{v.tag}}</span></div>')
comp(46, "Vorschlag", "Vorschlagszeile", "SuggestionRow · App/Mail/RecipientEditor.swift:241-271", f"Abzug · {STAND}", 620, 200,
     vorschlag_body,
     json.dumps([{"cap": "Absender", "name": "[Name]", "adresse": "[adresse@domain]", "tag": "Absender", "breite": "400px"},
                 {"cap": "Kontakt", "name": "[Name]", "adresse": "[adresse@domain]", "tag": "Kontakt", "breite": "400px"}]),
     "return { name: p.wer, adresse: p.adresse, tag: p.tag || 'Absender' };",
     notiz="Zeile suggestionRowHeight 44, Abstand 12, Marke small, Name 13 und Adresse small je 16 hoch (SheetValues.conversationLine), Hover hover, Radius field.")

schreib_body = ('<div class="schreibblatt" style="width: {{v.breite}}"><span class="text">{{v.text}}</span>'
                '<sc-if value="{{v.h.signatur}}"><span class="sigstrich"></span><span class="signatur">{{v.signatur}}</span></sc-if></div>')
comp(47, "Schreibblatt", "Schreibblatt", "BodyEditor · App/Mail/BodyEditor.swift · DraftEditor.swift:135-147", f"Abzug · {STAND}", 620, 300,
     schreib_body,
     json.dumps([{"cap": "Text und Signatur", "text": "[Text der Nachricht]", "signatur": "[Name]\n[Zeile der Signatur]", "breite": "400px"}]),
     "return { text: p.text || '', signatur: p.signatur };",
     notiz="Bogen sheet, Radius row, mindestens composeSheetMinHeight 192, Text 13 / Zeile 1.6. Strich 24 × 1 sheetLineStrong 8 über der Signatur, Signatur sheetInkTertiary.")
