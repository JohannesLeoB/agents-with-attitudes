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

    private static let fileOffset = CGSize(width: 2, height: -1.2)
    private static let typingOffset = CGSize(width: 0.6, height: 0.2)
    private static let workOffset = CGSize(width: 0.4, height: 1.5)
    private static let thinkOffset = CGSize(width: -1.4, height: -1.5)
    private static let noticeOffset = CGSize(width: 1.6, height: -1.4)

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

    private static let spotShare = 0.58
    private static let orbitShare = 0.24
    private static let glossCenter = UnitPoint(x: 0.35, y: 0.28)
    private static let glossStop = 0.45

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
        .overlay(Circle().strokeBorder(appearance.color(\.orbRim), lineWidth: CGFloat(Tokens.Size.hairline)))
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

    private static let box = 28.0
    private static let gap = 8.0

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

    private init(_ parts: [Double]) {
        startX = parts[0]
        startY = parts[1]
        controlX = parts[Part.controlX]
        controlY = parts[Part.controlY]
        endX = parts[Part.endX]
        endY = parts[Part.endY]
        width = parts[Part.width]
    }

    init(start: (Double, Double), control: (Double, Double), end: (Double, Double), width: Double) {
        self.init([start.0, start.1, control.0, control.1, end.0, end.1, width])
    }

    static var zero: OrbEyeCurve { OrbEyeCurve(Array(repeating: 0, count: Part.count)) }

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

    private enum Part {
        fileprivate static let controlX = 2
        fileprivate static let controlY = 3
        fileprivate static let endX = 4
        fileprivate static let endY = 5
        fileprivate static let width = 6
        fileprivate static let count = 7
    }
}

extension OrbEyeCurve {
    fileprivate static let open = OrbEyeCurve(start: (10, 12), control: (10, 14), end: (10, 16), width: 3.6)
    fileprivate static let curious = OrbEyeCurve(start: (10, 11.2), control: (10, 14), end: (10, 16.8), width: 3.6)
    fileprivate static let sleep = OrbEyeCurve(start: (8, 16.2), control: (10, 16.2), end: (12, 16.2), width: 1.5)
    fileprivate static let closed = OrbEyeCurve(start: (8, 14.5), control: (10, 14.5), end: (12, 14.5), width: 1.5)
    fileprivate static let listen = OrbEyeCurve(start: (8, 12.8), control: (10, 16.6), end: (12, 12.8), width: 1.5)
    fileprivate static let joy = OrbEyeCurve(start: (8, 15.6), control: (10, 11.6), end: (12, 15.6), width: 1.5)
    fileprivate static let low = OrbEyeCurve(start: (10, 15), control: (10, 16.1), end: (10, 17.2), width: 3.6)
}
