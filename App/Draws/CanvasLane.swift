import AppKit
import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

struct CanvasLane: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.undoManager) private var undoManager
    let draws: DrawsState
    let desk: DeskState
    let drag: DrawsDrag
    let mail: (String, String, URL?) -> Bool
    let canMail: () -> Bool
    @State private var projectAnchor = AnchorBox()
    @State private var compileAnchor = AnchorBox()
    @State private var variantAnchor = AnchorBox()
    @State private var layoutAnchor = AnchorBox()
    @State private var layerAnchor = AnchorBox()
    @State private var notProject = false

    var body: some View {
        VStack(spacing: 0) {
            head
            if draws.searchingProjects {
                found
            } else {
                canvas
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: draws.linksProjects()) { _, linked in
            if !linked { draws.choose(project: nil) }
        }
        .onChange(of: undoManager.map(ObjectIdentifier.init), initial: true) { draws.undoManager = undoManager }
        .eventMonitor(.keyDown, active: drag.phase == .floating) { sample in
            guard sample.event.charactersIgnoringModifiers == "\u{1b}" else { return false }
            drag.cancel()
            return true
        }
    }

    private var canvas: some View {
        VStack(spacing: 0) {
            DotCanvas {
                switch draws.editor {
                case .configurator: ConfiguratorCanvas(draws: draws, drag: drag)
                case .plan: PlanCanvas(draws: draws, drag: drag)
                case .draw, .board, .render:
                    Text(verbatim: appearance.format("draws.canvas.empty", appearance.string(draws.editor.key)))
                        .designText(\.inkTertiary, size: Tokens.TextSize.body)
                }
            }
            .padding(Raster.listInset)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { drag.canvas = $0 }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var head: some View {
        LaneHead(lane: .center, search: draws.linksProjects() ? projectSearch : nil, view: viewTool,
                 fold: LaneFold(desk: desk, lane: .center, name: draws.project?.title ?? appearance.string(draws.editor.key))) {
            if draws.linksProjects(), let project = draws.project {
                HeaderTitle(text: Text(verbatim: project.title), help: appearance.text("draws.project.choose"),
                            menuTitle: appearance.text("draws.project.choose"), menu: projectEntries)
            }
        } actions: {
            if draws.linksProjects(), draws.project == nil {
                HeadToolButton(tool: HeadTool(help: appearance.string("draws.project.choose"), glyph: .folder, anchor: projectAnchor) {
                    projectAnchor.showMenu(projectEntries())
                })
            }
            variants
            switch draws.editor {
            case .draw:
                ForEach(CanvasMode.allCases) { tool in
                    HeadToolButton(tool: HeadTool(help: appearance.string(tool.key), glyph: DrawsIcon.tool(tool), selected: draws.tool == tool) {
                        draws.tool = tool
                    })
                }
            case .configurator, .plan:
                HeadToolButton(tool: HeadTool(help: appearance.string("draws.layers"), glyph: draws.editor.layers.contains(where: draws.isHidden) ? .eyeOff : .eye,
                                              anchor: layerAnchor) {
                    layerAnchor.showMenu(layerEntries)
                })
                HeadToolButton(tool: HeadTool(help: appearance.string("draws.compile"), glyph: .export, anchor: compileAnchor) {
                    compileAnchor.showMenu(compileEntries)
                })
            case .board, .render:
                EmptyView()
            }
        }
    }

    private var viewTool: HeadTool? {
        switch draws.editor {
        case .configurator:
            guard draws.room.kind == .photo, draws.photo != nil else { return nil }
            return HeadTool(help: appearance.string("draws.underlay"), glyph: .attach, selected: draws.underlay,
                            label: appearance.text("draws.underlay")) { draws.underlay.toggle() }
        case .plan:
            return HeadTool(help: appearance.string("draws.layout.choose"), glyph: .grid, selected: draws.comparing,
                            label: appearance.text(draws.comparing ? "draws.compare.mode" : layoutKey(draws.packs.layout(draws.layout)?.id)),
                            anchor: layoutAnchor) { layoutAnchor.showMenu(layoutEntries) }
        case .draw, .board, .render:
            return nil
        }
    }

    private var layerEntries: [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        return draws.editor.layers.map { layer in
            .row(MenuItem(id: layer.id, label: appearance.text(layer.key), check: draws.isHidden(layer) ? nil : check) { draws.toggle(layer) })
        }
    }

    private func layoutKey(_ id: String?) -> String {
        "draws.layout." + (id ?? "")
    }

    private var layoutEntries: [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        let chosen = draws.packs.layout(draws.layout)?.id
        let layouts: [MenuEntry] = draws.packs.layouts.map { layout in
            .row(MenuItem(id: "layout." + layout.id, label: appearance.text(layoutKey(layout.id)),
                          check: !draws.comparing && layout.id == chosen ? check : nil) {
                draws.comparing = false
                draws.layout = layout.id
            })
        }
        return layouts + [.separator(id: "layout.compare.line"),
                          .row(MenuItem(id: "layout.compare", label: appearance.text("draws.compare.mode"), check: draws.comparing ? check : nil) {
                              draws.comparing.toggle()
                          })]
    }

    private static let addition = "variant.add"

    @ViewBuilder
    private var variants: some View {
        let options = draws.variants.map { SegmentOption(id: $0.id, label: Text(verbatim: $0.letter)) }
            + [SegmentOption(id: Self.addition, label: Text(verbatim: "+"))]
        SegmentedControl(options: options, selection: Binding(get: { draws.currentID ?? "" }, set: { id in
            if id == Self.addition {
                variantAnchor.showMenu(variantEntries)
            } else {
                draws.select(id)
            }
        }))
        .fixedSize()
        .background(AnchorMarker(box: variantAnchor))
        .help(appearance.text("draws.variants"))
        .accessibilityLabel(appearance.text("draws.variants"))
    }

    private var variantEntries: [MenuEntry] {
        var entries: [MenuEntry] = [.row(MenuItem(id: "variant.new", label: appearance.text("draws.variant.new")) { draws.add() })]
        if let current = draws.current {
            entries.append(.row(MenuItem(id: "variant.clone", label: Text(verbatim: appearance.format("draws.variant.clone", current.letter))) {
                draws.clone(current.id)
            }))
        }
        return entries
    }

    private func projectEntries() -> [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "none", label: appearance.text("draws.project.without"), check: draws.projectID == nil ? check : nil) {
                draws.choose(project: nil)
            }),
        ]
        let recent = draws.recentProjects
        if !recent.isEmpty { entries.append(.separator(id: "recent")) }
        entries += recent.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: project.number.isEmpty ? nil : Text(verbatim: project.number),
                          check: draws.projectID == project.id ? check : nil) {
                draws.choose(project: project.id)
            })
        }
        entries.append(.separator(id: "find"))
        entries.append(.row(MenuItem(id: "search", label: appearance.text("draws.project.search")) { draws.searchingProjects = true }))
        entries.append(.row(MenuItem(id: "folder", label: appearance.text("draws.project.folder")) { chooseFolder() }))
        return entries
    }

    private var projectSearch: HeadSearch {
        @Bindable var draws = draws
        return HeadSearch(query: $draws.projectQuery, active: draws.searchingProjects, placeholder: appearance.text("draws.project.search.prompt"),
                          labelKey: "draws.project.search", openHelp: appearance.string("draws.project.search"),
                          closeHelp: appearance.string("draws.project.search.close"),
                          toggle: {
                              notProject = false
                              draws.searchingProjects.toggle()
                          },
                          submit: { if let first = draws.foundProjects.first { draws.choose(project: first.id) } })
    }

    private var found: some View {
        let projects = Array(draws.foundProjects.prefix(Tokens.Count.drawsFoundProjects))
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(projects) { project in
                    LaneRow(glyph: .folder, label: Text(verbatim: project.title), selected: draws.projectID == project.id,
                            count: project.number.isEmpty ? nil : project.number) {
                        draws.choose(project: project.id)
                    }
                }
                LaneRow(glyph: .folder, label: appearance.text("draws.project.folder"), selected: false) { chooseFolder() }
                if projects.isEmpty || notProject {
                    Text(verbatim: appearance.string(notProject ? "draws.project.folder.unknown" : "draws.project.search.none"))
                        .designText(\.inkTertiary, size: Tokens.TextSize.small)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Raster.listInset)
                }
            }
            .padding(Raster.listInset)
        }
        .scrollIndicators(.never)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = appearance.string("draws.project.choose")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        notProject = !draws.choose(folder: url)
        if notProject { draws.searchingProjects = true }
    }

    private var compileEntries: [MenuEntry] {
        let tooLarge = draws.setup.sheet.drawable && !draws.planReady ? appearance.text("draws.plan.noSheet") : nil
        return [
            .row(MenuItem(id: "plan.pdf", label: appearance.text("draws.compile.pdf"),
                          meta: draws.canFile ? tooLarge : appearance.text("draws.compile.noProject")) { filePlan() }),
            .row(MenuItem(id: "plan.mail", label: appearance.text("draws.compile.mail"),
                          meta: canMail() ? tooLarge : appearance.text("draws.mail.none")) { mailPlan() }),
        ]
    }

    private func filePlan() {
        guard draws.canFile, let variant = draws.current, let url = PlanExport.render(draws) else { return }
        Task { await draws.file(url, of: variant) }
    }

    private func mailPlan() {
        guard canMail(), let variant = draws.current else { return }
        let filed = draws.filedFile
        let rendered = filed == nil ? PlanExport.render(draws) : nil
        Task {
            var attached = filed ?? rendered
            if let rendered, draws.canFile, let placed = await draws.file(rendered, of: variant) { attached = placed }
            let text = DrawsText.mail(draws, variant, file: attached?.lastPathComponent, appearance)
            _ = mail(text.subject, text.body, attached)
        }
    }
}
