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
    let level: CertaintyDot.Level
}

struct InspectorLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: DeskState
    let mail: (String, String) -> Bool
    let canMail: () -> Bool

    var body: some View {
        let layers = draws.editor.layers
        VStack(spacing: 0) {
            LaneHead(lane: .trailing) {
                HeaderTitle(text: appearance.text("draws.layers"))
                Text(verbatim: Format.number(layers.count))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    .monospacedDigit()
                Spacer(minLength: 0)
                DrawsHeadTools(desk: desk, lane: .trailing, name: appearance.string("draws.layers"))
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
                    inspector
                    if draws.editor == .configurator {
                        Hairline().padding(.horizontal, CGFloat(Tokens.Spacing.step20))
                        configurator
                    }
                }
                .padding(.bottom, CGFloat(Tokens.Spacing.step16))
            }
            .scrollIndicators(.never)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func count(_ layer: EditorLayer) -> String? {
        guard draws.editor == .configurator else { return nil }
        return Format.number(layer == EditorKind.configurator.layers[0] ? draws.segments.count : 1)
    }

    private var fields: [InspectorField] {
        guard let segment = draws.selected else { return [] }
        return [
            InspectorField(id: "width", label: appearance.text("draws.field.width"),
                           value: Text(verbatim: appearance.format("draws.value.mm", Format.number(segment.width))), level: .sure),
            InspectorField(id: "type", label: appearance.text("draws.field.type"), value: Text(verbatim: DrawsText.kind(segment, appearance)),
                           level: .sure),
            InspectorField(id: "front", label: appearance.text("draws.field.front"), value: appearance.text("draws.value.front"), level: .guess),
            InspectorField(id: "height", label: appearance.text("draws.field.height"), value: appearance.text("draws.value.height"), level: .likely),
        ]
    }

    private var inspector: some View {
        let title = draws.editor == .configurator && draws.selected != nil
            ? appearance.format("draws.inspector.segment", String(draws.selectedSegment + 1)) : appearance.string("draws.inspector.none")
        return VStack(alignment: .leading, spacing: 0) {
            SectionMark(label: appearance.text("draws.inspector"), detail: Text(verbatim: title))
            VStack(spacing: 0) {
                ForEach(draws.editor == .configurator ? fields : []) { field in
                    HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                        field.label
                            .designText(\.inkTertiary, size: Tokens.TextSize.small)
                            .lineLimit(1)
                            .frame(width: CGFloat(Tokens.Size.inspectorLabelWidth), alignment: .leading)
                        field.value
                            .designText(\.ink, size: Tokens.TextSize.body)
                            .monospacedDigit()
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        CertaintyDot(level: field.level, label: appearance.text(Self.certaintyKey(field.level)))
                    }
                    .frame(height: CGFloat(Tokens.Size.inspectorRowHeight))
                    .overlay(alignment: .bottom) { Hairline() }
                }
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
                ForEach([CertaintyDot.Level.sure, .likely, .guess], id: \.self) { level in
                    HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                        CertaintyDot(level: level, label: appearance.text(Self.certaintyKey(level)))
                        appearance.text(Self.certaintyKey(level))
                            .designText(\.inkTertiary, size: Tokens.TextSize.small)
                    }
                }
            }
            .padding(.top, CGFloat(Tokens.Spacing.step8))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
        .padding(.bottom, CGFloat(Tokens.Spacing.step12))
    }

    private var configurator: some View {
        @Bindable var draws = draws
        let start = EditionEngine.bandStart(total: draws.total)
        return VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
            SectionMark(label: appearance.text("draws.variants"))
            HStack(spacing: CGFloat(Tokens.Spacing.step4 + Tokens.Spacing.step2)) {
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
            TextButton(label: appearance.text("draws.mail"), kind: .accent, disabled: !canMail(), action: draftMail) {
                Glyph(.envelope)
            }
            .help(appearance.text(canMail() ? "draws.mail" : "draws.mail.none"))
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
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

    private func draftMail() {
        let project = DrawsText.project(draws, appearance)
        let letter = draws.current?.letter ?? ""
        let subject = appearance.format("draws.mail.subject", project, letter)
        var lines = [appearance.format("draws.mail.head", Format.number(draws.total), appearance.string(draws.stage.key)), ""]
        for (index, segment) in draws.segments.enumerated() {
            lines.append(appearance.format("draws.mail.line", String(index + 1), Format.number(segment.width), DrawsText.kind(segment, appearance)))
        }
        _ = mail(subject, lines.joined(separator: "\n"))
    }

    static func certaintyKey(_ level: CertaintyDot.Level) -> String {
        switch level {
        case .sure: "draws.certainty.measured"
        case .likely: "draws.certainty.adopted"
        case .guess: "draws.certainty.estimated"
        }
    }
}
