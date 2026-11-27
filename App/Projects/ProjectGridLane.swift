import AppKit
import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectGridLane: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let folders: FolderConnectorState
    let form: ProjectFormState
    let desk: DeskState
    let reveal: () -> Void
    let openSettings: () -> Void
    @State private var hot: String?
    @State private var scrolled = false
    @State private var arrange = AnchorBox()
    @State private var layoutAnchor = AnchorBox()

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                head(width: proxy.size.width)
                content
            }
            .readsScrollEdge($scrolled)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { folders.reconnect() }
        .task { await projects.loadIfNeeded() }
    }

    private func head(width: Double) -> some View {
        let name = projects.facet ?? appearance.string(projects.category.key)
        let count = projects.visible.count
        return LaneHead(scrolled: scrolled, search: folders.connected ? search : nil,
                        filter: folders.connected ? arrangeTool : nil,
                        view: folders.connected ? layoutTool : nil,
                        fold: LaneFold(desk: desk, lane: .center, name: name)) {
            HeaderTitle(text: Text(verbatim: name), count: count > 0 ? Format.number(count) : nil)
        }
    }

    private var search: HeadSearch {
        @Bindable var projects = projects
        return HeadSearch(query: $projects.query, active: projects.searching, placeholder: appearance.text("projects.search.placeholder"),
                          labelKey: "projects.search",
                          toggle: {
                              projects.searching.toggle()
                              if !projects.searching { projects.query = "" }
                          },
                          submit: {})
    }

    private var arrangeTool: HeadTool {
        HeadTool(help: appearance.string("projects.order"), glyph: .filter, selected: projects.order != ProjectOrder(), anchor: arrange,
                 action: arrangeMenu)
    }

    private var layoutTool: HeadTool {
        HeadTool(help: appearance.string("projects.layout"), glyph: projects.layout == .rows ? .list : .grid,
                 selected: projects.layout != .rows, anchor: layoutAnchor, action: layoutMenu)
    }

    private func layoutMenu() {
        layoutAnchor.showMenu(ProjectArrangement.allCases.map { layout in
            .row(MenuItem(id: "layout." + layout.rawValue, label: appearance.text(layout.key), checked: projects.layout == layout) {
                projects.layout = layout
            })
        })
    }

    @ViewBuilder
    private var content: some View {
        if folders.unreachable {
            ContentPlaceholder(kind: .failed, title: appearance.text("projects.folder.state.unreachable"),
                               text: appearance.text("projects.unreachable")) {
                Glyph(.alert)
            } action: {
                TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { folders.reconnect() }
            }
        } else if !folders.connected {
            ContentPlaceholder(kind: .permissionRequired, title: appearance.text("projects.none.title"),
                               text: appearance.text("projects.none.text")) {
                Glyph(.folder)
            } action: {
                TextButton(label: appearance.text("projects.connect"), kind: .neutral) { openSettings() }
            }
        } else if projects.loading && projects.projects.isEmpty {
            ContentPlaceholder(loading: appearance.text("projects.loading"))
        } else if projects.unreadable && projects.projects.isEmpty {
            ContentPlaceholder(kind: .failed, text: appearance.text("projects.unreadable")) {
                Glyph(.alert)
            } action: {
                TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { Task { await projects.reload() } }
            }
        } else if projects.visible.isEmpty {
            ContentPlaceholder(kind: projects.projects.isEmpty ? .empty : .noResults,
                               text: appearance.text(projects.projects.isEmpty ? "projects.empty" : "projects.noResults")) {
                Glyph(projects.query.isEmpty ? .folder : .search)
            } action: {
                EmptyView()
            }
        } else if projects.layout == .board {
            board
        } else {
            list
        }
    }

    private var board: some View {
        ColumnBoard(columns: ProjectBoardEngine.columns(projects.visible, phases: form.form.phases).map(boardColumn),
                    payload: { ProjectDragPayload(id: $0.id) },
                    drop: { [projects] payload, phase in
                        guard payload.isValid else { return }
                        Task { await projects.setPhase(payload.id, phase) }
                    }) { project in
            BoardCard(title: Text(verbatim: project.title), meta: Text(verbatim: Format.join([project.number, ProjectText.subject(project)])),
                      selected: project.id == projects.selectedID) { open(project) }
                .rightClickMenu(before: { open(project) }) { ProjectActions.menu(project, projects: projects, appearance: appearance) }
        }
        .padding(.top, CGFloat(Raster.contentTop))
    }

    private func boardColumn(_ column: ProjectBoardColumn) -> BoardColumn<Project> {
        BoardColumn(id: column.phase,
                    title: column.phase.isEmpty ? Text(verbatim: appearance.format("projects.group.without", appearance.string("projects.phase")))
                        : Text(verbatim: column.phase),
                    items: column.projects)
    }

    private var list: some View {
        let groups = groups
        let lasts = Set(groups.compactMap { $0.projects.last?.id })
        let order = groups.flatMap(\.projects).map(\.id)
        return RowsOrTiles(groups: groups.map(rowsGroup), layout: projects.layout == .tiles ? .tiles : .rows) { project in
            ProjectRow(projects: projects, project: project, separated: !lasts.contains(project.id), choose: { open(project) },
                       pin: { open(project, pin: true) })
                .rightClickMenu(before: { open(project) }) { ProjectActions.menu(project, projects: projects, appearance: appearance) }
                .draggable(ProjectDragPayload(id: project.id))
                .dropSpot(ProjectDragPayload.self, axis: .vertical) { payload, place in drop(payload, on: project, place) }
        } tile: { project in
            OverviewTile(entry: entry(project), index: order.firstIndex(of: project.id) ?? 0, size: .medium, hot: hot == project.id,
                         dimmed: hot != nil && hot != project.id, aim: { hot = $0 })
                .task(id: project.modified) { await projects.loadLatest(project.id) }
                .rightClickMenu(before: { open(project) }) { ProjectActions.menu(project, projects: projects, appearance: appearance) }
                .draggable(ProjectDragPayload(id: project.id))
                .dropSpot(ProjectDragPayload.self, axis: .horizontal) { payload, place in drop(payload, on: project, place) }
        }
    }

    private func drop(_ payload: ProjectDragPayload, on project: Project, _ place: DropPlace) {
        guard payload.isValid else { return }
        Task { await projects.drop(payload.id, on: project.id, after: place == .after) }
    }

    private var order: ProjectOrder { projects.order }

    private var groups: [ProjectGroup] { projects.groups }

    private func rowsGroup(_ group: ProjectGroup) -> RowsGroup<Project> {
        let label: Text? = group.label.map { label in
            label.isEmpty ? Text(verbatim: appearance.format("projects.group.without", appearance.string(order.group.key))) : Text(verbatim: label)
        }
        return RowsGroup(id: group.id, label: label, items: group.projects)
    }

    private func open(_ project: Project, pin: Bool = false) {
        projects.overview = false
        projects.select(project.id, pin: pin)
        reveal()
    }

    private func entry(_ project: Project) -> OverviewEntry {
        ProjectText.entry(project, projects: projects, appearance: appearance, current: project.id == projects.selectedID) { open(project) }
    }

    private func arrangeMenu() {
        let current = order
        var entries: [MenuEntry] = [.head(id: "sort", label: appearance.text("projects.order.sort"))]
        entries += ProjectSort.allCases.map { sort in
            .row(MenuItem(id: "sort." + sort.rawValue, label: appearance.text(sort.key), checked: current.sort == sort) {
                projects.sort(by: sort)
            })
        }
        entries += [.separator(id: "between"), .head(id: "group", label: appearance.text("projects.order.group"))]
        entries += ProjectGrouping.allCases.map { group in
            .row(MenuItem(id: "group." + group.rawValue, label: appearance.text(group.key), checked: current.group == group) {
                projects.order.group = group
            })
        }
        arrange.showMenu(entries)
    }
}

struct ProjectRow: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let project: Project
    let separated: Bool
    let choose: () -> Void
    let pin: () -> Void

    var body: some View {
        let selected = project.id == projects.selectedID
        let tone = InkSet.of(selected)
        let details = ProjectText.details(project)
        RichRow(selected: selected, separated: separated && !selected) {
            Mark(.text(Initials.from(project.title)), inverted: selected)
        } title: {
            RowTitle(Text(verbatim: project.title), help: Text(verbatim: project.name))
        } meta: {
            if project.facts.favorite {
                Glyph.small(.flag).foregroundStyle(appearance.color(tone.secondary))
            }
            RowMeta(Text(verbatim: ProjectText.day(project.modified, locale: appearance.locale)))
        } lines: {
            let subject = ProjectText.subject(project)
            if !subject.isEmpty { RowLine(Text(verbatim: subject)) }
            RowLine(details.isEmpty ? appearance.text("projects.card.noDetails") : Text(verbatim: details), faint: details.isEmpty)
        } actions: {
            RowActions {
                ForEach(ProjectActions.commands(project, projects: projects, appearance: appearance)) { command in
                    RowAction(help: command.help, glyph: command.icon, action: command.run)
                }
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: CGFloat(Tokens.Radius.row)))
        .onTapGesture(perform: choose)
        .simultaneousGesture(TapGesture(count: 2).onEnded(pin))
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { choose() }
    }
}

@MainActor
enum ProjectActions {
    static func commands(_ project: Project, projects: ProjectsState, appearance: Appearance) -> [OverviewCommand] {
        let id = project.id
        let favorite = project.facts.favorite
        var actions = [
            OverviewCommand(id: "favorite", help: appearance.string(favorite ? "projects.action.unfavorite" : "projects.action.favorite"),
                            icon: .flag, tone: favorite ? \.ink : \.inkSecondary) { toggleFavorite(id, projects: projects) },
            OverviewCommand(id: "folder", help: appearance.string("projects.action.folder"), icon: .folder, tone: \.inkSecondary) {
                openFolder(id, projects: projects)
            }
        ]
        if !project.facts.archived {
            actions.append(OverviewCommand(id: "archive", help: appearance.string("projects.action.archive"), icon: .archive,
                                          tone: \.inkSecondary) { Task { await projects.archive(id) } })
        }
        return actions
    }

    static func menu(_ project: Project, projects: ProjectsState, appearance: Appearance) -> [MenuEntry] {
        commands(project, projects: projects, appearance: appearance).map { command in
            .row(MenuItem(id: command.id, label: Text(verbatim: command.help), glyph: command.icon, action: command.run))
        }
    }

    static func toggleFavorite(_ id: String, projects: ProjectsState) {
        Task { await projects.change(id) { $0.favorite.toggle() } }
    }

    static func openFolder(_ id: String, projects: ProjectsState) {
        Task {
            if let url = await projects.folder(of: id), !NSWorkspace.shared.open(url) { projects.failFolder() }
        }
    }
}
