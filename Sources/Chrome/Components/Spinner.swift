import Design
import SwiftUI

public enum SpinnerArc: Sendable {
    case thin
    case quarter
    case status

    private static let thinShare = Tokens.Glyph.spinnerThinShare
    private static let quarterShare = Tokens.Glyph.spinnerQuarterShare
    private static let statusShare = Tokens.Glyph.spinnerStatusShare

    var share: Double {
        switch self {
        case .thin: Self.thinShare
        case .quarter: Self.quarterShare
        case .status: Self.statusShare
        }
    }
}

public struct Spinner: View {
    @Environment(\.appearance) private var appearance
    let side: Double
    let arc: SpinnerArc
    let stroke: Double
    let duration: Double
    let tone: KeyPath<Colors, ColorValue>?
    let track: KeyPath<Colors, ColorValue>?
    let round: Bool
    @State private var turn = 0.0

    public init(side: Double = Tokens.Size.symbolSize, arc: SpinnerArc = .thin, stroke: Double = Tokens.Size.hairline,
                duration: Double = Tokens.Duration.thinking, tone: KeyPath<Colors, ColorValue>? = \.ink,
                track: KeyPath<Colors, ColorValue>? = nil, round: Bool = false) {
        self.side = side
        self.arc = arc
        self.stroke = stroke
        self.duration = duration
        self.tone = tone
        self.track = track
        self.round = round
    }

    public var body: some View {
        let line = CGFloat(stroke)
        let style = tone.map { AnyShapeStyle(appearance.color($0)) } ?? AnyShapeStyle(.foreground)
        ZStack {
            if let track {
                Circle().strokeBorder(appearance.color(track), lineWidth: line)
            }
            Circle()
                .inset(by: line / 2)
                .trim(from: 0, to: CGFloat(arc.share))
                .stroke(style, style: StrokeStyle(lineWidth: line, lineCap: round ? .round : .butt))
        }
        .frame(width: CGFloat(side), height: CGFloat(side))
        .rotationEffect(.radians(turn))
        .task {
            guard !appearance.still else { return }
            withAnimation(.linear(duration: duration).repeatForever(autoreverses: false)) { turn = 2 * .pi }
        }
    }
}
