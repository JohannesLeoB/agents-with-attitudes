import Design
import SwiftUI

public enum OrbMood: Sendable, Equatable, CaseIterable {
    case open
    case curious
    case sleep
    case closed
    case listen
    case joy
    case low

    var curve: OrbEyeCurve {
        switch self {
        case .open: .open
        case .curious: .curious
        case .sleep: .sleep
        case .closed: .closed
        case .listen: .listen
        case .joy: .joy
        case .low: .low
        }
    }

    var blinks: Bool { self == .open || self == .curious }

    var glow: Double {
        switch self {
        case .open, .closed: Tokens.Opacity.orbGlowOpen
        case .curious: Tokens.Opacity.orbGlowCurious
        case .sleep: Tokens.Opacity.orbSleep
        case .listen: Tokens.Opacity.orbGlowListen
        case .joy: Tokens.Opacity.orbGlowJoy
        case .low: Tokens.Opacity.orbGlowLow
        }
    }

    var pace: Double {
        switch self {
        case .open, .closed: 1
        case .curious: Tokens.Ratio.orbPaceCurious
        case .sleep: Tokens.Ratio.orbPaceSleep
        case .listen: Tokens.Ratio.orbPaceListen
        case .joy: Tokens.Ratio.orbPaceJoy
        case .low: Tokens.Ratio.orbPaceLow
        }
    }
}

public enum OrbLook: Sendable, Equatable {
    case ahead
    case file
    case typing
    case work
    case think
    case notice

    private static let fileOffset = offset(Tokens.Glyph.orbLookFile)
    private static let typingOffset = offset(Tokens.Glyph.orbLookTyping)
    private static let workOffset = offset(Tokens.Glyph.orbLookWork)
    private static let thinkOffset = offset(Tokens.Glyph.orbLookThink)
    private static let noticeOffset = offset(Tokens.Glyph.orbLookNotice)

    private static func offset(_ point: [Double]) -> CGSize {
        CGSize(width: point[0], height: point[1])
    }

    var offset: CGSize {
        switch self {
        case .ahead: .zero
        case .file: Self.fileOffset
        case .typing: Self.typingOffset
        case .work: Self.workOffset
        case .think: Self.thinkOffset
        case .notice: Self.noticeOffset
        }
    }
}

public struct OrbFace: View {
    @Environment(\.appearance) private var appearance
    let size: Double
    let mood: OrbMood?
    let look: OrbLook
    let busy: Bool
    @State private var travelled = 0.0
    @State private var since = Date()
    @State private var blinking = false

    private static let spotShare = Tokens.Glyph.orbSpotShare
    private static let orbitShare = Tokens.Glyph.orbOrbitShare
    private static let glossCenter = UnitPoint(x: Tokens.Glyph.orbGlossX, y: Tokens.Glyph.orbGlossY)
    private static let glossStop = Tokens.Glyph.orbGlossStop

    public init(size: Double = Tokens.Size.symbolSize, mood: OrbMood? = .open, look: OrbLook = .ahead, busy: Bool = false) {
        self.size = size
        self.mood = mood
        self.look = look
        self.busy = busy
    }

    private var glow: Double { busy ? Tokens.Opacity.orbGlowBusy : mood?.glow ?? Tokens.Opacity.orbGlowOpen }

    private var pace: Double { busy ? Tokens.Ratio.orbPaceBusy : mood?.pace ?? 1 }

    @Environment(\.controlActiveState) private var activity

    public var body: some View {
        TimelineView(.animation(minimumInterval: Tokens.Duration.orbFrame, paused: appearance.still || activity == .inactive)) { context in
            orb(elapsed: appearance.still ? 0 : travelled + context.date.timeIntervalSince(since) * pace)
        }
        .onChange(of: pace) { old, _ in
            let now = Date()
            travelled += now.timeIntervalSince(since) * old
            since = now
        }
        .overlay {
            if let mood {
                let shown = blinking && mood.blinks ? OrbMood.closed : mood
                OrbEyes(curve: shown.curve, look: appearance.still ? .zero : look.offset)
                    .fill(appearance.color(\.orbEye))
                    .animation(appearance.ease(blinking ? Tokens.Duration.blobBlinkClose : Tokens.Duration.blobEyes), value: shown)
                    .animation(appearance.ease(Tokens.Duration.blobEyes), value: look)
            }
        }
        .frame(width: CGFloat(size), height: CGFloat(size))
        .accessibilityHidden(true)
        .task(id: mood) { await blink() }
    }

    private func blink() async {
        guard let mood, mood.blinks, !appearance.still else { return }
        while !Task.isCancelled {
            let pause = Tokens.Duration.blobBlinkInterval + Double.random(in: 0..<Tokens.Duration.blobBlinkInterval)
            try? await Task.sleep(for: .seconds(pause))
            guard !Task.isCancelled else { return }
            blinking = true
            try? await Task.sleep(for: .seconds(Tokens.Duration.blobBlinkClose))
            blinking = false
        }
    }

    private func orb(elapsed: Double) -> some View {
        let side = CGFloat(size)
        let spot = side * CGFloat(Self.spotShare)
        let orbits = [Tokens.Duration.orbOrbitFirst, Tokens.Duration.orbOrbitSecond, Tokens.Duration.orbOrbitThird]
        let colors = [appearance.mood(\.coral), appearance.mood(\.apricot), appearance.mood(\.rose)]
        let reach = appearance.still ? 0 : Double(spot) * Self.orbitShare
        return ZStack {
            appearance.color(\.orb)
            ForEach(0..<Tokens.Count.orbDots, id: \.self) { index in
                let direction: Double = index == 1 ? -1 : 1
                let angle = 2 * Double.pi * elapsed / orbits[index] * direction
                Circle()
                    .fill(colors[index])
                    .frame(width: spot, height: spot)
                    .blur(radius: CGFloat(Tokens.Size.orbGlowBlur))
                    .blendMode(.screen)
                    .offset(x: CGFloat(cos(angle) * reach), y: CGFloat(sin(angle) * reach))
            }
            .opacity(glow)
            RadialGradient(
                colors: [appearance.color(\.orbGloss), appearance.color(\.orbGloss).opacity(0)],
                center: Self.glossCenter,
                startRadius: 0,
                endRadius: glossRadius(side)
            )
        }
        .compositingGroup()
        .frame(width: side, height: side)
        .clipShape(Circle())
        .ring(Circle(), appearance.color(\.orbRim))
        .animation(appearance.ease(Tokens.Duration.blobEyes), value: glow)
    }

    private func glossRadius(_ side: CGFloat) -> CGFloat {
        let rx = 2.0.squareRoot() * max(Self.glossCenter.x, 1 - Self.glossCenter.x)
        let ry = 2.0.squareRoot() * max(Self.glossCenter.y, 1 - Self.glossCenter.y)
        return side * CGFloat(Self.glossStop * (rx + ry) / 2)
    }
}

struct OrbEyes: Shape {
    var curve: OrbEyeCurve
    var look: CGSize

    private static let box = Tokens.Glyph.orbEyeBox
    private static let gap = Tokens.Glyph.orbEyeGap

    var animatableData: AnimatablePair<OrbEyeCurve, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(curve, AnimatablePair(look.width, look.height)) }
        set {
            curve = newValue.first
            look = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        let unit = rect.width / CGFloat(Self.box)
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + (CGFloat(x) + look.width) * unit, y: rect.minY + (CGFloat(y) + look.height) * unit)
        }
        var path = Path()
        for shift in [0, Self.gap] {
            path.move(to: point(curve.startX + shift, curve.startY))
            path.addQuadCurve(to: point(curve.endX + shift, curve.endY), control: point(curve.controlX + shift, curve.controlY))
        }
        return path.strokedPath(StrokeStyle(lineWidth: CGFloat(curve.width) * unit, lineCap: .round, lineJoin: .round))
    }
}

struct OrbEyeCurve: VectorArithmetic, Sendable {
    var startX: Double
    var startY: Double
    var controlX: Double
    var controlY: Double
    var endX: Double
    var endY: Double
    var width: Double

    private var parts: [Double] { [startX, startY, controlX, controlY, endX, endY, width] }

    fileprivate init(_ parts: [Double]) {
        startX = parts[Part.startX.rawValue]
        startY = parts[Part.startY.rawValue]
        controlX = parts[Part.controlX.rawValue]
        controlY = parts[Part.controlY.rawValue]
        endX = parts[Part.endX.rawValue]
        endY = parts[Part.endY.rawValue]
        width = parts[Part.width.rawValue]
    }

    init(start: (Double, Double), control: (Double, Double), end: (Double, Double), width: Double) {
        self.init([start.0, start.1, control.0, control.1, end.0, end.1, width])
    }

    static var zero: OrbEyeCurve { OrbEyeCurve(Array(repeating: 0, count: Part.allCases.count)) }

    static func + (lhs: OrbEyeCurve, rhs: OrbEyeCurve) -> OrbEyeCurve {
        OrbEyeCurve(zip(lhs.parts, rhs.parts).map(+))
    }

    static func - (lhs: OrbEyeCurve, rhs: OrbEyeCurve) -> OrbEyeCurve {
        OrbEyeCurve(zip(lhs.parts, rhs.parts).map(-))
    }

    mutating func scale(by rhs: Double) {
        self = OrbEyeCurve(parts.map { $0 * rhs })
    }

    var magnitudeSquared: Double {
        parts.reduce(0) { $0 + $1 * $1 }
    }

    private enum Part: Int, CaseIterable {
        case startX, startY, controlX, controlY, endX, endY, width
    }
}

extension OrbEyeCurve {
    fileprivate static let open = OrbEyeCurve(Tokens.Glyph.orbEyeOpen)
    fileprivate static let curious = OrbEyeCurve(Tokens.Glyph.orbEyeCurious)
    fileprivate static let sleep = OrbEyeCurve(Tokens.Glyph.orbEyeSleep)
    fileprivate static let closed = OrbEyeCurve(Tokens.Glyph.orbEyeClosed)
    fileprivate static let listen = OrbEyeCurve(Tokens.Glyph.orbEyeListen)
    fileprivate static let joy = OrbEyeCurve(Tokens.Glyph.orbEyeJoy)
    fileprivate static let low = OrbEyeCurve(Tokens.Glyph.orbEyeLow)
}
