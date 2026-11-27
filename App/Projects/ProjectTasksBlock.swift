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
                FieldRow(label: Text(verbatim: link.name), sub: appearance.text("projects.tasks.list"), line: false) {
                    ChoiceButton(label: appearance.text("projects.tasks.change"), entries: { listEntries }, anchor: anchor)
                }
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
        let found = tasks.tasks[project.id]
        if tasks.failed.contains(project.id) {
            Notice(kind: .failure, title: appearance.text("projects.tasks.failed")) {
                TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { Task { await tasks.load(project) } }
            }
        } else if let found {
            if found.isEmpty {
                BlockNote(text: appearance.text("projects.tasks.empty"))
            }
            ForEach(Array(found.enumerated()), id: \.element.id) { index, task in
                ProjectTaskRow(tasks: tasks, project: project, task: task, statuses: tasks.statuses[link.id] ?? [],
                               line: index < found.count - 1)
            }
        } else {
            ContentPlaceholder(loading: appearance.text("projects.tasks.loading"))
        }
    }

    private var listEntries: [MenuEntry] {
        guard let lists = tasks.lists else {
            Task { await tasks.loadLists() }
            return [.head(id: "loading", label: appearance.text(tasks.listsFailed ? "projects.tasks.listsFailed" : "projects.tasks.loading"))]
        }
        var entries: [MenuEntry] = []
        for place in lists.map(\.place).reduce(into: [String](), { if !$0.contains($1) { $0.append($1) } }) {
            entries.append(.head(id: "place." + place, label: Text(verbatim: place)))
            entries += lists.filter { $0.place == place }.map { list in
                .row(MenuItem(id: list.id, label: Text(verbatim: list.name), checked: tasks.link(of: project)?.id == list.id) {
                    Task { await tasks.choose(list, for: project) }
                })
            }
        }
        return entries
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
