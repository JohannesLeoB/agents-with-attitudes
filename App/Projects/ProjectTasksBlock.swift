import AppKit
import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectTasksBlock: View {
    @Environment(\.appearance) private var appearance
    let tasks: ProjectTasksState
    let project: Project
    let connect: () -> Void
    @State private var anchor = AnchorBox()

    var body: some View {
        let link = tasks.link(of: project)
        VStack(alignment: .leading, spacing: 0) {
            BlockHead(key: "projects.tasks")
            if !tasks.connected {
                ContentPlaceholder(kind: .permissionRequired, title: appearance.text("projects.tasks.notConnected"),
                                   text: appearance.text("projects.tasks.notConnected.text"), glyph: { Glyph(.plug) },
                                   action: { TextButton(label: appearance.text("projects.tasks.connect"), kind: .accent, action: connect) })
            } else if let link {
                FieldRow(label: Text(verbatim: link.name), sub: appearance.text("projects.tasks.list")) {
                    ChoiceButton(label: appearance.text("projects.tasks.change"), entries: { listEntries }, anchor: anchor)
                }
                FieldRow(label: appearance.text("projects.layout"), line: false) {
                    SegmentedControl(options: [SegmentOption(id: false, label: appearance.text("projects.tasks.asList")),
                                               SegmentOption(id: true, label: appearance.text("projects.tasks.asBoard"))],
                                     selection: Binding(get: { tasks.board }, set: { tasks.board = $0 }))
                }
                milestones
                list(link)
            } else {
                ContentPlaceholder(kind: .empty, title: appearance.text("projects.tasks.none"), text: appearance.text("projects.tasks.none.text"),
                                   glyph: { Glyph(.list) },
                                   action: { ChoiceButton(label: appearance.text("projects.tasks.choose"), entries: { listEntries }, anchor: anchor) })
            }
        }
        .task(id: link?.id) {
            if link == nil { await tasks.loadLists() } else { await tasks.load(project) }
        }
    }

    @ViewBuilder
    private func list(_ link: ProjectLink) -> some View {
        if tasks.failed.contains(project.id) {
            Notice(kind: .failure, title: appearance.text("projects.tasks.failed")) {
                TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { Task { await tasks.load(project) } }
            }
        } else if let all = tasks.tasks[project.id] {
            let found = all.filter { !$0.milestone }
            if found.isEmpty {
                BlockNote(text: appearance.text("projects.tasks.empty"))
            } else if tasks.board {
                board(found, statuses: tasks.statuses[link.id] ?? [])
            } else {
                ForEach(Array(found.enumerated()), id: \.element.id) { index, task in
                    ProjectTaskRow(tasks: tasks, project: project, task: task, statuses: tasks.statuses[link.id] ?? [],
                                   line: index < found.count - 1)
                }
            }
        } else {
            ContentPlaceholder(loading: appearance.text("projects.tasks.loading"))
        }
    }

    @ViewBuilder
    private var milestones: some View {
        let found = (tasks.tasks[project.id] ?? []).filter(\.milestone)
        if !found.isEmpty {
            BlockHead(key: "projects.milestones")
            ForEach(Array(found.enumerated()), id: \.element.id) { index, task in
                FieldRow(label: Text(verbatim: task.name), line: index < found.count - 1) {
                    ValueText(text: Text(verbatim: task.due.map { Format.day($0, locale: appearance.locale) } ?? appearance.string("projects.milestones.open")))
                }
            }
            BlockHead(key: "projects.tasks")
        }
    }

    private func board(_ found: [ProjectTask], statuses: [String]) -> some View {
        let order = (statuses + found.map(\.status)).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        return ColumnBoard(columns: order.map { status in BoardColumn(id: status, title: Text(verbatim: status), items: found.filter { $0.status == status }) },
                           axes: .horizontal, inset: Raster.markEdge,
                           payload: { TaskDragPayload(id: $0.id) },
                           drop: { [tasks, project] payload, status in
                               guard let task = tasks.tasks[project.id]?.first(where: { $0.id == payload.id }) else { return }
                               Task { await tasks.setStatus(status, of: task, in: project) }
                           }) { task in
            BoardCard(title: Text(verbatim: task.name), meta: task.due.map { Text(verbatim: Format.day($0, locale: appearance.locale)) }) {
                if let url = task.url { NSWorkspace.shared.open(url) }
            }
        }
    }

    private var listEntries: [MenuEntry] {
        guard let lists = tasks.lists else {
            Task { await tasks.loadLists() }
            return [.head(id: "loading", label: appearance.text(tasks.listsFailed ? "projects.tasks.listsFailed" : "projects.tasks.loading"))]
        }
        return LinkChoiceMenu.entries(lists, checked: tasks.link(of: project)?.id) { list in Task { await tasks.choose(list, for: project) } }
    }
}

private struct ProjectTaskRow: View {
    @Environment(\.appearance) private var appearance
    let tasks: ProjectTasksState
    let project: Project
    let task: ProjectTask
    let statuses: [String]
    let line: Bool
    @State private var anchor = AnchorBox()

    var body: some View {
        FieldRow(label: Text(verbatim: task.name), sub: task.due.map { Text(verbatim: Format.day($0, locale: appearance.locale)) }, line: line) {
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                ChoiceButton(label: Text(verbatim: task.status), entries: { entries }, anchor: anchor)
                if let url = task.url {
                    RowAction(help: appearance.string("projects.tasks.open"), glyph: .openLink) { NSWorkspace.shared.open(url) }
                }
            }
        }
        .rightClickMenu { entries + openEntry }
    }

    private var entries: [MenuEntry] {
        statuses.map { status in
            .row(MenuItem(id: "status." + status, label: Text(verbatim: status), checked: status == task.status) {
                Task { await tasks.setStatus(status, of: task, in: project) }
            })
        }
    }

    private var openEntry: [MenuEntry] {
        guard let url = task.url else { return [] }
        return [.separator(id: "open.separator"),
                .row(MenuItem(id: "open", label: appearance.text("projects.tasks.open"), glyph: .openLink) { NSWorkspace.shared.open(url) })]
    }
}
