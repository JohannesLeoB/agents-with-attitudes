import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct ConfiguratorCanvas: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        @Bindable var draws = draws
        let segments = draws.segments
        let total = draws.total
        let column = VStack(spacing: CGFloat(Tokens.Spacing.step24)) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Text(verbatim: appearance.string("draws.segments"))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .lineLimit(1)
                InputField(text: $draws.shorthand, placeholder: appearance.text("draws.segments.prompt"), labelKey: "draws.segments")
                    .monospacedDigit()
            }
            .frame(maxWidth: CGFloat(Tokens.Size.segmentFieldWidth))
            if !segments.isEmpty, total > 0 {
                elevation(segments, total: total)
            }
        }
        .padding(CGFloat(Tokens.Spacing.step32))
        .frame(maxWidth: .infinity)
        ViewThatFits(in: .vertical) {
            column.frame(maxHeight: .infinity)
            ScrollView { column }.scrollIndicators(.never)
        }
    }

    private func elevation(_ segments: [Segment], total: Int) -> some View {
        let width = CGFloat(min(Tokens.Size.elevationMaxWidth, max(Tokens.Size.elevationMinWidth, Double(total) * Tokens.Ratio.elevationScale)))
        let stroke = CGFloat(Tokens.Size.segmentStroke)
        let radius = CGFloat(Tokens.Radius.stroke)
        return VStack(spacing: 0) {
            UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: radius)
                .fill(appearance.color(\.ink))
                .frame(height: CGFloat(Tokens.Size.segmentTopHeight))
                .opacity(draws.isHidden(EditorKind.configurator.layers[1]) ? Tokens.Opacity.canvasHidden : 1)
            HStack(spacing: -stroke) {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    let kind = DrawsText.kind(segment, appearance)
                    SegmentTile(face: face(segment), label: Text(verbatim: kind),
                                help: Text(verbatim: appearance.format("draws.segment.label", String(index + 1), Format.number(segment.width), kind)),
                                selected: index == draws.selectedSegment) {
                        draws.selectSegment(index)
                    }
                    .frame(width: share(width, segment, total: total))
                }
            }
            .frame(height: CGFloat(Tokens.Size.segmentHeight))
            .opacity(draws.isHidden(EditorKind.configurator.layers[0]) ? Tokens.Opacity.canvasHidden : 1)
            Rectangle()
                .fill(appearance.color(\.inkSecondary))
                .frame(height: CGFloat(Tokens.Size.segmentPlinthHeight))
                .padding(.horizontal, CGFloat(Tokens.Size.segmentPlinthInset))
                .opacity(draws.isHidden(EditorKind.configurator.layers[2]) ? Tokens.Opacity.canvasHidden : 1)
            HStack(spacing: 0) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    Text(verbatim: Format.number(segment.width))
                        .designText(\.ink, size: Tokens.TextSize.small)
                        .monospacedDigit()
                        .lineLimit(1)
                        .frame(width: share(width, segment, total: total))
                        .padding(.top, CGFloat(Tokens.Spacing.step4))
                        .overlay(alignment: .leading) {
                            Rectangle().fill(appearance.color(\.inkTertiary)).frame(width: CGFloat(Tokens.Size.hairline))
                        }
                }
            }
            .padding(.top, CGFloat(Tokens.Spacing.step10))
            .overlay(alignment: .top) { Hairline(tone: \.inkTertiary) }
            Text(verbatim: appearance.format("draws.sum", Format.number(total)))
                .designText(\.inkSecondary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .padding(.top, CGFloat(Tokens.Spacing.step8))
        }
        .frame(width: width)
        .animation(appearance.ease(Tokens.Duration.toggle), value: segments)
    }

    private func share(_ width: CGFloat, _ segment: Segment, total: Int) -> CGFloat {
        width * CGFloat(segment.width) / CGFloat(total)
    }

    private func face(_ segment: Segment) -> SegmentFace {
        switch segment.kind {
        case .plain, .door: .door
        case .sink: .sink
        case .dishwasher: .appliance
        case .drawers: .drawers(segment.count)
        }
    }
}
