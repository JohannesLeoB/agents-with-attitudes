import Chrome
import Core
import Design
import Draws
import Project
import Shell
import SwiftUI

struct CanvasLane: View {
    @Environment(\.appearance) private var appearance
    let draws: DrawsState
    let desk: DeskState
    let mail: (String, String, URL?) -> Bool
    let canMail: () -> Bool
    @State private var projectAnchor = AnchorBox()
    @State private var compileAnchor = AnchorBox()
    @State private var variantAnchor = AnchorBox()

    var body: some View {
        VStack(spacing: 0) {
            head
            DotCanvas {
                switch draws.editor {
                case .configurator: ConfiguratorCanvas(draws: draws)
                case .plan: PlanCanvas(draws: draws)
                case .draw, .board, .render:
                    Text(verbatim: appearance.format("draws.canvas.empty", appearance.string(draws.editor.key)))
                        .designText(\.inkTertiary, size: Tokens.TextSize.body)
                }
            }
            .padding(Raster.listInset)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var head: some View {
        LaneHead(lane: .center, view: viewTool,
                 fold: LaneFold(desk: desk, lane: .center, name: draws.project?.title ?? appearance.string(draws.editor.key))) {
            if let project = draws.project {
                HeaderTitle(text: Text(verbatim: project.title), help: appearance.text("draws.project.choose"),
                            menuTitle: appearance.text("draws.project.choose"), menu: projectEntries)
            }
        } actions: {
            if draws.project == nil {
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
            return HeadTool(help: appearance.string("draws.compare.mode"), glyph: .compare, selected: draws.comparing,
                            label: appearance.text("draws.compare.mode")) { draws.comparing.toggle() }
        case .draw, .board, .render:
            return nil
        }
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
        let active = ProjectListEngine.filter(draws.projects.projects, query: "", category: .active)
        if !active.isEmpty { entries.append(.separator(id: "projects")) }
        entries += active.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: project.number.isEmpty ? nil : Text(verbatim: project.number),
                          check: draws.projectID == project.id ? check : nil) {
                draws.choose(project: project.id)
            })
        }
        return entries
    }

    private var compileEntries: [MenuEntry] {
        let tooLarge = draws.setup.sheet.drawable && draws.planScale == nil ? appearance.text("draws.plan.tooLarge") : nil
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
