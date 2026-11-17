import Design
import SwiftUI

public struct DimensionChain: View {
    @Environment(\.appearance) private var appearance
    let widths: [Double]
    let labels: [String]
    let height: Double
    let stroke: Double
    let textSize: Double
    let strong: Bool

    public init(widths: [Double], labels: [String], height: Double, stroke: Double, textSize: Double, strong: Bool = false) {
        self.widths = widths
        self.labels = labels
        self.height = height
        self.stroke = stroke
        self.textSize = textSize
        self.strong = strong
    }

    public var body: some View {
        let ink = appearance.color(\.sheetInk)
        let line = height * Tokens.Ratio.planChainLine
        ZStack(alignment: .topLeading) {
            ChainShape(widths: widths, line: line, tick: height * Tokens.Ratio.planTick).stroke(ink, lineWidth: CGFloat(stroke))
            HStack(spacing: 0) {
                ForEach(Array(zip(widths, labels).enumerated()), id: \.offset) { _, pair in
                    Text(verbatim: pair.1)
                        .font(.face(textSize, weight: strong ? Tokens.Weight.medium : Tokens.Weight.regular))
                        .foregroundStyle(ink)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                        .frame(width: CGFloat(pair.0), height: CGFloat(line), alignment: .bottom)
                }
            }
        }
        .frame(width: CGFloat(widths.reduce(0, +)), height: CGFloat(height), alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

struct ChainShape: Shape {
    let widths: [Double]
    let line: Double
    let tick: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let total = widths.reduce(0, +)
        path.move(to: CGPoint(x: 0, y: line))
        path.addLine(to: CGPoint(x: total, y: line))
        var x = 0.0
        for width in [0] + widths {
            x += width
            path.move(to: CGPoint(x: x, y: line - tick))
            path.addLine(to: CGPoint(x: x, y: line + tick))
            path.move(to: CGPoint(x: x - tick / 2, y: line + tick / 2))
            path.addLine(to: CGPoint(x: x + tick / 2, y: line - tick / 2))
        }
        return path
    }
}
