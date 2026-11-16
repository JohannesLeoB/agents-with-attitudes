import Design
import Shell
import SwiftUI

public struct StackGlyph: View {
    @Environment(\.appearance) private var appearance
    let open: Bool
    let flap: Bool

    public init(open: Bool, flap: Bool) {
        self.open = open
        self.flap = flap
    }

    public var body: some View {
        let box = CGFloat(SheetValues.envelopeBox)
        ZStack(alignment: .topLeading) {
            ForEach([2, 1, 0], id: \.self) { index in
                sheet(top: index == 0)
                    .offset(x: CGFloat((open ? SheetValues.envelopeOpenX : SheetValues.envelopeShutX)[index]),
                            y: CGFloat((open ? SheetValues.envelopeOpenY : SheetValues.envelopeShutY)[index]))
                    .animation(appearance.ease(SheetValues.envelopeTimes[index], Tokens.Easing.envelopeSpring,
                                               delay: (open ? SheetValues.envelopeOpenDelays : SheetValues.envelopeShutDelays)[index]),
                               value: open)
            }
        }
        .frame(width: box, height: box, alignment: .topLeading)
    }

    private var stroke: StrokeStyle {
        StrokeStyle(lineWidth: CGFloat(Tokens.Size.envelopeStroke), lineCap: .round, lineJoin: .round)
    }

    private func sheet(top: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: CGFloat(SheetValues.envelopeRadius))
        let inset = CGFloat(SheetValues.envelopeFlapInset)
        return ZStack(alignment: .topLeading) {
            shape.fill(appearance.color(\.lane))
            shape.stroke(style: stroke)
            if top && flap {
                StackFlap()
                    .stroke(style: stroke)
                    .frame(width: CGFloat(SheetValues.envelopeWidth) - inset * 2, height: CGFloat(SheetValues.envelopeFlapDepth))
                    .scaleEffect(x: 1, y: open ? -1 : 1, anchor: .top)
                    .offset(x: inset, y: CGFloat(SheetValues.envelopeFlapTop))
                    .animation(open
                               ? appearance.ease(Tokens.Duration.flapOpen, Tokens.Easing.envelopeSpring, delay: Tokens.Duration.flapOpenDelay)
                               : appearance.ease(Tokens.Duration.flapClose, Tokens.Easing.deckClose),
                               value: open)
            }
        }
        .frame(width: CGFloat(SheetValues.envelopeWidth), height: CGFloat(SheetValues.envelopeHeight), alignment: .topLeading)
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
