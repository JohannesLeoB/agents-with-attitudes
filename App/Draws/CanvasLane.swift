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
    let surfaces: DrawsSurfaces
    let mail: (String, String, URL?) -> MailDraftResult
    let canMail: () -> Bool
    @State private var projectAnchor = AnchorBox()
    @State private var compileAnchor = AnchorBox()
    @State private var variantAnchor = AnchorBox()
    @State private var layoutAnchor = AnchorBox()
    @State private var underlayAnchor = AnchorBox()
    @State private var notProject = false
    @State private var scrolled = false
    @State private var pictures = BoardImages()
    @State private var pageAnchor = AnchorBox()
    @State private var stashing = false
    @State private var preview: (url: URL, output: () -> Void)?
    @State private var outputAnchor = AnchorBox()
    @State private var zoomAnchor = AnchorBox()
    @State private var overlayAnchor = AnchorBox()
    @State private var answered = false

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
        .onChange(of: draws.filedNote) { _, note in if note != nil { answer() } }
        .sheet(isPresented: $stashing) { BoardStash(draws: draws) { stashing = false } }
        .sheet(isPresented: Binding(get: { preview != nil }, set: { if !$0 { preview = nil } })) {
            if let preview {
                PrintPreview(url: preview.url, close: { self.preview = nil }, output: preview.output)
            }
        }
        .eventMonitor(.keyDown, active: drag.phase == .floating) { sample in
            guard sample.event.charactersIgnoringModifiers == "\u{1b}" else { return false }
            drag.cancel()
            return true
        }
    }

    private var canvas: some View {
        VStack(spacing: 0) {
            Group {
                if draws.editor == .draw {
                    SketchCanvas(draws: draws, desk: surfaces.sketch)
                } else if draws.editor == .files {
                    DrawsFiles(draws: draws)
                } else if draws.editor == .board {
                    BoardCanvas(draws: draws, images: pictures, company: draws.company(), desk: surfaces.board)
                } else if draws.editor == .plan {
                    PlanCanvas(draws: draws, drag: drag, surfaces: surfaces)
                } else if draws.editor == .compare {
                    CompareCanvas(draws: draws, surfaces: surfaces)
                } else {
                    DotCanvas {
                        switch draws.editor {
                        case .configurator: ConfiguratorCanvas(draws: draws, drag: drag)
                        case .draw, .board, .plan, .compare, .render, .files:
                            ContentPlaceholder(kind: .empty,
                                               text: Text(verbatim: appearance.format("draws.canvas.empty", appearance.string(draws.editor.key))),
                                               glyph: { EmptyView() }, action: { EmptyView() })
                        }
                    }
                }
            }
            .padding(Raster.listInset)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { drag.canvas = $0 }
            foot
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var head: some View {
        LaneHead(scrolled: scrolled, search: draws.linksProjects() ? projectSearch : nil, view: viewTool,
                 fold: LaneFold(desk: desk, lane: .center, name: draws.project?.title ?? appearance.string(draws.editor.key))) {
            HeaderTitle(text: appearance.text(draws.editor.key), detail: appearance.text(draws.editor.subtitleKey))
        } actions: {
            if draws.linksProjects() {
                HeadToolButton(tool: HeadTool(help: draws.project?.title ?? appearance.string("draws.project.choose"), glyph: .folder,
                                              selected: draws.project != nil, anchor: projectAnchor) {
                    projectAnchor.showMenu(projectEntries())
                })
            }
            variants
            tools
        } trailing: {
            trailing
        }
    }

    /// The tools that work on the piece, then what puts something onto it.
    @ViewBuilder
    private var tools: some View {
        switch draws.editor {
        case .draw:
            ForEach(CanvasMode.working) { tool in
                HeadToolButton(tool: HeadTool(help: appearance.string(tool.key), glyph: DrawsIcon.tool(tool), selected: draws.tool == tool) {
                    draws.tool = tool
                })
            }
        case .board where draws.editingMaster != nil:
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.board.add.field"), glyph: .text) { draws.addField() })
        case .board:
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.board.add.page"), glyph: .plus, anchor: pageAnchor) {
                pageAnchor.showMenu(draws.boardSetup.pageMasters.map { master in
                    .row(MenuItem(id: "master." + master.id, label: Text(verbatim: master.name)) { draws.addPage(master: master.id) })
                })
            })
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.board.add.file"), glyph: .attach) { BoardPictures.choose(draws) })
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.board.stash"), glyph: .basket) { stashing = true })
        case .compare:
            if let overlay = draws.overlay {
                HeadToolButton(tool: HeadTool(help: appearance.string("draws.overlay.pick.help"), glyph: .calibrate, selected: overlay.picking,
                                              label: appearance.text("draws.overlay.pick")) { draws.overlay?.picking.toggle() })
            }
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.overlay"), glyph: .attach) { OverlaySheet.choose(draws, appearance) })
        case .configurator, .plan, .render, .files:
            EmptyView()
        }
    }

    /// Right of the head, the same order in every editor: how it is shown, how large, and what goes out.
    @ViewBuilder
    private var trailing: some View {
        if draws.editor == .compare, draws.overlay != nil {
            SegmentedControl(options: SheetOverlay.Look.allCases.map { SegmentOption(id: $0, label: appearance.text($0.key)) },
                             selection: Binding(get: { draws.overlay?.look ?? .tracing }, set: { draws.overlay?.look = $0 }))
                .fixedSize()
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.overlay.more"), glyph: .more, anchor: overlayAnchor) {
                overlayAnchor.showMenu(OverlayMenu.entries(draws, appearance))
            })
        }
        if let zoom {
            TextButton(label: Text(verbatim: zoom.value), size: .compact, pressed: false) { zoomAnchor.showMenu(zoom.entries()) }
                .monospacedDigit()
                .fixedSize()
                .help(Text(verbatim: zoom.help))
                .background { AnchorMarker(box: zoomAnchor) }
        }
        switch draws.editor {
        case .configurator, .plan:
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.compile"), glyph: answered ? .check : .export, anchor: compileAnchor) {
                compileAnchor.showMenu(compileEntries)
            })
        case .board where draws.editingMaster == nil:
            HeadToolButton(tool: HeadTool(help: appearance.string("draws.compile"), glyph: answered ? .check : .export, anchor: outputAnchor) {
                outputAnchor.showMenu([
                    .row(MenuItem(id: "board.preview", label: appearance.text("draws.preview")) {
                        Task {
                            let company = draws.company()
                            guard let url = await BoardExport.preview(draws, company: company) else { return }
                            preview = (url, { Task { if await BoardExport.file(draws, company: company) { answer() } } })
                        }
                    }),
                    .row(MenuItem(id: "board.pdf", label: appearance.text("draws.board.export")) {
                        Task { if await BoardExport.file(draws, company: draws.company()) { answer() } }
                    }),
                ])
            })
        default:
            EmptyView()
        }
    }

    /// The output button answers with a tick for a moment after something went out.
    private func answer() {
        withAnimation(appearance.ease(Tokens.Duration.bloom, Tokens.Easing.bloom)) { answered = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Tokens.Duration.answer))
            withAnimation(appearance.ease(Tokens.Duration.bloom)) { answered = false }
        }
    }

    /// What the surface shows as a value in the head, and the menu behind it.
    private var zoom: (value: String, help: String, entries: () -> [MenuEntry])? {
        switch draws.editor {
        case .draw:
            let sketch = surfaces.sketch
            let ratio = Format.number(Int((PlanEngine.pointsPerMillimetre / sketch.surface.scale).rounded()))
            return (appearance.format("draws.zoom.ratio", ratio), appearance.format("draws.sketch.fit", ratio), {
                [.row(MenuItem(id: "zoom.fit", label: appearance.text("draws.sketch.zoom.fit"), meta: Text(verbatim: "⌘0")) {
                    sketch.fit(draws.sketch.bounds(underlay: nil))
                })] + turnEntries(sketch)
            })
        case .board:
            let board = surfaces.board
            let share = Format.number(Int((board.surface.scale * 100).rounded()))
            return (appearance.format("draws.zoom.share", share), appearance.format("draws.board.zoom", share), boardZoomEntries)
        case .plan:
            let plan = surfaces.plan
            let share = Format.number(Int((plan.surface.scale / PlanEngine.pointsPerMillimetre * 100).rounded()))
            return (appearance.format("draws.zoom.share", share), appearance.format("draws.plan.zoom", share), {
                [.row(MenuItem(id: "zoom.fit", label: appearance.text("draws.sketch.zoom.fit"), meta: Text(verbatim: "⌘0")) { plan.fit(PlanCanvas.box(draws)) }),
                 .row(MenuItem(id: "zoom.actual", label: appearance.text("draws.board.zoom.actual"), meta: Text(verbatim: "⌘1")) {
                     plan.actual(PlanCanvas.box(draws), scale: PlanEngine.pointsPerMillimetre)
                 })]
            })
        case .compare where draws.overlay != nil:
            let table = surfaces.overlay
            let share = Format.number(Int((table.surface.scale * 100).rounded()))
            return (appearance.format("draws.zoom.share", share), appearance.format("draws.board.zoom", share), {
                [.row(MenuItem(id: "zoom.fit", label: appearance.text("draws.sketch.zoom.fit"), meta: Text(verbatim: "⌘0")) { table.fit(table.content) }),
                 .row(MenuItem(id: "zoom.actual", label: appearance.text("draws.board.zoom.actual"), meta: Text(verbatim: "⌘1")) {
                     table.actual(table.content)
                 })] + turnEntries(table)
            })
        default:
            return nil
        }
    }

    private func boardZoomEntries() -> [MenuEntry] {
        let board = surfaces.board
        return [
            .row(MenuItem(id: "zoom.page", label: appearance.text("draws.board.zoom.page"), meta: Text(verbatim: "⌘0")) {
                board.fit(BoardCanvas.box(draws, BoardCanvas.active(draws)))
            }),
            .row(MenuItem(id: "zoom.all", label: appearance.text("draws.board.zoom.all"), meta: Text(verbatim: "⌥⌘0")) { board.fit(BoardCanvas.all(draws)) }),
            .row(MenuItem(id: "zoom.actual", label: appearance.text("draws.board.zoom.actual"), meta: Text(verbatim: "⌘1")) {
                board.actual(BoardCanvas.box(draws, BoardCanvas.active(draws)))
            }),
        ] + turnEntries(board)
    }

    /// Where the piece belongs and how far it is: project, state and editor, the stage on the right.
    private var foot: some View {
        let place = draws.project?.title ?? (draws.draftName.isEmpty ? appearance.string("draws.project.without") : draws.draftName)
        let state = draws.current.map { DrawsText.variant($0.letter, appearance) }
        return HStack(spacing: Raster.gap) {
            Text(verbatim: [place, state, appearance.string(draws.editor.key)].compactMap { $0 }.joined(separator: " › "))
                .designText(\.inkTertiary, Tokens.TextStyle.caption)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
            if draws.editor.live, draws.current != nil {
                StageChip(label: appearance.text(draws.stage.key))
            }
        }
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
    }

    /// Turning the view, the same on every surface; two fingers turn it as well.
    private func turnEntries(_ surface: SurfaceDesk) -> [MenuEntry] {
        [.separator(id: "turn.line"),
         .row(MenuItem(id: "turn.quarter", label: appearance.text("draws.view.turn")) { surface.turn(by: .pi / 2) }),
         .row(MenuItem(id: "turn.reset", label: appearance.text("draws.view.straighten")) { surface.straighten() })]
    }

    private var viewTool: HeadTool? {
        switch draws.editor {
        case .configurator:
            guard draws.room.kind == .photo, draws.photo != nil else { return nil }
            return HeadTool(help: appearance.string("draws.underlay"), glyph: .attach, selected: draws.underlay,
                            label: appearance.text("draws.underlay")) { draws.underlay.toggle() }
        case .plan:
            return HeadTool(help: appearance.string("draws.layout.choose"), glyph: .grid,
                            label: appearance.text(layoutKey(draws.packs.layout(draws.layout)?.id)),
                            anchor: layoutAnchor) { layoutAnchor.showMenu(layoutEntries) }
        case .draw:
            return HeadTool(help: appearance.string("draws.sketch.underlay"), glyph: .attach, selected: draws.sketch.underlay != nil && draws.underlay,
                            label: appearance.text("draws.sketch.underlay"), anchor: underlayAnchor) {
                if draws.sketch.underlay == nil { chooseUnderlay() } else { underlayAnchor.showMenu(underlayEntries) }
            }
        case .board, .compare, .render, .files:
            return nil
        }
    }

    private var underlayEntries: [MenuEntry] {
        [.row(MenuItem(id: "underlay.choose", label: appearance.text("draws.sketch.underlay.choose")) { chooseUnderlay() }),
         .row(MenuItem(id: "underlay.show", label: appearance.text("draws.sketch.underlay.show"), checked: draws.underlay) { draws.underlay.toggle() }),
         .separator(id: "underlay.line"),
         .row(MenuItem(id: "underlay.remove", label: appearance.text("draws.sketch.underlay.remove")) { draws.removeUnderlay() })]
    }

    private func chooseUnderlay() {
        let panel = NSOpenPanel()
        panel.appearance = ForeignContent.panel
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image, .pdf]
        panel.directoryURL = draws.projectFolder ?? draws.templatesFolder()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        draws.underlay = true
        draws.useUnderlay(url)
    }

    private func layoutKey(_ id: String?) -> String {
        "draws.layout." + (id ?? "")
    }

    private var layoutEntries: [MenuEntry] {
        let chosen = draws.packs.layout(draws.layout)?.id
        let layouts: [MenuEntry] = draws.packs.layouts.map { layout in
            .row(MenuItem(id: "layout." + layout.id, label: appearance.text(layoutKey(layout.id)),
                          checked: layout.id == chosen) {
                draws.choose(layout: layout.id)
            })
        }
        return layouts + [.separator(id: "layout.compare.line"),
                          .row(MenuItem(id: "layout.compare", label: appearance.text("draws.editor.compare")) { draws.editor = .compare })]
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
        var entries: [MenuEntry] = [
            .row(MenuItem(id: "none", label: appearance.text("draws.project.without"), checked: draws.projectID == nil) {
                draws.choose(project: nil)
            }),
        ]
        let recent = draws.recentProjects
        if !recent.isEmpty { entries.append(.separator(id: "recent")) }
        entries += recent.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: project.number.isEmpty ? nil : Text(verbatim: project.number),
                          checked: draws.projectID == project.id) {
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
                          labelKey: "draws.project.search",
                          toggle: {
                              notProject = false
                              draws.searchingProjects.toggle()
                          },
                          submit: { if let first = draws.foundProjects.first { draws.choose(project: first.id) } })
    }

    private var found: some View {
        let projects = draws.foundProjects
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
                        .designText(\.inkTertiary, Tokens.TextStyle.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Raster.listInset)
                }
            }
            .padding(Raster.listInset)
        }
        .scrollIndicators(.never)
        .scrollEdge($scrolled)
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
        let missing = draws.planGap.map { appearance.text($0.key) }
        return [
            .row(MenuItem(id: "plan.preview", label: appearance.text("draws.preview"), meta: missing) {
                guard let url = PlanExport.render(draws) else { return draws.fail(.plan(draws.planGap?.key ?? PlanExport.unrendered)) }
                preview = (url, { PlanExport.file(draws) })
            }),
            .row(MenuItem(id: "plan.pdf", label: appearance.text("draws.compile.pdf"),
                          meta: draws.filing ? appearance.text("draws.compile.filing")
                              : PlanExport.blocked(draws).map { appearance.text($0.key) } ?? missing) { PlanExport.file(draws) }),
            .row(MenuItem(id: "plan.mail", label: appearance.text("draws.compile.mail"),
                          meta: canMail() ? missing : appearance.text("draws.mail.none")) { mailPlan() }),
        ]
    }

    private func mailPlan() {
        guard canMail() else { return draws.fail(.plan("draws.mail.none")) }
        guard let variant = draws.current else { return draws.fail(.plan(PlanGap.noZone.key)) }
        if draws.filedFile == nil, let gap = draws.planGap { return draws.fail(.plan(gap.key)) }
        let filed = draws.filedFile
        let rendered = filed == nil ? PlanExport.render(draws) : nil
        guard filed != nil || rendered != nil else { return draws.fail(.plan(PlanExport.unrendered)) }
        Task {
            var attached = filed ?? rendered
            if let rendered, draws.canFile, let placed = await draws.file(rendered, of: variant) { attached = placed }
            let text = DrawsText.mail(draws, variant, file: attached?.lastPathComponent, appearance)
            switch mail(text.subject, text.body, attached) {
            case .drafted: break
            case .unreadable: draws.fail(.plan("draws.failure.unmailed"))
            case .noAccount: draws.fail(.plan("draws.mail.none"))
            }
        }
    }
}
