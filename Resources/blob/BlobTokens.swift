// Erzeugt aus blob.tokens.json mit utils/blob_tokens.py. Nicht von Hand ändern.
// Längen in pt, Zeiten in Sekunden.

public struct BlobColor: Sendable, Equatable { public let r, g, b, a: Double }
public struct BlobCurve: Sendable, Equatable { public let x1, y1, x2, y2: Double; public init(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) { self.x1 = x1; self.y1 = y1; self.x2 = x2; self.y2 = y2 } }
public struct BlobSpring: Sendable, Equatable { public let response, dampingFraction: Double }

public enum BlobTokens {
    public enum Palette {
        /// Körper der Pille und der Flächen (Menü, Assistent) in hellem System: dunkel.
        public static let lightPill = BlobColor(r: 0.0902, g: 0.0902, b: 0.0902, a: 1)
        /// Schrift, Ring und Augen auf der Pille.
        public static let lightOnPill = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 1)
        /// Zähler, Nebenwerte.
        public static let lightOnPillSecondary = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.8)
        /// Platzhalter, Hinweise, Rubriken.
        public static let lightOnPillTertiary = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.6)
        /// Zeile unter Zeiger oder Tastatur, Nutzerblase.
        public static let lightHot = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.12)
        /// Trennlinien in der Fläche.
        public static let lightLine = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.2)
        /// Eingabefeld, Sprechleiste.
        public static let lightField = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.08)
        /// Fehlerpunkt.
        public static let lightSignal = BlobColor(r: 0.702, g: 0.2549, b: 0.1804, a: 1)
        /// Fokusring bei Tastaturbedienung.
        public static let lightFocus = BlobColor(r: 0.4196, g: 0.4196, b: 0.4196, a: 1)
        /// Körper in dunklem System: hell. Die Pille bleibt Gegenfarbe zum Grund.
        public static let darkPill = BlobColor(r: 0.9608, g: 0.9608, b: 0.9608, a: 1)
        /// Schrift, Ring und Augen auf der hellen Pille.
        public static let darkOnPill = BlobColor(r: 0.051, g: 0.051, b: 0.051, a: 1)
        /// Zähler, Nebenwerte.
        public static let darkOnPillSecondary = BlobColor(r: 0.0, g: 0.0, b: 0.0, a: 0.72)
        /// Platzhalter, Hinweise, Rubriken.
        public static let darkOnPillTertiary = BlobColor(r: 0.0, g: 0.0, b: 0.0, a: 0.55)
        /// Zeile unter Zeiger oder Tastatur, Nutzerblase.
        public static let darkHot = BlobColor(r: 0.0, g: 0.0, b: 0.0, a: 0.08)
        /// Trennlinien in der Fläche.
        public static let darkLine = BlobColor(r: 0.0, g: 0.0, b: 0.0, a: 0.14)
        /// Eingabefeld, Sprechleiste.
        public static let darkField = BlobColor(r: 0.0, g: 0.0, b: 0.0, a: 0.05)
        /// Fehlerpunkt.
        public static let darkSignal = BlobColor(r: 0.8784, g: 0.5412, b: 0.4549, a: 1)
        /// Fokusring.
        public static let darkFocus = BlobColor(r: 0.6392, g: 0.6392, b: 0.6392, a: 1)
        /// Kugel des Assistenten-Gesichts, in beiden Systemen dunkel.
        public static let orbBody = BlobColor(r: 0.051, g: 0.051, b: 0.051, a: 1)
        /// Haarlinie um die Kugel.
        public static let orbRim = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.12)
        /// Glanz oben links.
        public static let orbGloss = BlobColor(r: 1.0, g: 1.0, b: 1.0, a: 0.28)
        /// Augen auf der Kugel.
        public static let orbEye = BlobColor(r: 0.9804, g: 0.9804, b: 0.9804, a: 1)
        /// Erstes Licht in der Kugel.
        public static let orbCoral = BlobColor(r: 0.9765, g: 0.3608, b: 0.2941, a: 1)
        /// Zweites Licht, läuft gegen die anderen.
        public static let orbApricot = BlobColor(r: 0.9529, g: 0.6235, b: 0.3529, a: 1)
        /// Drittes Licht.
        public static let orbRose = BlobColor(r: 0.9098, g: 0.7373, b: 0.7255, a: 1)
        /// Gesichtsscheibe auf heller Pille (alf_ons): statt Ring eine dunkle Scheibe, Augen hell.
        public static let iosFaceDisc = BlobColor(r: 0.051, g: 0.051, b: 0.051, a: 1)
    }
    public enum Size {
        /// Höhe der Pille und der Kopfzeile jeder Fläche.
        public static let height = 40.0
        /// Breite in Ruhe: nur das Gesicht.
        public static let restWidth = 56.0
        /// Mindestbreite mit Namen. Passt der Name nicht, springt sie auf panelWidth.
        public static let awakeWidth = 124.0
        /// Breite von Menü und Assistent.
        public static let panelWidth = 280.0
        /// Sichtbare Breite, wenn angedockt (flache Kante zur Wand).
        public static let dockDepth = 36.0
        /// Angedockt und Zeiger darüber: so viel tritt er hervor.
        public static let dockHoverGrow = 4.0
        /// Durchmesser des Gesichts (Ring, Scheibe oder Orb).
        public static let face = 28.0
        /// Abstand Gesicht zum Pillenrand: (height − face) / 2.
        public static let faceInset = 6.0
        /// Strich des Rings.
        public static let ringStroke = 1.0
        /// Kapsel-Auge, Breite.
        public static let eyeWidth = 4.0
        /// Kapsel-Auge, Höhe.
        public static let eyeHeight = 8.0
        /// Lücke zwischen den Augen.
        public static let eyeGap = 4.0
        /// Rundung der Kapsel.
        public static let eyeRadius = 2.0
        /// Froh-Auge (Bogen), Breite.
        public static let joyWidth = 6.0
        /// Froh-Auge, Höhe.
        public static let joyHeight = 3.5
        /// Froh-Auge, Strich.
        public static let joyStroke = 1.6
        /// Weitester Blick zur Seite.
        public static let eyeTravelX = 2.0
        /// Weitester Blick nach oben/unten.
        public static let eyeTravelY = 1.6
        /// Augen sinken bei Fehler.
        public static let eyeSink = 2.0
        /// Augen halb zu: so weit tiefer.
        public static let lidOffset = 1.4
        /// Abstand Gesicht zu Name.
        public static let labelGap = 8.0
        /// Luft rechts nach dem Namen.
        public static let labelPadding = 22.0
        /// Längster Name.
        public static let labelMax = 200.0
        /// Hinweis- und Fehlerpunkt.
        public static let noticeDot = 4.0
        /// Abstand des Punkts zur Ecke.
        public static let badgeInset = 8.0
        /// Innenrand der Fläche.
        public static let menuEdge = 8.0
        /// Zeilenhöhe im Menü (Mac).
        public static let menuRow = 28.0
        /// Text-Einzug in der Zeile.
        public static let menuRowPadding = 12.0
        /// Trennlinie, Einzug links und rechts.
        public static let separatorInset = 12.0
        /// Luft über und unter der Trennlinie.
        public static let separatorSpace = 4.0
        /// Kleinste Fläche, wenn wenig Platz ist.
        public static let menuMinHeight = 160.0
        /// Eingabefeld und Sprechleiste.
        public static let field = 40.0
        /// Rund-Knöpfe in der Fläche (Senden, Mikrofon, X, Stopp).
        public static let control = 28.0
        /// Schritt-Zeile, Anhang-Chip.
        public static let chip = 24.0
        /// Punkt im aufgeklappten Ablauf.
        public static let stepDot = 7.0
        /// Strich von Spinner und Ring-Fortschritt.
        public static let spinnerStroke = 1.5
        /// Fokusring, Strich.
        public static let focusRing = 2.0
        /// Fokusring, Abstand.
        public static let focusOffset = 1.0
        /// Kleinste Trefferfläche auf Touch. Die 40er-Pille bekommt 2 px unsichtbaren Rand oben und unten.
        public static let hitMin = 44.0
        /// Live-Text: Unschärfe beim Einblenden eines Worts.
        public static let wordInBlur = 3.0
        /// Live-Text: Wort steigt so viel auf.
        public static let wordInLift = 2.0
        /// Höhe der Pegellinie.
        public static let levelHeight = 24.0
        /// Punktabstand der Pegellinie.
        public static let levelDotGap = 4.0
    }
    public enum Radius {
        /// Pille und alle Flächen des Blobs.
        public static let pill = 20.0
        /// Menüzeile, Feld, Nutzerblase.
        public static let row = 14.0
        /// Codeblock, kleine Karten.
        public static let notice = 8.0
    }
    public enum Distance {
        /// Abstand zum Fenster- oder Bildschirmrand, wenn offen.
        public static let edge = 16.0
        /// Zeiger näher als das: wach.
        public static let wake = 212.0
        /// Wach bleibt er bis wake + wakeHold (Hysterese gegen Flackern).
        public static let wakeHold = 40.0
        /// Augen folgen innerhalb dieses Abstands.
        public static let eyeFollow = 200.0
        /// Auf diesen ersten px wächst der Blick von 0 auf voll.
        public static let eyeFollowRamp = 40.0
        /// Schnelles Vorbeiwischen weiter weg als das weckt nicht.
        public static let flingMin = 48.0
        /// Zeiger: ab dieser Strecke wird aus Klick Ziehen.
        public static let dragStart = 3.0
        /// Landet er näher als das an seinem Zuhause, fällt er zurück dorthin.
        public static let home = 200.0
        /// Plugin: ab hier zieht der Rand ihn beim Ziehen an (Gummiband).
        public static let magnet = 140.0
        /// Stärke des Gummibands (0 = keins, 1 = klebt).
        public static let magnetPull = 0.45
        /// iPhone: Landet er unten in diesem Band und nahe der Mitte, geht er nach Hause.
        public static let iosHomeBand = 160.0
        /// iPhone: halbe Breite der Heimzone um die Mitte.
        public static let iosHomeHalfWidth = 90.0
        /// iPhone: Abstand Zuhause über dem unteren Sicherheitsbereich.
        public static let iosHomeLift = 20.0
    }
    public enum Duration {
        /// Pille wird breiter oder schmaler.
        public static let width = 0.24
        /// Pille wird Fläche (Menü, Assistent) und zurück.
        public static let grow = 0.52
        /// Fliegt nach dem Loslassen an ihren Platz.
        public static let flight = 0.416
        /// Name ein- und ausblenden, Druck.
        public static let toggle = 0.2
        /// Name kommt nach der Breite.
        public static let labelDelay = 0.08
        /// Augen wechseln die Form.
        public static let eyes = 0.32
        /// Blinzeln.
        public static let blink = 0.14
        /// Wach: blinzelt nach interval + Zufall bis interval.
        public static let blinkInterval = 3.0
        /// Zwinkern beim Doppelklick.
        public static let wink = 1.7
        /// Hüpfer bei Fertig.
        public static let hop = 0.42
        /// Kopfschütteln bei Fehler.
        public static let shake = 0.48
        /// Hinweispunkt pulsiert.
        public static let pulse = 1.8
        /// Fertig und Fehler bleiben so lange sichtbar.
        public static let moodHold = 1.4
        /// Gesicht blüht zum Orb auf.
        public static let bloom = 0.3
        /// Eine Umdrehung des Spinners.
        public static let spinner = 0.8
        /// Bildtakt des Orbs (20 Bilder/s). Sonst keine Dauerschleife.
        public static let orbFrame = 0.05
        /// Umlauf erstes Licht.
        public static let orbOrbit1 = 7.0
        /// Umlauf zweites Licht (gegenläufig).
        public static let orbOrbit2 = 9.0
        /// Umlauf drittes Licht.
        public static let orbOrbit3 = 11.0
        /// Ohne Zuwendung so lange, dann Schlaf.
        public static let sleepAfter = 60.0
        /// Menüzeilen starten nach so viel.
        public static let menuReelDelay = 0.034
        /// Abstand zwischen zwei Menüzeilen.
        public static let reelStagger = 0.04
        /// Kippen einer Menüzeile.
        public static let reelTransform = 0.6
        /// Einblenden einer Menüzeile.
        public static let rowSequence = 0.36
        /// Zeiger muss so lange auf einer Zeile sein, bis sie heiß wird.
        public static let menuHover = 0.16
        /// Suchfeld rollt sich ab.
        public static let searchUnroll = 0.9
        /// Mindestzeitfenster für die Wurfgeschwindigkeit.
        public static let releaseSpan = 0.016
        /// iPhone: so lange halten, dann hebt er sich und lässt sich ziehen.
        public static let lift = 0.35
        /// Zweiter Tipp innerhalb davon = Doppeltippen.
        public static let doubleTap = 0.28
        /// Live-Text: Wort blendet ein.
        public static let wordIn = 0.32
        /// Takt von Pegel und Textstrom.
        public static let streamFrame = 0.033
        /// Kein Ton so lange: Pegel wird still. Beendet nichts.
        public static let quiet = 0.42
    }
    public enum Easing {
        /// Breite, Name, Zeilen.
        public static let standard = BlobCurve(0.2, 0.8, 0.2, 1.0)
        /// Flug an den Platz, leicht über das Ziel.
        public static let flight = BlobCurve(0.2, 1.15, 0.3, 1.0)
        /// Pille wird Fläche.
        public static let grow = BlobCurve(0.22, 1.08, 0.36, 1.0)
        /// Orb blüht auf.
        public static let bloom = BlobCurve(0.3, 1.42, 0.4, 1.0)
        /// Hüpfer hoch, Schütteln aus.
        public static let easeOut = BlobCurve(0.0, 0.0, 0.58, 1.0)
        /// Hüpfer runter.
        public static let easeIn = BlobCurve(0.42, 0.0, 1.0, 1.0)
        /// Schütteln.
        public static let easeInOut = BlobCurve(0.42, 0.0, 0.58, 1.0)
        /// Blinzeln, Spinner.
        public static let linear = BlobCurve(0.0, 0.0, 1.0, 1.0)
    }
    public enum Spring {
        /// Folgt dem Finger beim Ziehen (fast direkt).
        public static let follow = BlobSpring(response: 0.06, dampingFraction: 1.0)
        /// Abheben beim Halten (iPhone).
        public static let lift = BlobSpring(response: 0.26, dampingFraction: 1.0)
        /// Landen ohne Überschwingen (sanft abgelegt).
        public static let drop = BlobSpring(response: 0.4, dampingFraction: 1.0)
        /// Landen nach kräftigem Wurf, schwingt einmal nach.
        public static let settle = BlobSpring(response: 0.5, dampingFraction: 0.45)
    }
    public enum Scale {
        /// Gedrückt.
        public static let press = 0.96
        /// Abgehoben zum Ziehen (iPhone).
        public static let lift = 1.06
        /// Augen halb zu (Ruhe, Schlaf).
        public static let eyeShut = 0.15
        /// Augen bei Fehler.
        public static let eyeLow = 0.55
        /// Augen beim Zuhören.
        public static let eyeListen = 1.15
        /// Tiefster Punkt beim Blinzeln.
        public static let blink = 0.1
        /// Tiefster Punkt beim Zwinkern.
        public static let wink = 0.08
        /// Hinweispunkt auf dem Höhepunkt.
        public static let pulse = 2.0
        /// Orb startet so klein.
        public static let bloomFrom = 0.72
    }
    public enum Motion {
        /// Höhe des Hüpfers.
        public static let hop = 3.0
        /// Weite des Kopfschüttelns.
        public static let shake = 2.0
        /// Anzahl Hin-und-her.
        public static let shakes = 3.0
        /// px/s: schneller vorbei weckt nicht.
        public static let flingSpeed = 900.0
        /// Dehnung je px/s beim Ziehen.
        public static let stretchPerSpeed = 0.00012
        /// Größte Dehnung.
        public static let stretchMax = 0.16
        /// Abbremsen je ms beim Werfen. Wurfweite = v · d / (1 − d) / 1000.
        public static let deceleration = 0.998
        /// Zeigerproben für die Wurfgeschwindigkeit.
        public static let releaseSamples = 6.0
        /// Grad, aus denen eine Menüzeile einkippt.
        public static let reelTilt = 60.0
        /// Perspektive beim Einkippen.
        public static let reelPerspective = 600.0
        /// Ab dieser Zeile keine weitere Verzögerung.
        public static let reelMax = 14.0
        /// Blinzeln: Wendepunkt (0–1).
        public static let lidBlinkTurn = 0.5
        /// Zwinkern: zu ab.
        public static let lidWinkShut = 0.44
        /// Zwinkern: auf ab.
        public static let lidWinkOpen = 0.68
        /// Hinweispunkt: Höhepunkt (0–1).
        public static let pulsePeakAt = 0.5
    }
    public enum Orb {
        /// Durchmesser eines Lichts relativ zur Kugel.
        public static let spotShare = 0.58
        /// Umlaufradius relativ zum Licht.
        public static let orbitShare = 0.24
        /// Unschärfe der Lichter.
        public static let glowBlur = 2.4
        /// Glanzmitte x (0–1).
        public static let glossX = 0.35
        /// Glanzmitte y (0–1).
        public static let glossY = 0.28
        /// Glanz endet bei.
        public static let glossStop = 0.45
        /// Koordinatenraum der Augenkurven.
        public static let eyeBox = 28.0
        /// Versatz zweites Auge in der Box.
        public static let eyeGap = 8.0
        /// Ruhig.
        public static let glowOpen = 0.55
        /// Assistent offen.
        public static let glowCurious = 0.75
        /// Hört zu, antwortet.
        public static let glowListen = 0.95
        /// Fertig.
        public static let glowJoy = 0.72
        /// Fehler.
        public static let glowLow = 0.12
        /// Denkt, arbeitet.
        public static let glowBusy = 1.0
        /// Schlaf.
        public static let glowSleep = 0.14
        /// Grundtempo der Lichter.
        public static let paceOpen = 1.0
        public static let paceCurious = 1.4
        public static let paceListen = 2.3
        public static let paceJoy = 1.25
        public static let paceLow = 0.375
        public static let paceBusy = 3.3
        public static let paceSleep = 0.25
        /// Offen: senkrechte Kapsel. Werte: x0 y0, Kontrollpunkt x y, x1 y1, Strichstärke; Box 28.
        public static let curveOpen = [10.0, 12.0, 10.0, 14.0, 10.0, 16.0, 3.6]
        /// Neugierig: etwas länger.
        public static let curveCurious = [10.0, 11.2, 10.0, 14.0, 10.0, 16.8, 3.6]
        /// Schlaf: tiefer Strich.
        public static let curveSleep = [8.0, 16.2, 10.0, 16.2, 12.0, 16.2, 1.5]
        /// Zu (Blinzeln).
        public static let curveClosed = [8.0, 14.5, 10.0, 14.5, 12.0, 14.5, 1.5]
        /// Hört zu: offener Bogen nach unten.
        public static let curveListen = [8.0, 12.8, 10.0, 16.6, 12.0, 12.8, 1.5]
        /// Froh: Bogen nach oben.
        public static let curveJoy = [8.0, 15.6, 10.0, 11.6, 12.0, 15.6, 1.5]
        /// Fehler: kurz und tief.
        public static let curveLow = [10.0, 15.0, 10.0, 16.1, 10.0, 17.2, 3.6]
        /// Schaut zur Datei.
        public static let lookFile = [2.0, -1.2]
        /// Schaut aufs Feld, während du tippst.
        public static let lookTyping = [0.6, 0.2]
        /// Schaut nach unten auf die Arbeit.
        public static let lookWork = [0.4, 1.5]
        /// Schaut nach oben zur Seite.
        public static let lookThink = [-1.4, -1.5]
        /// Schaut zum Hinweispunkt.
        public static let lookNotice = [1.6, -1.4]
    }
    public enum Layer {
        /// Einblendung neben dem Blob.
        public static let toast = 4.0
        /// Der Blob über dem Inhalt.
        public static let blob = 6.0
        /// Während des Ziehens über allem.
        public static let drag = 8.0
    }
}
