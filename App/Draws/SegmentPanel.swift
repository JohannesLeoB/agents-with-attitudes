import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct SegmentPanel: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var partsOpen = false
    @State private var unitsOpen = false
    @State private var packOpen = false
    @State private var fitAnchor = AnchorBox()
    @State private var moreOpen = false

    var body: some View {
        if let segment = draws.selected {
            let index = draws.selectedSegment
            let override = draws.override
            let kind = draws.cabinet(at: index)?.kind ?? .base
            let box = draws.box(at: index)
            let stock = override.kind == nil ? draws.cabinet(segment) : nil
            LaneSection(id: "draws.inspector.segment", title: appearance.format("draws.inspector.segment", String(index + 1))) {
            FieldRow(label: appearance.text("draws.field.width")) {
                ChoiceButton(label: Text(verbatim: appearance.format("draws.value.mm", Format.number(segment.width))), entries: { widths(segment) })
                origin(draws.zone?.origin("width", at: index))
            }
            FieldRow(label: appearance.text("draws.field.type")) {
                ChoiceButton(label: Text(verbatim: DrawsText.type(draws, at: index)), entries: { CabinetMenu.types(draws, at: index) })
                if override.kind != nil {
                    origin(override.origin["kind"])
                } else if stock != nil {
                    dot(.likely)
                } else {
                    origin(draws.zone?.origin("width", at: index))
                }
            }
            measure("draws.field.height", given: override.height, origin: override.origin["height"], stock: stock?.height, shown: box?.height, path: "kinds." + kind.rawValue + ".height") {
                draws.setHeight($0, at: index)
            }
            measure("draws.field.depth", given: override.depth, origin: override.origin["depth"], stock: stock?.depth, shown: box?.depth, path: "kinds." + kind.rawValue + ".depth") {
                draws.setDepth($0, at: index)
            }
            FieldRow(label: appearance.text("draws.field.split")) {
                ChoiceButton(label: Text(verbatim: DrawsText.split(draws, at: index, appearance)),
                             entries: { CabinetMenu.splits(draws, at: index, appearance: appearance) })
                noDot
            }
            if let hinge = draws.hinge(at: index) {
                FieldRow(label: appearance.text("draws.field.hinge")) {
                    SegmentedControl(options: [HingeSide.left, HingeSide.right].map { SegmentOption(id: $0, label: Text(verbatim: DrawsText.hinge($0, appearance))) },
                                     selection: Binding(get: { hinge }, set: { draws.setHinge($0, at: index) }))
                        .fixedSize()
                    noDot
                }
            }
            FoldSection(text: appearance.text("draws.inspector.more"), open: moreOpen, inset: Raster.listInset,
                        toggle: { withAnimation(appearance.ease(Tokens.Duration.expand)) { moreOpen.toggle() } }) {
                pieces
                packValues(kind: kind, box: box)
            }
            if draws.editor == .configurator { KeepCabinet(draws: draws) }
            }
            compartments
        }
    }

    private func measure(_ key: String, given: Int?, origin source: ValueOrigin?, stock: Int?, shown: Double?, path: String, set: @escaping (Int?) -> Void) -> some View {
        FieldRow(label: appearance.text(key)) {
            ValueField(text: Binding(get: { given.map(String.init) ?? "" }, set: { text in
                let digits = text.filter(\.isNumber)
                set(digits.isEmpty ? nil : Int(digits))
            }), labelKey: key, prompt: shown.map { Text(verbatim: Format.number(Int($0.rounded()))) })
                .monospacedDigit()
                .frame(maxWidth: CGFloat(Tokens.Size.numberFieldWidth))
            appearance.text("draws.unit.mm")
                .designText(\.inkTertiary, Tokens.TextStyle.caption)
            if given != nil {
                origin(source)
            } else if stock != nil {
                dot(.likely)
            } else {
                mark(path)
            }
        }
    }

    @ViewBuilder
    private func packValues(kind: CabinetKind, box: Kitchen.Box?) -> some View {
        let rows = DrawsText.packRows(kind: kind, box: box)
        let values = draws.packs.values
        let open = rows.contains { values[$0.path]?.decided != true }
        FoldHead(text: appearance.text("draws.pack.values"), detail: Text(verbatim: Format.number(rows.count)), open: packOpen,
                 help: appearance.string(packOpen ? "draws.fold.hide" : "draws.fold.show"),
                 toggle: { withAnimation(appearance.ease(Tokens.Duration.expand)) { packOpen.toggle() } }) {
            if open { mark(nil) }
        }
        .padding(.horizontal, Raster.listInset)
        if packOpen {
            ForEach(rows, id: \.path) { row in
                let value = values[row.path]
                FieldRow(label: appearance.text(row.key), sub: value.map { Text(verbatim: $0.layer) }) {
                    value.map { self.value(Text(verbatim: appearance.format("draws.value.mm", $0.value))) }
                    mark(row.path)
                }
            }
        }
    }

    @ViewBuilder
    private func mark(_ path: String?) -> some View {
        if let path {
            if let value = draws.packs.values[path] {
                if !value.decided {
                    CertaintyDot(level: value.status == .open ? .guess : .likely, label: Text(verbatim: DrawsText.source(value, appearance)))
                } else {
                    noDot
                }
            } else {
                CertaintyDot(level: .guess, label: appearance.text("draws.status.none"))
            }
        } else {
            CertaintyDot(level: .likely, label: appearance.text("draws.pack.unconfirmed"))
        }
    }

    @ViewBuilder
    private var pieces: some View {
        if let zone = draws.zone,
           let built = PlanEngine.pieces(zone, at: draws.selectedSegment, in: draws.selectedZone, setup: draws.setup, packs: draws.packs,
                                         library: draws.library()) {
            fold("draws.parts", count: built.parts.count, open: partsOpen) { partsOpen.toggle() }
            if partsOpen {
                ForEach(built.parts, id: \.id) { part in
                    let off = draws.isHidden(part: part.id)
                    FieldRow(label: Text(verbatim: part.name),
                             sub: Text(verbatim: appearance.format("draws.part.size", Format.number(Int(part.w.rounded())),
                                                                   Format.number(Int(part.d.rounded())), Format.number(Int(part.h.rounded()))))) {
                        SymbolButton(help: appearance.format(off ? "draws.layer.show" : "draws.layer.hide", part.name), glyph: off ? .eyeOff : .eye) {
                            draws.toggle(part: part.id)
                        }
                        noDot
                    }
                    .opacity(off ? Tokens.Opacity.faint : 1)
                    .animation(appearance.ease(Tokens.Duration.toggle), value: off)
                }
            }
            fold("draws.units", count: built.units.count, open: unitsOpen) { unitsOpen.toggle() }
            if unitsOpen {
                ForEach(built.units, id: \.id) { unit in
                    FieldRow(label: appearance.text("draws.unit.kind." + unit.kind.rawValue),
                             sub: Text(verbatim: unit.front.compactMap { id in built.parts.first { $0.id == id }?.name }.joined(separator: ", "))) {
                        EmptyView()
                    }
                }
            }
        }
    }

    private func fold(_ key: String, count: Int, open: Bool, toggle: @escaping () -> Void) -> some View {
        FoldHead(text: appearance.text(key), detail: Text(verbatim: Format.number(count)), open: open,
                 help: appearance.string(open ? "draws.fold.hide" : "draws.fold.show"),
                 toggle: { withAnimation(appearance.ease(Tokens.Duration.expand)) { toggle() } })
            .padding(.horizontal, Raster.listInset)
    }

    private func value(_ text: Text) -> some View {
        ValueText(text: text, tone: \.ink)
            .monospacedDigit()
    }

    private var noDot: some View {
        Color.clear.frame(width: CGFloat(Tokens.Size.statusDot), height: CGFloat(Tokens.Size.statusDot))
    }

    private func dot(_ level: CertaintyDot.Level) -> some View {
        CertaintyDot(level: level, label: appearance.text(DrawsText.certaintyKey(level)))
    }

    private func origin(_ origin: ValueOrigin?) -> some View {
        let shown = DrawsText.origin(origin)
        return CertaintyDot(level: shown.level, label: appearance.text(shown.key))
    }

    private func widths(_ segment: Segment) -> [MenuEntry] {
        return draws.setup.widths.map { width in
            .row(MenuItem(id: String(width), label: Text(verbatim: appearance.format("draws.value.mm", Format.number(width))),
                          checked: segment.width == width) {
                draws.setWidth(width, at: draws.selectedSegment)
            })
        }
    }

    @ViewBuilder
    private var compartments: some View {
        let fits = draws.compartments
        LaneSection(id: "draws.fits", title: appearance.string("draws.fits")) {
            ForEach(Array(fits.enumerated()), id: \.offset) { position, fit in
                FieldRow(label: fit.kind.counted ? appearance.text(fit.kind.key + ".name") : Text(verbatim: DrawsText.fit(fit, appearance))) {
                    if fit.kind.counted {
                        CountStepper(value: Binding(get: { fit.count }, set: { draws.step(compartment: position, by: $0 - fit.count) }), in: 1...Int.max,
                                     label: appearance.text(fit.kind.key + ".name"))
                    }
                    SymbolButton(help: appearance.string("draws.fit.remove"), glyph: .close) {
                        draws.removeCompartment(at: position)
                    }
                }
            }
            FieldRow(label: appearance.text("draws.fit.add")) {
                ChoiceButton(label: appearance.text("draws.fit.choose"), entries: {
                    CompartmentKind.allCases.map { kind in
                        .row(MenuItem(id: kind.id, label: appearance.text(kind.key + ".name")) { draws.addCompartment(kind) })
                    }
                }, anchor: fitAnchor)
            }
        }
    }
}
