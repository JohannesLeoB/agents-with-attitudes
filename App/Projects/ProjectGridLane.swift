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
    let desk: DeskState
    let reveal: () -> Void
    let openSettings: () -> Void
    @State private var hot: String?
    @State private var scrolled = false
    @State private var arrange = AnchorBox()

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
        .task(id: folders.connected) { await projects.reload() }
    }

    private func head(width: Double) -> some View {
        let name = projects.facet ?? appearance.string(projects.category.key)
        let count = projects.visible.count
        return LaneHead(scrolled: scrolled, lane: .center, search: folders.connected ? search : nil,
                        filter: folders.connected ? arrangeTool : nil,
                        view: RowsLayout.offered(width: width) || projects.tiles ? layoutTool : nil,
                        fold: LaneFold(desk: desk, lane: .center, name: name)) {
            HeaderTitle(text: Text(verbatim: name), count: count > 0 ? Format.number(count) : nil)
        }
    }

    private var search: HeadSearch {
        @Bindable var projects = projects
        return HeadSearch(query: $projects.query, active: projects.searching, placeholder: appearance.text("projects.search.placeholder"),
                          labelKey: "projects.search", openHelp: appearance.string("projects.search.open"),
                          closeHelp: appearance.string("projects.search.close"),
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
        HeadTool.layout(projects.tiles ? .tiles : .rows, help: appearance.string(projects.tiles ? "projects.layout.rows" : "projects.layout.tiles")) {
            projects.tiles.toggle()
        }
    }

    @ViewBuilder
    private var content: some View {
        if folders.unreachable {
            ContentPlaceholder(kind: .failed, title: appearance.text("projects.folder.state.unreachable"),
                               text: appearance.text("projects.unreachable")) {
                Glyph(.alert)
            } action: {
                TextButton(label: appearance.text("projects.retry"), kind: .neutral) { folders.reconnect() }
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
                TextButton(label: appearance.text("projects.retry"), kind: .neutral) { Task { await projects.reload() } }
            }
        } else if projects.visible.isEmpty {
            ContentPlaceholder(kind: projects.projects.isEmpty ? .empty : .noResults,
                               text: appearance.text(projects.projects.isEmpty ? "projects.empty" : "projects.noResults")) {
                Glyph(projects.query.isEmpty ? .folder : .search)
            } action: {
                EmptyView()
            }
        } else {
            list
        }
    }

    private var list: some View {
        let groups = groups
        let lasts = Set(groups.compactMap { $0.projects.last?.id })
        let order = groups.flatMap(\.projects).map(\.id)
        return RowsOrTiles(groups: groups.map(rowsGroup), layout: projects.tiles ? .tiles : .rows) { project in
            ProjectRow(projects: projects, project: project, separated: !lasts.contains(project.id), choose: { open(project) },
                       pin: { open(project, pin: true) })
                .draggable(ProjectDragPayload(id: project.id))
                .dropSpot(ProjectDragPayload.self, axis: .vertical) { payload, place in drop(payload, on: project, place) }
        } tile: { project in
            OverviewTile(entry: entry(project), index: order.firstIndex(of: project.id) ?? 0, size: .medium, hot: hot == project.id,
                         dimmed: hot != nil && hot != project.id, aim: { hot = $0 })
                .task(id: project.modified) { await projects.loadLatest(project.id) }
                .draggable(ProjectDragPayload(id: project.id))
                .dropSpot(ProjectDragPayload.self, axis: .horizontal) { payload, place in drop(payload, on: project, place) }
        }
    }

    private func drop(_ payload: ProjectDragPayload, on project: Project, _ place: DropPlace) {
        guard payload.valid else { return }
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
        let latest = projects.latest[project.id]
        let details = ProjectText.details(project)
        return OverviewEntry(
            id: project.id, mark: .text(Initials.from(project.title)), headline: Text(verbatim: project.title),
            meta: Text(verbatim: ProjectText.date(latest?.modified ?? project.modified, appearance: appearance)),
            highlighted: project.facts.favorite,
            body: ProjectText.subject(project),
            preview: [details.isEmpty ? appearance.string("projects.card.noDetails") : details, latest.map { appearance.format("projects.card.latest", $0.name) } ?? ""].filter { !$0.isEmpty }
                .joined(separator: "\n"),
            badge: Text(verbatim: ProjectText.badge(project, appearance: appearance)),
            current: project.id == projects.selectedID,
            commands: ProjectActions.commands(project, projects: projects, appearance: appearance)) {
                open(project)
            }
    }

    private func arrangeMenu() {
        let check = appearance.text(SettingsKeys.menuCheck)
        let current = order
        var entries: [MenuEntry] = [.head(id: "sort", label: appearance.text("projects.order.sort"))]
        entries += ProjectSort.allCases.map { sort in
            .row(MenuItem(id: "sort." + sort.rawValue, label: appearance.text(sort.key), check: current.sort == sort ? check : nil) {
                projects.sort(by: sort)
            })
        }
        entries += [.separator(id: "between"), .head(id: "group", label: appearance.text("projects.order.group"))]
        entries += ProjectGrouping.allCases.map { group in
            .row(MenuItem(id: "group." + group.rawValue, label: appearance.text(group.key), check: current.group == group ? check : nil) {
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
            Text(verbatim: project.title)
                .designText(tone.primary, size: Tokens.TextSize.body, weight: .medium)
                .lineLimit(1)
                .truncationMode(.tail)
                .help(Text(verbatim: project.name))
        } meta: {
            if project.facts.favorite {
                Glyph.small(.flag).foregroundStyle(appearance.color(tone.secondary))
            }
            Text(verbatim: ProjectText.date(project.modified, appearance: appearance))
                .designText(tone.tertiary, size: Tokens.TextSize.small)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        } lines: {
            Text(verbatim: ProjectText.subject(project))
                .designText(tone.secondary, size: Tokens.TextSize.body)
                .lineLimit(1)
                .frame(height: Raster.line, alignment: .leading)
            Group {
                if details.isEmpty {
                    appearance.text("projects.card.noDetails").designText(tone.tertiary, size: Tokens.TextSize.body, weight: .light)
                } else {
                    Text(verbatim: details).designText(tone.secondary, size: Tokens.TextSize.body, weight: .light)
                }
            }
            .lineLimit(1)
            .frame(height: Raster.line, alignment: .leading)
        } actions: {
            RowActions {
                ForEach(ProjectActions.actions(project, projects: projects, appearance: appearance)) { command in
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
enum ProjectText {
    static func subject(_ project: Project) -> String {
        !project.customer.isEmpty && project.customer != project.title ? project.customer : project.name
    }

    static func details(_ project: Project) -> String {
        [project.facts.phase, project.facts.kind].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    static func badge(_ project: Project, appearance: Appearance) -> String {
        let first = project.lead ? appearance.string("projects.card.lead") : project.number
        let tag: String? = switch project.factsStatus {
        case .cloud: appearance.string("projects.card.cloud")
        case .unreadable: appearance.string("projects.card.unreadable")
        case .loaded: project.facts.favorite ? appearance.string("projects.card.favorite") : nil
        }
        return [first, tag ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func date(_ date: Date?, appearance: Appearance) -> String {
        guard let date else { return "" }
        let calendar = Calendar.current
        let locale = appearance.locale
        if calendar.isDateInToday(date) { return date.formatted(.dateTime.hour().minute().locale(locale)) }
        if calendar.isDate(date, equalTo: Date(), toGranularity: .year) { return date.formatted(.dateTime.day().month(.abbreviated).locale(locale)) }
        return date.formatted(.dateTime.day().month(.abbreviated).year().locale(locale))
    }
}

struct ProjectAction: Identifiable {
    let id: String
    let help: String
    let icon: Icon
    let tone: KeyPath<Colors, ColorValue>
    let run: () -> Void

    var command: OverviewCommand { OverviewCommand(id: id, help: help, icon: icon, tone: tone, run: run) }
}

@MainActor
enum ProjectActions {
    static func commands(_ project: Project, projects: ProjectsState, appearance: Appearance) -> [OverviewCommand] {
        actions(project, projects: projects, appearance: appearance).map(\.command)
    }

    static func actions(_ project: Project, projects: ProjectsState, appearance: Appearance) -> [ProjectAction] {
        let id = project.id
        let favorite = project.facts.favorite
        var actions = [
            ProjectAction(id: "favorite", help: appearance.string(favorite ? "projects.action.unfavorite" : "projects.action.favorite"),
                          icon: .flag, tone: favorite ? \.ink : \.inkSecondary) { toggleFavorite(id, projects: projects) },
            ProjectAction(id: "folder", help: appearance.string("projects.action.folder"), icon: .folder, tone: \.inkSecondary) {
                openFolder(id, projects: projects)
            }
        ]
        if !project.facts.archived {
            actions.append(ProjectAction(id: "archive", help: appearance.string("projects.action.archive"), icon: .archive,
                                         tone: \.inkSecondary) { Task { await projects.archive(id) } })
        }
        return actions
    }

    static func toggleFavorite(_ id: String, projects: ProjectsState) {
        Task { await projects.change(id) { $0.favorite.toggle() } }
    }

    static func openFolder(_ id: String, projects: ProjectsState) {
        Task {
            if let url = await projects.folder(of: id) { NSWorkspace.shared.open(url) }
        }
    }
}
