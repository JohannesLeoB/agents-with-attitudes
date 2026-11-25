import Design
import SwiftUI

public enum TextFit: Sendable {
    case wrap
    case whole
    case middle
}

public struct FieldRow<Trailing: View>: View {
    @Environment(\.appearance) private var appearance
    private(set) var label: Text?
    let sub: Text?
    let line: Bool
    let labelWidth: Double?
    let labelGap: Double
    let labelFit: TextFit
    let subFit: TextFit
    /// The row lies in the lane's bottom corner: its trailing control sits concentric with the corner.
    let corner: Bool
    let trailing: Trailing
    @State private var width: CGFloat?

    public init(label: Text, sub: Text? = nil, line: Bool = true, labelWidth: Double? = nil, labelGap: Double = Tokens.Spacing.step8,
                labelFit: TextFit = .wrap, subFit: TextFit = .wrap, corner: Bool = false, @ViewBuilder trailing: () -> Trailing) {
        self.label = label
        self.sub = sub
        self.line = line
        self.labelWidth = labelWidth
        self.labelGap = labelGap
        self.labelFit = labelFit
        self.subFit = subFit
        self.corner = corner
        self.trailing = trailing()
    }

    /// A row without a label: its controls stand where values stand, as in a form's closing row.
    public init(sub: Text? = nil, line: Bool = true, @ViewBuilder trailing: () -> Trailing) {
        self.init(label: Text(verbatim: ""), sub: sub, line: line, trailing: trailing)
        self.label = nil
    }

    private var room: CGFloat? {
        width.map { max(0, $0 - 2 * Raster.markEdge + CGFloat(Tokens.Size.confirmPillOffset)) }
    }

    public var body: some View {
        Group {
            if let labelWidth {
                HStack(spacing: CGFloat(labelGap)) {
                    (label ?? Text(verbatim: "")).hyphenating.designText(\.inkTertiary, Tokens.TextStyle.caption).frame(width: CGFloat(labelWidth), alignment: .leading)
                    trailing
                }
            } else {
                FieldRowLayout(gap: CGFloat(Tokens.Spacing.step12), rise: CGFloat(Tokens.Spacing.step4), minimum: CGFloat(Tokens.Size.fieldLabelMinWidth)) {
                    VStack(alignment: .leading, spacing: 0) {
                        if let label {
                            label.hyphenating
                                .lineLimit(labelFit == .wrap ? 2 : 1)
                                .truncationMode(labelFit == .middle ? .middle : .tail)
                                .fixedSize(horizontal: labelFit == .whole, vertical: true)
                                .help(label)
                                .typeStyle(Tokens.TextStyle.body)
                                .foregroundStyle(appearance.color(\.ink))
                        }
                        if let sub {
                            sub
                                .lineLimit(subFit == .middle ? 2 : nil)
                                .truncationMode(subFit == .middle ? .middle : .tail)
                                .help(subFit == .middle ? sub : Text(verbatim: ""))
                                .typeStyle(Tokens.TextStyle.caption, line: Tokens.TextStyle.caption.lineHeight)
                                .monospacedDigit()
                                .foregroundStyle(appearance.color(\.inkTertiary))
                                .fixedSize(horizontal: subFit == .whole, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: CGFloat(Tokens.Spacing.step12)) { trailing }
                        .environment(\.pillRoom, room)
                }
                .padding(.vertical, Raster.contentTop)
            }
        }
        .padding(.leading, Raster.markEdge)
        .padding(.trailing, corner ? Raster.cornerInset : Raster.markEdge)
        .frame(minHeight: CGFloat(Tokens.Size.formRowHeight))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .overlay(alignment: .bottom) {
            if line {
                Hairline().padding(.horizontal, Raster.markEdge)
            }
        }
    }
}

struct FieldRowLayout: Layout {
    let gap: CGFloat
    let rise: CGFloat
    let minimum: CGFloat

    private struct Plan {
        let trailing: CGFloat
        let label: CGFloat
        let stacked: Bool
    }

    private func plan(_ width: CGFloat, _ subviews: Subviews) -> Plan {
        let label = subviews[0].sizeThatFits(.unspecified).width
        let ideal = subviews[1].sizeThatFits(.unspecified).width
        let least = subviews[1].sizeThatFits(ProposedViewSize(width: 0, height: nil)).width
        if label == 0 {
            return Plan(trailing: min(ideal, width), label: 0, stacked: false)
        }
        let room = max(0, width - gap)
        if label + ideal <= room {
            return Plan(trailing: ideal, label: room - ideal, stacked: false)
        }
        if least > room - min(label, minimum) {
            return Plan(trailing: min(ideal, width), label: width, stacked: true)
        }
        let floor = min(label, max(minimum, room * (1 - CGFloat(Tokens.Ratio.fieldValueMax))))
        let trailing = min(ideal, max(least, room - floor))
        return Plan(trailing: trailing, label: room - trailing, stacked: false)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let width = proposal.width ?? (subviews[0].sizeThatFits(.unspecified).width + gap + subviews[1].sizeThatFits(.unspecified).width)
        let plan = plan(width, subviews)
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: plan.label, height: nil))
        let trailing = subviews[1].sizeThatFits(ProposedViewSize(width: plan.trailing, height: nil))
        let height = plan.stacked ? label.height + rise + trailing.height : max(label.height, trailing.height)
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let plan = plan(bounds.width, subviews)
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: plan.label, height: nil))
        let trailing = subviews[1].sizeThatFits(ProposedViewSize(width: plan.trailing, height: nil))
        if plan.stacked {
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(width: plan.label, height: label.height))
            subviews[1].place(at: CGPoint(x: max(bounds.minX, bounds.maxX - trailing.width), y: bounds.maxY), anchor: .bottomLeading,
                              proposal: ProposedViewSize(width: plan.trailing, height: trailing.height))
            return
        }
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(width: plan.label, height: label.height))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
                          proposal: ProposedViewSize(width: plan.trailing, height: trailing.height))
    }
}

extension Text {
    /// A leading soft hyphen lets the line breaker split long words at syllables instead of between any two letters.
    var hyphenating: Text { Text("\u{00AD}\(self)") }
}
