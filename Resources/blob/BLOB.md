# Blob-Vertrag

Der Blob ist der Charakter von alfa_os: eine Pille mit Gesicht, die Knopf, Menü und Assistent ist. Es gibt ihn an drei Orten, mit einem Verhalten:

| Ort | Wohnt | Eigenheit |
|---|---|---|
| alfa_os (Mac) | im Fenster, oben links | Basis; die meisten Werte stammen von hier |
| Plugin (Mac, Menüleisten-App) | am Bildschirmrand über allen Fenstern | dockt immer an, flache Kante zur Wand |
| alf_ons (iPhone) | unten in der Mitte | Halten und Ziehen statt Klicken und Ziehen |

**Stand:** Vorschlag vom 03.12.2026. Die Werte sind aus dem Code gelesen (agents-with-attitudes `Sources/Design/Model/Tokens.swift`, `Colors.swift`, `App/Shell/Blob.swift`, `View+BlobPress.swift`, `Sources/Shell/Model/BlobPlacement.swift`, `DeskState.swift`, `Sources/Chrome/Components/OrbFace.swift`; Plugin alfa-clip `Sources/Blob/*`; alf_ons `app/alf_ons/Blob.swift`).

## Dateien

| Datei | Inhalt | Wer liest sie |
|---|---|---|
| `blob.tokens.json` | alle Werte, eine Quelle, Format wie `Resources/tokens.json` (`$type`, `$value`, Design Tokens Community Group) | Menschen, Generatoren, jede KI |
| `blob.states.json` | Zustände als Tabelle: Gesicht, Augen, Blick, Form, Name, Blinzeln, Bewegung | Code, KI |
| `BLOB.md` | dieses Blatt: Namen, Aufbau, Abläufe, Gesten, Abweichungen | Menschen, KI |
| `blob.tokens.css`, `blob.tokens.js`, `BlobTokens.swift` | erzeugt mit `python3 utils/blob_tokens.py Resources/blob` | Web/Artifact, SwiftUI/AppKit |

Erzeugtes wird nie von Hand geändert. Ein Wert ändert sich nur in `blob.tokens.json`.

Jeder Token trägt `$extensions.app.alfa.blob`:
- `alfaOs`: der Name in alfa_os, z. B. `Tokens.Size.blobWidth`
- `status`: `same` (gilt schon so), `new` (fehlt in alfa_os), `change` (alfa_os zieht nach)
- `note`: Grund
- `platform`: Abweichung je Plattform, z. B. `{"ios": 36}`

## Einheiten

- Längen in **px**. Auf Apple-Geräten gilt 1 px = 1 pt, auf Android 1 px = 1 dp.
- Zeiten in **ms**. Swift bekommt Sekunden (der Generator teilt durch 1000).
- Kurven als `cubicBezier [x1, y1, x2, y2]`.
- Federn als `response` (ms) und `dampingFraction`, wie SwiftUI `.spring(response:dampingFraction:)`. Für Web und Android stehen in `derived` Masse, Steifigkeit und Dämpfung:
  - `stiffness = (2π / response)²`
  - `damping = 4π · dampingFraction / response`
  - `mass = 1`

## Namen

| Name | Bedeutung |
|---|---|
| Blob | der Charakter als Ganzes |
| Pille | der Körper in Ruhe oder wach: 40 hoch, Radius 20 |
| Fläche | die Pille, aufgezogen zu Menü oder Assistent, 280 breit |
| Kopf | die oberste (oder unterste, wenn die Fläche nach oben aufgeht) 40er-Zeile der Fläche; dort bleibt das Gesicht |
| Gesicht | 28er-Kreis links im Kopf: **Ring** (Knopf, Menü) oder **Orb** (Assistent) |
| Ring | Haarlinie im Kreis, darin zwei Kapsel-Augen 4 × 8, Lücke 4. Auf heller Pille eine dunkle **Scheibe** statt des Rings |
| Orb | dunkle Kugel mit drei kreisenden Lichtern (Koralle, Aprikose, Rosé), Glanz oben links, Augenkurven |
| Augen | zwei senkrechte Kapseln. Formen: offen, halb zu, weit, tief, froh (Bogen) |
| Lid | was die Augen schließt: Blinzeln, Zwinkern, halb zu |
| Blick | Versatz der Augen, höchstens 2 × 1,6 |
| Name | Text rechts neben dem Gesicht, wenn wach: der Bereich oder was er gerade tut |
| Zuhause | sein Ruheplatz: Mac oben links im Fenster, iPhone unten Mitte |
| Andocken | an einen Seitenrand, nur 36 sichtbar, flache Kante zur Wand |
| Erscheinung | hell oder dunkel, folgt dem System |

## Aufbau und Ebenen

Von unten nach oben:

1. **Schatten** `blob.shadow.light|dark`
2. **Körper** `blob.color.*.pill`, Radius `blob.radius.pill`. Angedockt sind die Ecken zur Wand 0.
3. **Gesicht** bei `faceInset` (6) links, 28 groß; angedockt mittig in den 36.
   - Ring-Gesicht: Ring (Strich 1) → Lid-Gruppe (Skalierung, Versatz) → Blink-Gruppe → zwei Kapseln oder zwei Bögen
   - Orb-Gesicht: Kugel → drei Lichter (je 0,58 der Kugel, Unschärfe 2,4, Mischmodus „screen“) → Glanz → Rand → Augenkurven
4. **Name**, 8 neben dem Gesicht, Schrift 13 mittel
5. **Abzeichen** oben rechts, 8 vom Rand: Hinweispunkt (pulsiert) oder Fehlerpunkt (Signal)
6. **Inhalt** der Fläche: Trennlinie, Menüzeilen oder Assistent
7. **Fokusring** 2, Abstand 1, nur bei Tastaturbedienung

Ebenen im Fenster: Einblendung `layer.toast` 4 < Blob `layer.blob` 6 < Ziehen `layer.drag` 8.

## Erscheinung

Die Pille ist immer die **Gegenfarbe zum Grund**: hell → dunkle Pille, dunkel → helle Pille. So steht sie in jedem System gleich stark.

| Variante | Hell | Dunkel | Wann |
|---|---|---|---|
| Pille | `#171717`, Ring und Augen weiß | `#f5f5f5`, Scheibe `#0d0d0d`, Augen weiß | Ruhe, wach, Menü |
| Orb | Kugel `#0d0d0d` mit Aurora | gleich; der Rand (weiß 12 %) trennt sie von dunklem Grund | Assistent |
| Signal | `#b3412e` | `#e08a74` | Fehlerpunkt |

Flächen (Menü, Assistent) haben die Farbe der Pille. Text darauf: `onPill`, Neben-Text `onPillSecondary`/`Tertiary`, heiße Zeile `hot`, Linien `line`, Felder `field`.

## Zustände

Vollständig in `blob.states.json`. Kurz:

| Zustand | Gesicht | Augen | Blick | Form | Blinzeln | Bewegung |
|---|---|---|---|---|---|---|
| Ruhe | Ring | halb zu | – | 56 | nie | keine |
| Schlaf | Ring | halb zu | – | 56 | nie | keine |
| Wach | Ring | offen | folgt Zeiger | 124 mit Name | alle 3–6 s | keine |
| Hinweis | Ring | offen | zum Punkt | 56 | einmal | Punkt pulsiert |
| Menü | Ring | offen | folgt | Fläche | einmal | Zeilen kippen ein |
| Assistent | Orb | neugierig | folgt | Fläche | Zwinkern | Orb blüht auf |
| Hört zu | Orb | weit | – | Fläche | nie | Pegel, Lichter 2,3-fach |
| Denkt | Orb | offen | oben seitlich | Fläche | nie | Spinner, Lichter 3,3-fach |
| Arbeitet | Orb | offen | nach unten | Fläche | nie | Spinner, Lichter 3,3-fach |
| Antwortet | Orb | weit | – | Fläche | nie | Text läuft ein |
| Fertig | wie zuvor | froh | – | wie zuvor | doppelt | Hüpfer 3 |
| Fehler | wie zuvor | tief | sinkt | wie zuvor | langsam | Schütteln 3 × 2 |

Ist die Fläche zu und er arbeitet, steht der Name „Arbeitet …“ an der Pille.

**Blinzeln hat Bedeutung:** einmal = verstanden, doppelt = geschafft, langsam = schade, Zwinkern = Assistent auf. Sonst blinzelt er nur, wenn er wach ist.

## Bewegung

Alle Werte in `blob.duration`, `blob.easing`, `blob.transition`, `blob.spring`.

| Was | Dauer | Kurve |
|---|---|---|
| Breite der Pille | 240 | standard |
| Name ein | 200, 80 verzögert | standard |
| Pille → Fläche, zurück | 520 | grow (überschwingt leicht) |
| Flug an den Platz | 416 | flight (überschwingt leicht) |
| Augenform | 320 | standard |
| Ring → Orb | 300, ab 72 % | bloom |
| Menüzeile | 600 kippen aus 60°, 360 einblenden; Start 34 + Index · 40 (bis 14) | standard |
| Blinzeln | 140; Wende bei 0,5, tiefster Punkt 0,1 | linear |
| Zwinkern | 1700; zu ab 0,44, auf ab 0,68, tief 0,08 | ease |
| Hüpfer | 420: halb hoch (easeOut), halb runter (easeIn) | |
| Schütteln | 480: 3 × hin und her, 2 weit | easeInOut |
| Orb-Lichter | Umläufe 7 / 9 / 11 s, das zweite gegenläufig; Tempo × pace | linear |

### Ziehen

1. Druck: Pille auf 0,96.
2. Ab `distance.dragStart` (Mac 3, iPhone 8 nach dem Abheben) wird gezogen. Menü oder Assistent schließen.
3. Dehnung in Laufrichtung aus den letzten zwei Proben: `a = min(stretchMax, |v| · stretchPerSpeed)`, dann x × (1 + a), y × 1 / (1 + a), gedreht in Laufrichtung.
4. Plugin: näher als `distance.magnet` am Rand zieht ein Gummiband: `x += (dock − x) · (1 − d / magnet) · magnetPull`. Die Augen schauen zur Seite, auf der er landen wird.
5. Loslassen: Geschwindigkeit aus den letzten `releaseSamples` Proben. Wurfziel `p + v · d / (1 − d) / 1000` mit `d = deceleration` (0,998 → 0,499 s).
6. Landeplatz (siehe Orte), Flug mit `transition.flight`. Ein sanft abgelegter Blob landet ohne Nachschwingen (`spring.drop`), ein geworfener schwingt einmal nach (`spring.settle`).

### Rechenlast

- Größe, Lage, Augen und Name laufen über System-Übergänge (SwiftUI-Animationen, CSS-Transitions). Kein eigener Takt.
- Einen Bildtakt gibt es nur für den Orb, solange er sichtbar ist: 20 Bilder/s (`duration.orbFrame`). Ist das Fenster inaktiv oder verdeckt, steht er.
- Beim Ziehen rechnet nur die Gestenbehandlung.
- Kein Dauer-Atmen, kein Dauer-Glanz.
- Bei „Bewegung reduzieren“: alles springt ohne Übergang, der Orb steht, die Augen folgen nicht.

## Orte und Gesten

### alfa_os (Mac, im Fenster)

- **Zuhause** oben links, 16 vom Rand.
- **Wach**, wenn der Zeiger näher als 212 kommt; wer schneller als 900 px/s weiter als 48 vorbeiwischt, weckt ihn nicht. Ruhig wird er erst wieder, wenn der Zeiger weiter als 212 + 40 weg ist.
- **Augen** folgen innerhalb von 200, voll ab 40.
- **Klick** öffnet das Menü, **Doppelklick** den Assistenten, **Esc** schließt, **Pfeiltasten** wählen die Zeile, **Return** führt aus.
- **Ziehen und loslassen**: näher als 200 an Zuhause oder oben im Streifen → nach Hause; sonst an den linken oder rechten Fensterrand andocken (Mitte entscheidet).
- Die Fläche öffnet nach oben, wenn die Mitte des Kopfs unter der Fenstermitte liegt.

### Plugin (Mac, Bildschirmrand)

- Wie alfa_os, aber das Zuhause ist der Bildschirmrand (zuletzt gewählte Seite und Höhe).
- Das Fenster ist genau so groß wie die Form, klickt durch, nimmt der anderen App den Fokus nicht.
- Beim Ziehen: Gummiband zum Rand, die Augen schauen zur Landeseite, ein Haptik-Tick beim Seitenwechsel.

### alf_ons (iPhone)

- **Zuhause** unten Mitte, `iosHomeLift` (20) über dem unteren Sicherheitsbereich, damit die Home-Leiste frei bleibt.
- **Tippen** öffnet das Menü, **Doppeltippen** (innerhalb 280) den Assistenten.
- **Halten** 350, dann hebt er sich (1,06, leichte Haptik) und lässt sich ziehen. Wer vorher mehr als 8 bewegt, scrollt; der Blob bleibt liegen.
- **Loslassen**: unten in 160 Höhe und nahe der Mitte (± 90) → nach Hause; sonst an den linken oder rechten Rand andocken.
- **Oben dockt er nicht an.** Oben liegen Mitteilungen und Kontrollzentrum.
- **Systemgesten haben Vorrang.** Die App beansprucht keine Bildschirmränder (`preferredScreenEdgesDeferringSystemGestures` bleibt leer); Apple rät, Systemgesten den Vorrang zu lassen. Der Blob reagiert nur auf Gesten, die auf ihm beginnen, und erst nach 350 Halten. Damit sind Wischen vom Rand und Wischen von der Home-Leiste nie gemeint.
- Alles liegt im Sicherheitsbereich (Safe Area). Trefferfläche mindestens 44 × 44 (`size.hitMin`): die 40er-Pille bekommt oben und unten 2 unsichtbaren Rand.
- **Text** im Assistenten ist markierbar wie in der Claude-App. SwiftUI `.textSelection(.enabled)` kopiert auf dem iPhone nur ganze Absätze. Für Markieren mit Griffen braucht es eine nicht bearbeitbare `UITextView`.

## Assistent

Gleiche Bausteine an allen Orten:

- **Kopf:** Orb-Gesicht, „Assistent“ oder was er tut, rechts X (zurück zur Pille).
- **Verlauf:** deine Frage rechts in einer Blase (`hot`, Radius 14). Während er arbeitet, Schritte mit Spinner; danach eine Zeile „n Schritte · …“, die den Ablauf aufklappt (Punkte 7, Linie). Darunter die Antwort und Fundstücke.
- **Unter der Antwort:** Kopieren, Teilen, Vorlesen, Daumen hoch, Daumen runter, Neu antworten. Auf dem Mac zusätzlich „Im Bereich öffnen“.
- **Eingabe** (40 hoch): `+` klappt Kamera, Dateien, Aus Projekt auf. Anhänge stehen als Chips mit X über dem Feld. Rechts Mikrofon und Senden (28, Kreis).
- **Sprechen:** Tippen auf das Mikrofon, nicht Halten. Die Sprechleiste ersetzt das Feld:
  - Links **X**: verwerfen.
  - In der Mitte die **Pegellinie** aus Punkten (Abstand 4, Höhe 24). Ist 420 lang Stille, wird sie flach.
  - **■**: Aufnahme stoppen, der Text bleibt zum Weiterschreiben.
  - **↑**: senden.
  - Der Text läuft darüber Wort für Wort ein (320, Unschärfe 3 → 0, Anstieg 2). Füllwörter und Doppelungen fallen weg. Eine Pause beendet nichts.

## Barrierefreiheit

- Die Pille ist ein Knopf: Name „alf_ons“ oder der Bereich. Aktionen: Menü (Standard), Assistent (benannt).
- Tastatur: Fokus auf der Pille, Return/Leertaste öffnet das Menü, Esc schließt.
- „Bewegung reduzieren“: keine Übergänge, kein Blinzeln, kein Blick, Orb steht.
- Kontrast: Text auf der Pille ist Weiß auf `#171717` bzw. `#0d0d0d` auf `#f5f5f5`.

## Abweichungen: alfa_os zieht nach

| Was | alfa_os heute | Vertrag | Grund |
|---|---|---|---|
| Atmen in Ruhe und Schlaf | Skalierung 1,015 alle 2,6 s | entfällt | Ohne Zuwendung soll sich nichts bewegen. |
| Orb im Assistenten | nur bei Einstellung Gesicht = Orb | immer | Zwei Gesichter mit fester Bedeutung: Ring = Knopf, Orb = Assistent. |
| Sprechleiste | fehlt | X, Pegel, ■, ↑ | Sprechen ohne Halten, Abbruch und Weiterschreiben getrennt. |
| Ablauf-Zeile | Schritte bleiben offen | klappt zu „n Schritte“ | Antwort bleibt im Blick, Ablauf auf Wunsch. |
| Gummiband zum Rand | fehlt | aus dem Plugin | Andocken vorher spüren. |
| Wach-Hysterese | ein Wert (212) | 212 / 252 | Kein Flackern an der Grenze. |

Was alf_ons und das Plugin heute anders machen und angleichen:

| Ort | heute | Vertrag |
|---|---|---|
| alf_ons | Halten = Sprechen | Halten = Ziehen; Sprechen über das Mikrofon im Assistenten |
| alf_ons | Leiste unten (Licht, Claude, Display …) | Pille unten Mitte, Menü klappt aus ihr auf |
| alf_ons | Orb-Gesicht in der Pille | Scheibe mit Kapsel-Augen; Orb erst im Assistenten |
| Plugin | Orb-Gesicht immer | Ring/Scheibe; Orb erst im Assistenten |
| Plugin | eigene Tokens (`OrbTokens.swift`) | `BlobTokens.swift` aus diesem Vertrag |

## Übersetzen

| Vertrag | SwiftUI / AppKit | Web (CSS, React) | Android (Compose) |
|---|---|---|---|
| `dimension` px | `CGFloat` pt | `px` | `dp` |
| `duration` ms | Sekunden | `ms` | `ms` |
| `cubicBezier` | `.timingCurve(x1, y1, x2, y2, duration:)` | `cubic-bezier()` | `CubicBezierEasing` |
| `spring` | `.spring(response:dampingFraction:)` | `derived.stiffness`, `damping`, `mass` (z. B. Motion, react-spring) | `spring(dampingRatio, stiffness)` |
| `transition` | Animation mit Dauer, Kurve, Verzögerung | `transition:` | `tween()` |
| `blobEyeCurve` | quadratische Kurve, Box 28 | SVG `M x0 y0 Q cx cy x1 y1` | `Path.quadraticTo` |
| Farbe hell/dunkel | Asset oder `@Environment(\.colorScheme)` | `prefers-color-scheme`, `[data-theme]` | `isSystemInDarkTheme()` |

Für ChatGPT, Codex und andere: Gib `blob.tokens.json`, `blob.states.json` und dieses Blatt zusammen. Das genügt, um den Blob auf einer neuen Plattform zu bauen.

## Offen

- iPhone: Ob der Blob beim Scrollen kurz zurücktritt, ist nicht entschieden.
- Plugin: Wie es zu alfa_os steht (eigene App oder Teil davon), ist nicht entschieden.
- Der Name der Pille auf dem iPhone (heute keiner) ist nicht entschieden.

## Quellen

- Apple, Human Interface Guidelines, Layout (Sicherheitsbereich): https://developer.apple.com/design/human-interface-guidelines/layout
- Apple, Human Interface Guidelines, Buttons (Trefferfläche 44 × 44 pt): https://developer.apple.com/design/human-interface-guidelines/buttons
- Apple, UIKit `preferredScreenEdgesDeferringSystemGestures` („Whenever possible, you should allow the system gestures to take precedence.“): https://developer.apple.com/documentation/uikit/uiviewcontroller/preferredscreenedgesdeferringsystemgestures
- Nil Coalescing, Textauswahl in SwiftUI auf iOS nur ganzer Text: https://nilcoalescing.com/blog/EnableTextSelectionForNonEditableText
- Design Tokens Community Group, Format: https://www.designtokens.org/
