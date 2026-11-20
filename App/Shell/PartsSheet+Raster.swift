import AppKit
import Chrome
import Design
import Shell
import SwiftUI

extension PartsSheet {
    static var titleBaseline: Double {
        let face = Typeface.font(size: Tokens.TextSize.body, weight: Tokens.Weight.medium)
        let box = Double(face.ascender - face.descender + face.leading)
        return Raster.head / 2 - box / 2 + Double(face.ascender)
    }

    func rasterValues() -> [String: Double] {
        let measure = Measure()
        return [
            "head": Raster.head, "row": Raster.row, "line": Raster.line, "section": Raster.section, "contentTop": Raster.contentTop,
            "mark": Raster.mark, "markEdge": Raster.markEdge, "textEdge": Raster.textEdge, "markGap": Raster.markGap,
            "listInset": Raster.listInset, "rowInset": Raster.rowInset, "gap": Raster.gap, "lineTop": Raster.lineTop,
            "indentStep": Tokens.Size.indentStep, "titleBaseline": Self.titleBaseline, "firstRow": Raster.head + Raster.contentTop,
            "headPadRight": Tokens.Size.headPadRight, "laneRest": Tokens.Size.laneRestWidth, "laneFolded": measure.foldedWidth,
            "laneMinimumLeft": measure.minimum[LaneKind.leading.index], "laneMinimumCenter": measure.minimum[LaneKind.center.index],
            "laneMinimumRight": measure.minimum[LaneKind.trailing.index], "gutter": measure.gutter, "edge": measure.edge,
            "strip": measure.strip, "laneRadius": Tokens.Radius.lane, "rowRadius": Tokens.Radius.row, "cardRadius": Tokens.Radius.card,
            "hairline": Tokens.Size.hairline, "textBody": Tokens.TextSize.body, "textSmall": Tokens.TextSize.small,
            "textTitle": Tokens.TextSize.title
        ]
    }

    func rasterView() -> AnyView {
        AnyView(RasterDesk(rows: sample.rasterRows, legend: lane, widths: desk.widths, measure: desk.measure))
    }
}

private struct RasterDesk: View {
    @Environment(\.appearance) private var appearance
    let rows: Int
    let legend: Double
    let widths: LaneWidths
    let measure: Measure

    private var firstRow: Double { Raster.head + Raster.contentTop }
    private var laneHeight: Double { firstRow + Double(rows) * Raster.row + Raster.contentTop }
    private var top: Double { measure.strip }
    private var lefts: [Double] { measure.lefts(widths) }
    private var desksRight: Double { lefts[LaneKind.trailing.index] + widths.trailing }
    private var legendLeft: Double { desksRight + measure.gutter }
    private var width: Double { legendLeft + legend + measure.edge }
    private var height: Double { top + laneHeight + measure.strip }

    var body: some View {
        let guide = appearance.color(\.signal)
        let faint = appearance.color(\.lineStrong)
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.lane))
        ZStack(alignment: .topLeading) {
            appearance.color(\.ground)
            ForEach(LaneKind.allCases, id: \.self) { kind in
                shape
                    .fill(appearance.color(\.lane))
                    .shadowLayers(shape, \.lane)
                    .frame(width: CGFloat(widths.width(kind)), height: CGFloat(laneHeight))
                    .offset(x: CGFloat(lefts[kind.index]), y: CGFloat(top))
            }
            ForEach(1...max(rows, 1), id: \.self) { step in
                line(from: point(lefts[0], top + firstRow + Double(step) * Raster.row),
                     to: point(desksRight, top + firstRow + Double(step) * Raster.row), faint, dashed: false)
            }
            line(from: point(lefts[0], top + Raster.head), to: point(legendLeft, top + Raster.head), guide, dashed: false)
            line(from: point(lefts[0], top + PartsSheet.titleBaseline), to: point(legendLeft, top + PartsSheet.titleBaseline), guide, dashed: true)
            line(from: point(lefts[0], top + firstRow), to: point(legendLeft, top + firstRow), guide, dashed: false)
            line(from: point(lefts[0], top + firstRow + Raster.row), to: point(legendLeft, top + firstRow + Raster.row), faint, dashed: false)
            ForEach(LaneKind.allCases, id: \.self) { kind in
                let left = lefts[kind.index]
                let reach = kind == .leading
                line(from: point(left + Raster.markEdge, reach ? measure.edge : top), to: point(left + Raster.markEdge, top + laneHeight), guide,
                     dashed: true)
                line(from: point(left + Raster.textEdge, top), to: point(left + Raster.textEdge, reach ? height - measure.edge : top + laneHeight),
                     guide, dashed: true)
                Circle()
                    .stroke(guide, style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.hairline), dash: [Tokens.Size.dash, Tokens.Size.dash].map { CGFloat($0) }))
                    .frame(width: CGFloat(Raster.mark), height: CGFloat(Raster.mark))
                    .offset(x: CGFloat(left + Raster.markEdge), y: CGFloat(top + firstRow + (Raster.row - Raster.mark) / 2))
                Rectangle()
                    .stroke(guide, style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.hairline), dash: [Tokens.Size.dash, Tokens.Size.dash].map { CGFloat($0) }))
                    .frame(width: CGFloat(widths.width(kind) - Raster.textEdge - Raster.rowInset - Raster.listInset), height: CGFloat(Raster.line))
                    .offset(x: CGFloat(left + Raster.textEdge), y: CGFloat(top + firstRow + Raster.lineTop))
            }
            label("partsSheet.raster.head", Raster.head, x: legendLeft, y: top + Raster.head)
            label("partsSheet.raster.baseline", PartsSheet.titleBaseline, x: legendLeft + legend / 2, y: top + PartsSheet.titleBaseline)
            label("partsSheet.raster.firstRow", firstRow, x: legendLeft + legend / 2, y: top + firstRow)
            label("partsSheet.raster.pitch", Raster.row, x: legendLeft, y: top + firstRow + Raster.row)
            label("partsSheet.raster.mark", Raster.mark, x: lefts[1] + Raster.markEdge + Raster.gap, y: measure.edge + Raster.line / 2)
            label("partsSheet.raster.textLine", Raster.line, x: lefts[1] + Raster.textEdge + Raster.gap, y: height - measure.edge - Raster.line / 2)
            label("partsSheet.raster.markEdge", Raster.markEdge, x: lefts[0] + Raster.markEdge + Raster.gap, y: measure.edge + Raster.line / 2)
            label("partsSheet.raster.textEdge", Raster.textEdge, x: lefts[0] + Raster.textEdge + Raster.gap, y: height - measure.edge - Raster.line / 2)
        }
        .frame(width: CGFloat(width), height: CGFloat(height), alignment: .topLeading)
    }

    private func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private func line(from start: CGPoint, to end: CGPoint, _ color: Color, dashed: Bool) -> some View {
        Path { path in
            path.move(to: start)
            path.addLine(to: end)
        }
        .stroke(color, style: StrokeStyle(lineWidth: CGFloat(Tokens.Size.hairline), dash: dashed ? [Tokens.Size.dash, Tokens.Size.dash].map { CGFloat($0) } : []))
    }

    private func label(_ key: String, _ value: Double, x: Double, y: Double) -> some View {
        Text(verbatim: appearance.format(key, PartsSheet.points(value)))
            .font(.face(Tokens.TextSize.small, weight: Tokens.Weight.medium))
            .monospacedDigit()
            .foregroundStyle(appearance.color(\.signal))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, CGFloat(Tokens.Spacing.step4))
            .frame(height: CGFloat(Raster.line))
            .background(Capsule().fill(appearance.color(\.ground)))
            .offset(x: CGFloat(x), y: CGFloat(y - Raster.line / 2))
    }
}

extension PartsSheet {
    static func points(_ value: Double) -> String {
        value.rounded() == value ? String(Int(value)) : String(format: "%.1f", value)
    }
}
