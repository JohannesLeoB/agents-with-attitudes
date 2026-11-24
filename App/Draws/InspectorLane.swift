import Chrome
import Core
import Design
import Draws
import Shell
import SwiftUI

struct InspectorLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let sections: LaneSections
    let desk: DeskState
    let surfaces: DrawsSurfaces
    let mail: (String, String, URL?) -> MailDraftResult
    let canMail: () -> Bool
    @State private var variantAnchor = AnchorBox()
    @State private var scrolled = false
    @State private var listed: [LaneSectionEntry] = []
    @State private var sectionsAnchor = AnchorBox()

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, view: listed.isEmpty ? nil : sectionsTool,
                     fold: LaneFold(desk: desk, lane: .trailing, name: appearance.string("area.draws.lane.trailing"))) {
                EmptyView()
            }
            if let variant = draws.current {
                card(variant)
                    .padding(.top, Raster.contentTop)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.laneSections, sections)
        .onChange(of: draws.editor, initial: true) { _, editor in sections.scope = "draws." + editor.rawValue }
    }

    /// The head's choice of which blocks the lane shows; Ausgeben stays as the card's foot.
    private var sectionsTool: HeadTool {
        let hidden = listed.filter { sections.isHidden($0.id) }
        return HeadTool(help: appearance.string("draws.sections.help"), glyph: .eye, selected: !hidden.isEmpty,
                        label: appearance.text("draws.sections"), anchor: sectionsAnchor) {
            var entries: [MenuEntry] = listed.map { entry in
                .row(MenuItem(id: "section." + entry.id, label: Text(verbatim: entry.title), checked: !sections.isHidden(entry.id)) {
                    sections.toggleHidden(entry.id)
                })
            }
            if !hidden.isEmpty {
                entries.append(.separator(id: "sections.line"))
                entries.append(.row(MenuItem(id: "sections.all", label: appearance.text("draws.sections.all")) { sections.showAll(listed.map(\.id)) }))
            }
            sectionsAnchor.showMenu(entries)
        }
    }

    /// What the right lane is about: the variant where the work is per variant, else the piece on the desk.
    private func piece(_ variant: Variant) -> String {
        switch draws.editor {
        case .configurator, .plan, .draw: DrawsText.variant(variant.letter, appearance)
        case .board: draws.editingMaster != nil ? appearance.string("draws.board.masters") : DrawsText.variant(variant.letter, appearance)
        case .compare: draws.overlay?.newer.deletingPathExtension().lastPathComponent ?? appearance.string("draws.editor.compare")
        case .render, .files: appearance.string(draws.editor.key)
        }
    }

    private func card(_ variant: Variant) -> some View {
        CardFace(depth: 0, bring: {}) { ink in
            CardHeader(front: true, ink: ink, depth: 0) {
                Glyph(DrawsIcon.editor(draws.editor))
            } title: {
                if draws.variants.count > 1, draws.editor != .compare, draws.editor != .files {
                    ChoiceButton(label: Text(verbatim: piece(variant)), entries: {
                        draws.variants.map { other in
                            .row(MenuItem(id: other.id, label: Text(verbatim: DrawsText.variant(other.letter, appearance)),
                                          checked: other.id == variant.id) { draws.select(other.id) })
                        }
                    }, anchor: variantAnchor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(verbatim: piece(variant))
                        .typeStyle(Tokens.TextStyle.bodyEmphasis)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } meta: {
                if draws.editor == .configurator || draws.editor == .plan {
                    Text(verbatim: DrawsText.meta(count: variant.segments.count, total: variant.total, rows: variant.zones.count, appearance))
                        .monospacedDigit()
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            } trailing: {
                EmptyView()
            }
        } content: {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let shown = blocks
                    ForEach(sections.ordered(shown.map(\.id)), id: \.self) { id in
                        shown.first { $0.id == id }?.view
                            .environment(\.laneBlock, id)
                    }
                }
                .padding(.vertical, Raster.contentTop)
                .onPreferenceChange(LaneSectionList.self) { listed = $0 }
            }
            .scrollIndicators(.never)
            .scrollEdge($scrolled)
            foot
        }
    }

    /// The blocks of the open editor in code order; the user may drag them into another order.
    private var blocks: [InspectorBlock] {
        var list = [InspectorBlock("tools", ToolBlock(draws: draws, surfaces: surfaces, part: .tools)),
                    InspectorBlock("view", ToolBlock(draws: draws, surfaces: surfaces, part: .view)),
                    InspectorBlock("layers", LayerBlock(draws: draws))]
        switch draws.editor {
        case .configurator:
            list += [InspectorBlock("price", PriceBlock(draws: draws)),
                     InspectorBlock("segment", VStack(alignment: .leading, spacing: 0) {
                         if draws.zones.count > 1 { zoneChoice }
                         SegmentPanel(draws: draws)
                     }),
                     InspectorBlock("materials", MaterialList(draws: draws))]
        case .plan:
            list += [InspectorBlock("plan", PlanPanel(draws: draws)),
                     InspectorBlock("style", StylePanel(draws: draws)),
                     InspectorBlock("segments", LaneSection(id: "draws.segments", title: appearance.string("draws.segments")) {
                         if draws.zones.count > 1 { zoneChoice }
                         SegmentPanel(draws: draws)
                     })]
        case .compare:
            list.append(draws.overlay != nil ? InspectorBlock("overlay", OverlayPanel(draws: draws)) : InspectorBlock("compare", ComparePanel(draws: draws)))
        case .draw:
            list.append(InspectorBlock("sketch", SketchPanel(draws: draws)))
        case .board:
            if let master = draws.editedMaster {
                list.append(InspectorBlock("master", MasterPanel(draws: draws, master: master)))
            } else {
                list.append(InspectorBlock("board", BoardPanel(draws: draws)))
            }
        case .render:
            break
        case .files:
            list.append(InspectorBlock("files", FilesPanel(draws: draws)))
        }
        return list
    }

    /// Ausgeben as the card's fixed foot, like Senden in Mail: always in reach, whatever the blocks above show.
    @ViewBuilder
    private var foot: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(appearance.color(\.line))
                .frame(height: CGFloat(Tokens.Size.hairline))
            OutputBlock(draws: draws, mail: mail, canMail: canMail)
            if let filed = draws.filedNote {
                FieldRow(label: appearance.text("draws.compile.filedLabel"), sub: Text(verbatim: filed), line: false) { EmptyView() }
            }
        }
        .padding(.bottom, Raster.contentTop)
    }

    private var zoneChoice: some View {
        let zones = draws.zones
        let name = draws.zone.map { DrawsText.zone($0, at: draws.selectedZone, appearance) } ?? ""
        return FieldRow(label: appearance.text("draws.zone")) {
            ChoiceButton(label: Text(verbatim: name), truncation: .middle, entries: {
                var entries: [MenuEntry] = zones.enumerated().map { index, zone in
                    .row(MenuItem(id: zone.id, label: Text(verbatim: DrawsText.zone(zone, at: index, appearance)),
                                  meta: Text(verbatim: appearance.format("draws.value.mm", Format.number(zone.total))),
                                  checked: index == draws.selectedZone) { draws.selectZone(index) })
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
}

/// Keeps the chosen cabinet with all its settings as an own library cabinet under a name.
struct KeepCabinet: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    @State private var name = ""
    @State private var kept = false

    var body: some View {
        FieldRow(label: appearance.text(kept ? "draws.own.kept" : "draws.own.keep"), line: false) {
            ValueField(text: $name, labelKey: "draws.own.name", prompt: appearance.text("draws.own.name")) { keep() }
                .frame(maxWidth: CGFloat(Tokens.Size.numberFieldWidth) * 2)
            TextButton(label: appearance.text("draws.own.keep.done"), size: .compact, pressed: false) { keep() }
                .fixedSize()
        }
    }

    private func keep() {
        guard draws.keepCabinet(named: name) else { return }
        name = ""
        kept = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Tokens.Duration.answer))
            kept = false
        }
    }
}

/// One movable block of the right lane.
private struct InspectorBlock {
    let id: String
    let view: AnyView

    init(_ id: String, _ view: some View) {
        self.id = id
        self.view = AnyView(view)
    }
}
