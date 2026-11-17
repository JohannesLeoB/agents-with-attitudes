import Chrome
import Design
import Project
import Shell
import SwiftUI

struct ProjectGridLane: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let folders: FolderConnectorState
    let reveal: () -> Void
    let openSettings: () -> Void
    @State private var hot: String?

    var body: some View {
        Group {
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
                OverviewGrid(entries: projects.visible.map(entry), size: .small, hot: hot, aim: { hot = $0 })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { folders.reconnect() }
        .task(id: folders.connected) { await projects.reload() }
    }

    private func entry(_ project: Project) -> OverviewEntry {
        OverviewEntry(
            id: project.id, mark: .icon(.folder), title: Text(verbatim: project.id),
            date: Text(verbatim: project.modified.map { $0.formatted(.dateTime.day().month().year().locale(appearance.locale)) } ?? ""),
            unread: false,
            subject: project.customer.isEmpty ? project.name : project.customer,
            preview: project.code,
            current: project.id == projects.selectedID) {
                projects.select(project.id)
                reveal()
            }
    }
}
