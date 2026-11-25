import Design
import SwiftUI

public struct StackGlyph: View {
    @Environment(\.appearance) private var appearance
    let open: Bool
    let flap: Bool

    private static let box = Tokens.Glyph.stackBox
    private static let width = Tokens.Glyph.stackWidth
    private static let height = Tokens.Glyph.stackHeight
    private static let radius = 2.0
    private static let openX = Tokens.Glyph.stackOpenX
    private static let openY = Tokens.Glyph.stackOpenY
    private static let shutX = Tokens.Glyph.stackShutX
    private static let shutY = Tokens.Glyph.stackShutY
    private static let times = [Tokens.Duration.stackGlyphFirst, Tokens.Duration.stackGlyphSecond, Tokens.Duration.stackGlyphThird]
    private static let openDelays = [0, Tokens.Duration.stackGlyphSecondDelayOpen, Tokens.Duration.stackGlyphThirdDelayOpen]
    private static let shutDelays = [0, Tokens.Duration.stackGlyphSecondDelayClose, 0]
    private static let flapInset = 1.0
    private static let flapTop = Tokens.Glyph.stackFlapTop
    private static let flapDepth = Tokens.Glyph.stackFlapDepth

    public init(open: Bool, flap: Bool) {
        self.open = open
        self.flap = flap
    }

    public var body: some View {
        let box = CGFloat(Self.box)
        ZStack(alignment: .topLeading) {
            ForEach(Self.times.indices.reversed(), id: \.self) { index in
                sheet(top: index == 0)
                    .offset(x: CGFloat((open ? Self.openX : Self.shutX)[index]),
                            y: CGFloat((open ? Self.openY : Self.shutY)[index]))
                    .animation(appearance.ease(Self.times[index], Tokens.Easing.stackGlyphSpring,
                                               delay: (open ? Self.openDelays : Self.shutDelays)[index]),
                               value: open)
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
    }

    private var stroke: StrokeStyle {
        StrokeStyle(lineWidth: CGFloat(Tokens.Size.stackGlyphStroke), lineCap: .round, lineJoin: .round)
    }

    private func sheet(top: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(Self.radius))
        let inset = CGFloat(Self.flapInset)
        return ZStack(alignment: .topLeading) {
            shape.fill(appearance.color(\.lane))
            shape.stroke(style: stroke)
            if top && flap {
                StackFlap()
                    .stroke(style: stroke)
                    .frame(width: CGFloat(Self.width) - inset * 2, height: CGFloat(Self.flapDepth))
                    .scaleEffect(x: 1, y: open ? -1 : 1, anchor: .top)
                    .offset(x: inset, y: CGFloat(Self.flapTop))
                    .animation(open
                               ? appearance.ease(Tokens.Duration.flapOpen, Tokens.Easing.stackGlyphSpring, delay: Tokens.Duration.flapOpenDelay)
                               : appearance.ease(Tokens.Duration.flapClose, Tokens.Easing.deckClose),
                               value: open)
            }
        }
        .frame(width: CGFloat(Self.width), height: CGFloat(Self.height), alignment: .topLeading)
    }
}

private struct StackFlap: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
