import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct SegmentPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState

    var body: some View {
        if let segment = draws.selected {
            let front = draws.material(.front)
            SectionHead(text: Text(verbatim: appearance.format("draws.inspector.segment", String(draws.selectedSegment + 1))))
                .padding(.horizontal, Raster.listInset)
            FieldRow(label: appearance.text("draws.field.width")) {
                ChoiceButton(label: Text(verbatim: appearance.format("draws.value.mm", Format.number(segment.width))), entries: { widths(segment) })
                dot(.sure)
            }
            FieldRow(label: appearance.text("draws.field.type")) {
                value(Text(verbatim: DrawsText.kind(segment, appearance)))
                dot(.sure)
            }
            FieldRow(label: appearance.text("draws.field.front")) {
                if let front {
                    value(Text(verbatim: front.name))
                    dot(.likely)
                } else {
                    appearance.text("draws.value.empty")
                        .designText(\.inkTertiary, size: Tokens.TextSize.body)
                }
            }
            compartments
        }
    }

    private func value(_ text: Text) -> some View {
        text
            .designText(\.ink, size: Tokens.TextSize.body)
            .monospacedDigit()
            .lineLimit(1)
            .truncationMode(.tail)
    }

    private func dot(_ level: CertaintyDot.Level) -> some View {
        CertaintyDot(level: level, label: appearance.text(DrawsText.certaintyKey(level)))
    }

    private func widths(_ segment: Segment) -> [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        return draws.setup.widths.map { width in
            .row(MenuItem(id: String(width), label: Text(verbatim: appearance.format("draws.value.mm", Format.number(width))),
                          check: segment.width == width ? check : nil) {
                draws.setWidth(width)
            })
        }
    }

    @ViewBuilder
    private var compartments: some View {
        let fits = draws.compartments
        if !fits.isEmpty {
            SectionHead(text: appearance.text("draws.fits"))
                .padding(.horizontal, Raster.listInset)
            ForEach(Array(fits.enumerated()), id: \.offset) { position, fit in
                FieldRow(label: Text(verbatim: DrawsText.fit(fit, appearance))) {
                    if fit.kind.counted {
                        SymbolButton(help: appearance.string("draws.fit.less"), glyph: .minus, disabled: fit.count <= 1) {
                            draws.step(compartment: position, by: -1)
                        }
                        SymbolButton(help: appearance.string("draws.fit.more"), glyph: .plus) {
                            draws.step(compartment: position, by: 1)
                        }
                    }
                    SymbolButton(help: appearance.string("draws.fit.remove"), glyph: .close) {
                        draws.removeCompartment(at: position)
                    }
                }
            }
        }
    }
}
