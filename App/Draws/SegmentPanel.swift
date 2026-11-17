import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct SegmentPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    private var fields: [InspectorField] {
        guard let segment = draws.selected else { return [] }
        let front = draws.material(.front)
        return [
            InspectorField(id: "width", label: appearance.text("draws.field.width"),
                           value: Text(verbatim: appearance.format("draws.value.mm", Format.number(segment.width))), level: .sure),
            InspectorField(id: "type", label: appearance.text("draws.field.type"), value: Text(verbatim: DrawsText.kind(segment, appearance)),
                           level: .sure),
            InspectorField(id: "front", label: appearance.text("draws.field.front"),
                           value: front.map { Text(verbatim: $0.name) } ?? appearance.text("draws.value.empty"), level: front == nil ? nil : .likely),
        ]
    }

    var body: some View {
        let title = draws.selected != nil
            ? appearance.format("draws.inspector.segment", String(draws.selectedSegment + 1)) : appearance.string("draws.inspector.none")
        VStack(alignment: .leading, spacing: 0) {
            SectionMark(label: appearance.text("draws.inspector"), detail: Text(verbatim: title))
            VStack(spacing: 0) {
                ForEach(fields) { InspectorRow(field: $0) }
            }
            legend
            if let segment = draws.selected {
                widths(segment)
                compartments
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step20))
        .padding(.bottom, CGFloat(Tokens.Spacing.step12))
    }

    private var legend: some View {
        HStack(spacing: CGFloat(Tokens.Spacing.step12)) {
            ForEach([CertaintyDot.Level.sure, .likely, .guess], id: \.self) { level in
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                    CertaintyDot(level: level, label: appearance.text(InspectorLane.certaintyKey(level)))
                    appearance.text(InspectorLane.certaintyKey(level))
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                }
            }
        }
        .padding(.top, CGFloat(Tokens.Spacing.step8))
    }

    @ViewBuilder
    private func widths(_ segment: Segment) -> some View {
        if !draws.setup.widths.isEmpty {
            SectionMark(label: appearance.text("draws.widths"))
            ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step6)) {
                ForEach(draws.setup.widths, id: \.self) { width in
                    TextButton(label: Text(verbatim: Format.number(width)), kind: .quiet, size: .compact,
                               plate: segment.width == width ? \.selection : nil) {
                        draws.setWidth(width)
                    }
                    .accessibilityAddTraits(segment.width == width ? .isSelected : [])
                }
            }
        }
    }

    private var compartments: some View {
        let fits = draws.compartments
        return VStack(alignment: .leading, spacing: 0) {
            SectionMark(label: appearance.text("draws.fits"), detail: fits.isEmpty ? nil : Text(verbatim: Format.number(fits.count)))
            ForEach(Array(fits.enumerated()), id: \.offset) { position, fit in
                HStack(spacing: CGFloat(Tokens.Spacing.step4)) {
                    Text(verbatim: DrawsText.fit(fit, appearance))
                        .designText(\.ink, size: Tokens.TextSize.body)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if fit.kind.counted {
                        SymbolButton(help: appearance.string("draws.fit.less"), glyph: .minus, disabled: fit.count <= 1, ringed: false,
                                     hover: .fill) {
                            draws.step(compartment: position, by: -1)
                        }
                        SymbolButton(help: appearance.string("draws.fit.more"), glyph: .plus, ringed: false, hover: .fill) {
                            draws.step(compartment: position, by: 1)
                        }
                    }
                    SymbolButton(help: appearance.string("draws.fit.remove"), glyph: .close, ringed: false, hover: .fill) {
                        draws.removeCompartment(at: position)
                    }
                }
                .frame(height: CGFloat(Tokens.Size.inspectorRowHeight))
                .overlay(alignment: .bottom) { Hairline() }
            }
            ChoiceButton(label: appearance.text("draws.fit.add"), entries: {
                CompartmentKind.allCases.map { kind in
                    .row(MenuItem(id: kind.id, label: appearance.text(kind.key + ".name")) { draws.addCompartment(kind) })
                }
            })
            .padding(.top, CGFloat(Tokens.Spacing.step8))
        }
    }
}
