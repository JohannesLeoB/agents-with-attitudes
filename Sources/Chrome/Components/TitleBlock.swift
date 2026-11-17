import Design
import SwiftUI

public struct TitleCell: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let value: String
    public let wide: Bool

    public init(id: String, label: String, value: String, wide: Bool) {
        self.id = id
        self.label = label
        self.value = value
        self.wide = wide
    }
}

public struct TitleBlock: View {
    @Environment(\.appearance) private var appearance
    let cells: [TitleCell]
    let stamp: String
    let labelSize: Double
    let textSize: Double
    let stampSize: Double
    let stroke: Double
    let pad: Double

    public init(cells: [TitleCell], stamp: String, labelSize: Double, textSize: Double, stampSize: Double, stroke: Double, pad: Double) {
        self.cells = cells
        self.stamp = stamp
        self.labelSize = labelSize
        self.textSize = textSize
        self.stampSize = stampSize
        self.stroke = stroke
        self.pad = pad
    }

    private var rows: [[TitleCell]] {
        var rows: [[TitleCell]] = []
        for cell in cells {
            if !cell.wide, let last = rows.last, last.count == 1, !last[0].wide {
                rows[rows.count - 1].append(cell)
            } else {
                rows.append([cell])
            }
        }
        return rows
    }

    public var body: some View {
        let ink = appearance.color(\.sheetInk)
        let border = Rectangle().strokeBorder(ink, lineWidth: CGFloat(stroke))
        VStack(spacing: -CGFloat(stroke)) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: -CGFloat(stroke)) {
                    ForEach(row) { cell in
                        VStack(alignment: .leading, spacing: CGFloat(pad / 2)) {
                            Text(verbatim: cell.label)
                                .font(.face(labelSize))
                                .foregroundStyle(appearance.color(\.sheetInkTertiary))
                            Text(verbatim: cell.value.isEmpty ? " " : cell.value)
                                .font(.face(textSize, weight: Tokens.Weight.medium))
                                .foregroundStyle(ink)
                        }
                        .lineLimit(1)
                        .padding(CGFloat(pad))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(border)
                    }
                }
            }
            if !stamp.isEmpty {
                Text(verbatim: stamp)
                    .font(.face(stampSize, weight: Tokens.Weight.semibold))
                    .tracking(CGFloat(stampSize * Tokens.Ratio.planStampTracking))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .padding(CGFloat(pad))
                    .frame(maxWidth: .infinity)
                    .overlay(border)
            }
        }
    }
}
