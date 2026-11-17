import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct InspectorField: Identifiable {
    let id: String
    let label: Text
    let value: Text
    let level: CertaintyDot.Level?
}

struct InspectorRow: View {
    @Environment(\.appearance) private var appearance
    let field: InspectorField

    var body: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            field.label
                .designText(\.inkTertiary, size: Tokens.TextSize.small)
                .lineLimit(1)
                .frame(width: CGFloat(Tokens.Size.inspectorLabelWidth), alignment: .leading)
            field.value
                .designText(field.level == nil ? \.inkTertiary : \.ink, size: Tokens.TextSize.body)
                .monospacedDigit()
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let level = field.level {
                CertaintyDot(level: level, label: appearance.text(InspectorLane.certaintyKey(level)))
            }
        }
        .frame(height: CGFloat(Tokens.Size.inspectorRowHeight))
        .overlay(alignment: .bottom) { Hairline() }
    }
}

struct InspectorLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: DeskState

    var body: some View {
        let layers = draws.editor.layers
        VStack(spacing: 0) {
            LaneHead(lane: .trailing) {
                HeaderTitle(text: appearance.text("draws.layers"))
                Text(verbatim: Format.number(layers.count))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                Spacer(minLength: 0)
                LaneTools(desk: desk, lane: .trailing, name: appearance.string("draws.layers"))
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: CGFloat(Tokens.Spacing.step2)) {
                        ForEach(layers) { layer in
                            let visible = !draws.isHidden(layer)
                            LayerLine(tone: DrawsIcon.tone(layer.tone, appearance), name: appearance.text(layer.key), count: count(layer),
                                      visible: visible,
                                      help: appearance.format(visible ? "draws.layer.hide" : "draws.layer.show", appearance.string(layer.key))) {
                                draws.toggle(layer)
                            }
                        }
                    }
                    .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
                    .padding(.bottom, CGFloat(Tokens.Spacing.step8))
                    Hairline().padding(.horizontal, CGFloat(Tokens.Spacing.step20))
                    switch draws.editor {
                    case .configurator:
                        SegmentPanel(draws: draws)
                        section { ZoneList(draws: draws) }
                        section { MaterialList(draws: draws) }
                        section { RoomChoice(draws: draws) }
                        section { configurator }
                    case .plan:
                        PlanPanel(draws: draws)
                    case .draw, .board, .render:
                        SectionMark(label: appearance.text("draws.inspector"), detail: appearance.text("draws.inspector.none"))
                            .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
                    }
                }
                .padding(.bottom, CGFloat(Tokens.Spacing.step16))
            }
            .scrollIndicators(.never)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func section<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Hairline()
            content()
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
    }

    private func count(_ layer: EditorLayer) -> String? {
        let count: Int? = switch layer {
        case .base: draws.segments.count
        case .top, .plinth: 1
        case .view, .dimensions: draws.zones.count
        case .differences: draws.changes.values.map(\.count).reduce(0, +)
        default: nil
        }
        return count.flatMap { $0 > 0 ? Format.number($0) : nil }
    }

    private var configurator: some View {
        @Bindable var draws = draws
        let start = EditionEngine.bandStart(total: draws.total)
        return VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
            SectionMark(label: appearance.text("draws.variants"))
            HStack(spacing: CGFloat(Tokens.Spacing.step6)) {
                ForEach(["A", "B", "C"], id: \.self) { letter in
                    variant(letter)
                }
            }
            SectionMark(label: appearance.text("draws.priceband"))
            PriceBand(from: appearance.text("draws.price.from"), note: appearance.text("draws.price.live"), to: appearance.text("draws.price.to"),
                      start: start, share: EditionEngine.bandShare(count: draws.segments.count, start: start))
            SectionMark(label: appearance.text("draws.stage"))
            SegmentedControl(options: Stage.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) }, selection: $draws.stage)
            if draws.stage == .planning && draws.surveyChanged {
                Notice(kind: .warning, title: appearance.text("draws.notice.survey"), text: nil) {
                    Glyph(.alert)
                } actions: {
                    EmptyView()
                }
            }
        }
    }

    private func variant(_ letter: String) -> some View {
        let on = draws.variant == letter
        let shape = RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row))
        return Button(action: { draws.variant = letter }) {
            VStack(spacing: 0) {
                Text(verbatim: letter)
                    .designText(on ? \.onInverse : \.ink, size: Tokens.TextSize.body, weight: .medium)
                appearance.text(letter == "A" ? "draws.variant.base" : "draws.variant.delta")
                    .designText(on ? \.onInverseSecondary : \.inkTertiary, size: Tokens.TextSize.small)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .frame(height: CGFloat(Tokens.Size.variantHeight))
            .background(shape.fill(on ? appearance.color(\.inverse) : appearance.color(\.well)))
            .contentShape(shape)
        }
        .buttonStyle(PressScaleButtonStyle(scale: Tokens.Scale.pressButton))
        .accessibilityAddTraits(on ? .isSelected : [])
        .animation(appearance.ease(Tokens.Duration.hover), value: on)
    }

    static func certaintyKey(_ level: CertaintyDot.Level) -> String {
        switch level {
        case .sure: "draws.certainty.measured"
        case .likely: "draws.certainty.adopted"
        case .guess: "draws.certainty.estimated"
        }
    }
}
