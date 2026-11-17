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
        case .open: OrbEyeCurve(SheetValues.orbEyeOpen)
        case .curious: OrbEyeCurve(SheetValues.orbEyeCurious)
        case .sleep: OrbEyeCurve(SheetValues.orbEyeSleep)
        case .closed: OrbEyeCurve(SheetValues.orbEyeClosed)
        case .listen: OrbEyeCurve(SheetValues.orbEyeListen)
        case .joy: OrbEyeCurve(SheetValues.orbEyeJoy)
        case .low: OrbEyeCurve(SheetValues.orbEyeLow)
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

public struct OrbFace: View {
    @Environment(\.appearance) private var appearance
    let size: Double
    let mood: OrbMood?
    let look: CGSize
    let busy: Bool
    @State private var travelled = 0.0
    @State private var since = Date()
    @State private var blinking = false

    public init(size: Double = Tokens.Size.symbolSize, mood: OrbMood? = .open, look: CGSize = .zero, busy: Bool = false) {
        self.size = size
        self.mood = mood
        self.look = look
        self.busy = busy
    }

    private var glow: Double { busy ? Tokens.Opacity.orbGlowBusy : mood?.glow ?? Tokens.Opacity.orbGlowOpen }

    private var pace: Double { busy ? Tokens.Ratio.orbPaceBusy : mood?.pace ?? 1 }

    public var body: some View {
        TimelineView(.animation(paused: appearance.still)) { context in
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
                OrbEyes(curve: shown.curve, look: appearance.still ? .zero : look)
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
        let spot = side * CGFloat(SheetValues.orbSpot)
        let orbits = [Tokens.Duration.orbOrbitFirst, Tokens.Duration.orbOrbitSecond, Tokens.Duration.orbOrbitThird]
        let colors = [appearance.mood(\.coral), appearance.mood(\.apricot), appearance.mood(\.rose)]
        let reach = appearance.still ? 0 : Double(spot) * SheetValues.orbOrbit
        return ZStack {
            appearance.color(\.orb)
            ForEach(0..<SheetValues.orbCount, id: \.self) { index in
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
                center: UnitPoint(x: SheetValues.orbGlossX, y: SheetValues.orbGlossY),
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
        let rx = 2.0.squareRoot() * max(SheetValues.orbGlossX, 1 - SheetValues.orbGlossX)
        let ry = 2.0.squareRoot() * max(SheetValues.orbGlossY, 1 - SheetValues.orbGlossY)
        return side * CGFloat(SheetValues.orbGlossStop * (rx + ry) / 2)
    }
}

struct OrbEyes: Shape {
    var curve: OrbEyeCurve
    var look: CGSize

    var animatableData: AnimatablePair<OrbEyeCurve, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(curve, AnimatablePair(look.width, look.height)) }
        set {
            curve = newValue.first
            look = CGSize(width: newValue.second.first, height: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        let unit = rect.width / CGFloat(SheetValues.orbEyeBox)
        let values = curve.values
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + (CGFloat(x) + look.width) * unit, y: rect.minY + (CGFloat(y) + look.height) * unit)
        }
        var path = Path()
        for shift in [0, SheetValues.orbEyeGap] {
            path.move(to: point(values[0] + shift, values[1]))
            path.addQuadCurve(to: point(values[4] + shift, values[5]), control: point(values[2] + shift, values[3]))
        }
        return path.strokedPath(StrokeStyle(lineWidth: CGFloat(values[6]) * unit, lineCap: .round, lineJoin: .round))
    }
}

struct OrbEyeCurve: VectorArithmetic, Sendable {
    var values: [Double]

    init(_ values: [Double]) {
        self.values = values
    }

    static var zero: OrbEyeCurve { OrbEyeCurve(Array(repeating: 0, count: SheetValues.orbEyeOpen.count)) }

    static func + (lhs: OrbEyeCurve, rhs: OrbEyeCurve) -> OrbEyeCurve {
        OrbEyeCurve(zip(lhs.padded, rhs.padded).map(+))
    }

    static func - (lhs: OrbEyeCurve, rhs: OrbEyeCurve) -> OrbEyeCurve {
        OrbEyeCurve(zip(lhs.padded, rhs.padded).map(-))
    }

    mutating func scale(by rhs: Double) {
        values = padded.map { $0 * rhs }
    }

    var magnitudeSquared: Double {
        padded.reduce(0) { $0 + $1 * $1 }
    }

    private var padded: [Double] {
        values.count == SheetValues.orbEyeOpen.count ? values : Array(repeating: 0, count: SheetValues.orbEyeOpen.count)
    }
}
