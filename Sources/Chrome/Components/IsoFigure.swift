import Design
import SwiftUI

public enum IsoTone: Hashable, Sendable {
    case top
    case front
    case side
    case inlay
}

public struct IsoMark: Sendable {
    public let points: [CGPoint]
    public let tone: IsoTone

    public init(points: [CGPoint], tone: IsoTone) {
        self.points = points
        self.tone = tone
    }
}

public struct IsoFigure: View {
    @Environment(\.appearance) private var appearance
    let marks: [IsoMark]
    let width: Double
    let height: Double
    let stroke: Double
    let fine: Double

    public init(marks: [IsoMark], width: Double, height: Double, stroke: Double, fine: Double) {
        self.marks = marks
        self.width = width
        self.height = height
        self.stroke = stroke
        self.fine = fine
    }

    public var body: some View {
        let ink = appearance.color(\.sheetInk)
        let fills: [IsoTone: Color] = [.top: appearance.color(\.sheet), .front: appearance.color(\.sheetWell),
                                       .side: appearance.color(\.sheetLine), .inlay: appearance.color(\.sheetLineStrong)]
        Canvas { context, _ in
            for mark in marks where mark.points.count > 1 {
                var path = Path()
                path.addLines(mark.points)
                if let fill = fills[mark.tone] {
                    path.closeSubpath()
                    context.fill(path, with: .color(fill))
                    context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: CGFloat(stroke), lineJoin: .round))
                } else {
                    context.stroke(path, with: .color(ink), lineWidth: CGFloat(fine))
                }
            }
        }
        .frame(width: CGFloat(width), height: CGFloat(height))
        .accessibilityHidden(true)
    }
}
