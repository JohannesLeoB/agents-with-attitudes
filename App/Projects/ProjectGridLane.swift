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
    @State private var arrange = AnchorBox()

    var body: some View {
        VStack(spacing: 0) {
            head
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { folders.reconnect() }
        .task(id: folders.connected) { await projects.reload() }
    }

    private var head: some View {
        let name = appearance.string(projects.category.key)
        let open = desk.widths.all.filter { $0 > desk.measure.laneFolded }.count
        let maxed = desk.laneMode(desk.currentID).maximized == .center
        return LaneHead(lane: .center) {
            HeaderTitle(text: Text(verbatim: name))
            if !projects.visible.isEmpty { Counter(value: Format.number(projects.visible.count)) }
            Spacer(minLength: 0)
            SymbolButton(help: appearance.string("projects.order"), glyph: .list, pressed: false) { arrangeMenu() }
                .background(AnchorMarker(box: arrange))
            SymbolButton(help: maxed ? appearance.string("settings.account.back") : appearance.format("mail.grow.named", name),
                         glyph: maxed ? .shrink : .expand, pressed: false) { desk.toggleMaximize(.center) }
            if open > 1 {
                SymbolButton(help: appearance.format("mail.fold.named", name), glyph: .minus, pressed: false) { desk.toggleFold(.center) }
            }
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
                Glyph(.folder)
            } action: {
                EmptyView()
            }
        } else {
            OverviewGrid(groups: groups, size: .medium, hot: hot, aim: { hot = $0 })
        }
    }

    private var order: ProjectOrder { projects.order ?? form.form.order }

    private var groups: [OverviewGroup] {
        let grouping = order.group
        return projects.groups(form.form.order).map { group in
            let label: Text? = group.label.map { label in
                label.isEmpty ? Text(verbatim: appearance.format("projects.group.without", appearance.string(grouping.key))) : Text(verbatim: label)
            }
            return OverviewGroup(id: group.id, label: label, entries: group.projects.map(entry))
        }
    }

    private func entry(_ project: Project) -> OverviewEntry {
        let facts = project.facts
        let title = project.title
        let tagKey: String? = switch project.factsStatus {
        case .cloud: "projects.card.cloud"
        case .unreadable: "projects.card.unreadable"
        case .loaded: facts.favorite ? "projects.card.favorite" : nil
        }
        return OverviewEntry(
            id: project.id, mark: .text(Initials.from(title)), title: Text(verbatim: title),
            date: project.lead ? appearance.text("projects.card.lead") : Text(verbatim: project.number),
            unread: false,
            subject: facts.title.isEmpty ? "" : project.customer,
            preview: [facts.phase, facts.kind].filter { !$0.isEmpty }.joined(separator: " · "),
            tag: tagKey.map { appearance.text($0) },
            current: project.id == projects.selectedID && projects.creating == nil) {
                projects.select(project.id)
                reveal()
            }
    }

    private func arrangeMenu() {
        let check = appearance.text(SettingsKeys.menuCheck)
        let current = order
        var entries: [MenuEntry] = [.head(id: "sort", label: appearance.text("projects.order.sort"))]
        entries += ProjectSort.allCases.map { sort in
            .row(MenuItem(id: "sort." + sort.rawValue, label: appearance.text(sort.key), check: current.sort == sort ? check : nil) {
                projects.order = ProjectOrder(sort: sort, group: current.group)
            })
        }
        entries += [.separator(id: "between"), .head(id: "group", label: appearance.text("projects.order.group"))]
        entries += ProjectGrouping.allCases.map { group in
            .row(MenuItem(id: "group." + group.rawValue, label: appearance.text(group.key), check: current.group == group ? check : nil) {
                projects.order = ProjectOrder(sort: current.sort, group: group)
            })
        }
        if projects.order != nil {
            entries += [.separator(id: "company"), .row(MenuItem(id: "company", label: appearance.text("projects.order.company")) {
                projects.order = nil
            })]
        }
        arrange.showMenu(entries)
    }
}
