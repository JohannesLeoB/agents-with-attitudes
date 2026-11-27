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
    @State private var scrolled = false
    @State private var listed: [LaneSectionEntry] = []
    @State private var sectionsAnchor = AnchorBox()

    var body: some View {
        VStack(spacing: 0) {
            LaneHead(scrolled: scrolled, view: listed.isEmpty ? nil : sectionsTool,
                     fold: LaneFold(desk: desk, lane: .trailing, name: appearance.string("area.draws.lane.trailing"))) {
                if let variant = draws.current { title(variant) }
            }
            if draws.current != nil {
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.laneSections, sections)
        .onChange(of: draws.editor, initial: true) { _, editor in sections.scope = "draws." + editor.rawValue }
    }

    private func title(_ variant: Variant) -> HeaderTitle {
        let meta = draws.editor == .configurator || draws.editor == .plan
            ? Text(verbatim: DrawsText.meta(count: variant.segments.count, total: variant.total, rows: variant.zones.count, appearance))
            : nil
        let choosing = draws.variants.count > 1 && draws.editor != .compare && draws.editor != .files
        return HeaderTitle(text: Text(verbatim: piece(variant)), detail: meta, menu: choosing ? {
            draws.variants.map { other in
                .row(MenuItem(id: other.id, label: Text(verbatim: DrawsText.variant(other.letter, appearance)),
                              checked: other.id == variant.id) { draws.select(other.id) })
            }
        } : nil)
    }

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

    private func piece(_ variant: Variant) -> String {
        switch draws.editor {
        case .configurator, .plan, .draw: DrawsText.variant(variant.letter, appearance)
        case .board: draws.editingMaster != nil ? appearance.string("draws.board.masters") : DrawsText.variant(variant.letter, appearance)
        case .compare: draws.overlay?.newer.deletingPathExtension().lastPathComponent ?? appearance.string("draws.editor.compare")
        case .render, .files: appearance.string(draws.editor.key)
        }
    }

    private var blocks: [InspectorBlock] {
        var list = [InspectorBlock("tools", ToolBlock(draws: draws, surfaces: surfaces, part: .tools)),
                    InspectorBlock("view", ToolBlock(draws: draws, surfaces: surfaces, part: .view)),
                    InspectorBlock("layers", LayerBlock(draws: draws))]
        if let problem = draws.setupProblem {
            list.insert(InspectorBlock("setup", Notice(kind: .failure, title: appearance.text("draws.setup.problem"),
                                                       text: Text(verbatim: appearance.format("draws.setup.problem.text", place(problem))))), at: 0)
        }
        switch draws.editor {
        case .configurator:
            list += [InspectorBlock("price", PriceBlock(draws: draws)),
                     InspectorBlock("segment", VStack(alignment: .leading, spacing: 0) {
                         if draws.zones.count > 1 { zoneChoice }
                         SegmentPanel(draws: draws)
                     }),
                     InspectorBlock("materials", MaterialList(draws: draws))]
        case .plan:
            list += [InspectorBlock("defects", DefectBlock(draws: draws)),
                     InspectorBlock("plan", PlanPanel(draws: draws)),
                     InspectorBlock("style", StylePanel(draws: draws)),
                     InspectorBlock("segment", VStack(alignment: .leading, spacing: 0) {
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
                list.append(InspectorBlock("check", BoardCheckBlock(draws: draws)))
                list.append(InspectorBlock("board", BoardPanel(draws: draws)))
            }
        case .render:
            break
        case .files:
            list.append(InspectorBlock("files", FilesPanel(draws: draws)))
        }
        return list
    }

    @ViewBuilder
    private var foot: some View {
        VStack(alignment: .leading, spacing: 0) {
            Hairline()
            OutputBlock(draws: draws, mail: mail, canMail: canMail, corner: draws.filedNote == nil)
            if let filed = draws.filedNote {
                FieldRow(label: appearance.text("draws.compile.filedLabel"), sub: Text(verbatim: filed), line: false) { EmptyView() }
            }
        }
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
    private func place(_ problem: SetupProblem) -> String {
        var place = problem.path.isEmpty ? problem.file : problem.file + " › " + problem.path
        if let line = problem.line, let column = problem.column {
            place += appearance.format("draws.setup.problem.spot", String(line), String(column))
        }
        return place
    }
}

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
            Color.clear.frame(width: CGFloat(Tokens.Size.statusDot), height: CGFloat(Tokens.Size.statusDot))
        }
        .momentary($kept)
    }

    private func keep() {
        guard draws.keepCabinet(named: name) else { return }
        name = ""
        kept = true
    }
}

private struct InspectorBlock {
    let id: String
    let view: AnyView

    init(_ id: String, _ view: some View) {
        self.id = id
        self.view = AnyView(view)
    }
}
