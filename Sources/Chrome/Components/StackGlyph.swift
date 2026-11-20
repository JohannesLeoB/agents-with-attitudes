import Design
import Shell
import SwiftUI

public struct StackGlyph: View {
    @Environment(\.appearance) private var appearance
    let open: Bool
    let flap: Bool

    private static let box = 20.0
    private static let width = 14.0
    private static let height = 10.0
    private static let radius = 2.0
    private static let openX = [3.0, 3.0, 3.0]
    private static let openY = [4.0, 6.2, 8.4]
    private static let shutX = [2.0, 3.6, 5.2]
    private static let shutY = [7.0, 5.2, 3.4]
    private static let times = [Tokens.Duration.stackGlyphFirst, Tokens.Duration.stackGlyphSecond, Tokens.Duration.stackGlyphThird]
    private static let openDelays = [0, Tokens.Duration.stackGlyphSecondDelayOpen, Tokens.Duration.stackGlyphThirdDelayOpen]
    private static let shutDelays = [0, Tokens.Duration.stackGlyphSecondDelayClose, 0]
    private static let flapInset = 1.0
    private static let flapTop = 1.4
    private static let flapDepth = 4.2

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
