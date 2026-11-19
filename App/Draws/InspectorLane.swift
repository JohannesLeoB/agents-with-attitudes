import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct InspectorLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: DeskState
    @State private var fitAnchor = AnchorBox()

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(lane: .trailing,
                     fold: LaneFold(desk: desk, lane: .trailing, name: appearance.string("area.draws.lane.trailing"))) {
                EmptyView()
            } actions: {
                actions
            }
            if let variant = draws.current {
                card(variant)
                    .padding(.top, Raster.contentTop)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    @ViewBuilder
    private var actions: some View {
        switch draws.editor {
        case .configurator:
            if draws.selected != nil {
                HeadToolButton(tool: HeadTool(help: appearance.string("draws.fit.add"), glyph: .plus, anchor: fitAnchor) {
                    fitAnchor.showMenu(CompartmentKind.allCases.map { kind in
                        .row(MenuItem(id: kind.id, label: appearance.text(kind.key + ".name")) { draws.addCompartment(kind) })
                    })
                })
            }
        case .plan, .draw, .board, .render:
            EmptyView()
        }
    }

    private func card(_ variant: Variant) -> some View {
        CardFace(depth: 0, bring: {}) { ink in
            CardHeader(front: true, ink: ink) {
                Text(verbatim: variant.letter)
            } title: {
                Text(verbatim: DrawsText.variant(variant.letter, appearance))
                    .typeStyle(Tokens.TextStyle.bodyEmphasis)
                    .lineLimit(1)
            } meta: {
                Text(verbatim: DrawsText.meta(count: variant.segments.count, total: variant.total, appearance))
                    .typeStyle(Tokens.TextStyle.caption)
                    .monospacedDigit()
                    .lineLimit(1)
                    .opacity(Tokens.Opacity.cardMeta)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } trailing: {
                EmptyView()
            }
        } content: {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    stage
                    switch draws.editor {
                    case .configurator:
                        zoneChoice
                        price
                        SegmentPanel(draws: draws)
                        MaterialList(draws: draws)
                        RoomChoice(draws: draws)
                    case .plan:
                        PlanPanel(draws: draws)
                        if !draws.comparing {
                            zoneChoice
                            SegmentPanel(draws: draws)
                            StylePanel(draws: draws)
                        }
                    case .draw, .board, .render:
                        EmptyView()
                    }
                    if let filed = draws.filedNote {
                        FieldRow(label: appearance.text("draws.compile.filedLabel"), sub: Text(verbatim: filed), line: false) { EmptyView() }
                    }
                }
                .padding(.bottom, Raster.contentTop)
            }
            .scrollIndicators(.never)
        }
    }

    private var stage: some View {
        @Bindable var draws = draws
        return FieldRow(label: appearance.text("draws.stage")) {
            SegmentedControl(options: Stage.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) }, selection: $draws.stage)
                .fixedSize()
        }
    }

    private var zoneChoice: some View {
        let zones = draws.zones
        let name = draws.zone.map { DrawsText.zone($0, at: draws.selectedZone, appearance) } ?? ""
        return FieldRow(label: appearance.text("draws.zone")) {
            ChoiceButton(label: Text(verbatim: name), truncation: .middle, entries: {
                let check = appearance.text(SettingsKeys.menuCheck)
                var entries: [MenuEntry] = zones.enumerated().map { index, zone in
                    .row(MenuItem(id: zone.id, label: Text(verbatim: DrawsText.zone(zone, at: index, appearance)),
                                  meta: Text(verbatim: appearance.format("draws.value.mm", Format.number(zone.total))),
                                  check: index == draws.selectedZone ? check : nil) { draws.selectZone(index) })
                }
                entries.append(.separator(id: "zone.edit"))
                entries.append(.row(MenuItem(id: "zone.add", label: appearance.text("draws.zone.add")) { draws.addZone() }))
                if zones.count > 1 {
                    entries.append(.row(MenuItem(id: "zone.remove", label: appearance.text("draws.zone.remove"), danger: true) {
                        draws.removeZone(draws.selectedZone)
                    }))
                }
                return entries
            })
        }
    }

    @ViewBuilder
    private var price: some View {
        let start = VariantEngine.bandStart(total: draws.total)
        SectionHead(text: appearance.text("draws.priceband"))
            .padding(.horizontal, Raster.listInset)
        PriceBand(from: appearance.text("draws.price.from"), note: appearance.text("draws.price.live"), to: appearance.text("draws.price.to"),
                  start: start, share: VariantEngine.bandShare(count: draws.segments.count, start: start))
            .padding(.horizontal, Raster.markEdge)
    }
}
