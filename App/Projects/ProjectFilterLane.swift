import AppKit
import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectFilterLane: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let folders: FolderConnectorState
    let form: ProjectFormState
    let desk: DeskState
    let reveal: () -> Void
    let openSettings: () -> Void
    @State private var scrolled = false

    var body: some View {
        VStack(spacing: 0) {
            head
            list
            ProjectDeck(projects: projects, folders: folders, form: form, reveal: reveal, openSettings: openSettings)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var head: some View {
        let name = appearance.string("area.projects")
        return LaneHead(scrolled: scrolled, lane: .leading, fold: LaneFold(desk: desk, lane: .leading, name: name)) {
            if let root = folders.root {
                HeaderTitle(text: Text(verbatim: name), help: Text(verbatim: root.path),
                            menuTitle: appearance.text("projects.connector.folder")) { menu(root) }
            } else {
                HeaderTitle(text: Text(verbatim: name))
            }
        }
    }

    private var list: some View {
        @Bindable var projects = projects
        return ScrollView {
            VStack(spacing: 0) {
                ForEach(ProjectCategory.allCases) { category in
                    let selected = projects.category == category && projects.facet == nil
                    let count = projects.count(category)
                    LaneRow(glyph: Self.glyph(category), label: appearance.text(category.key), selected: selected,
                            count: count > 0 ? Format.number(count) : nil,
                            countTone: selected ? \.onInverseSecondary : category == .incomplete ? \.signal : \.inkTertiary) {
                        projects.category = category
                    }
                    .dropSpot(ProjectDragPayload.self, accepts: category == .favorites || category == .archived) { payload, _ in
                        drop(payload, on: category)
                    }
                }
                facets
            }
            .padding(.horizontal, Raster.listInset)
            .padding(.vertical, Raster.contentTop)
        }
        .scrollIndicators(.hidden)
        .scrollEdge($scrolled)
    }

    @ViewBuilder
    private var facets: some View {
        let values = projects.facets(known: projects.order.group == .phase ? form.form.phases : form.form.kinds)
        if !values.isEmpty {
            SectionHead(text: appearance.text(projects.order.group == .phase ? "projects.form.phases" : "projects.form.kinds"))
            ForEach(values, id: \.self) { value in
                let selected = projects.facet == value
                let count = projects.count(facet: value)
                LaneRow(glyph: .tag, label: Text(verbatim: value), selected: selected,
                        count: count > 0 ? Format.number(count) : nil, countTone: selected ? \.onInverseSecondary : \.inkTertiary) {
                    projects.facet = selected ? nil : value
                }
                .dropSpot(ProjectDragPayload.self) { payload, _ in
                    guard payload.isValid else { return }
                    Task { await projects.assign(payload.id, value) }
                }
            }
        }
    }

    private func drop(_ payload: ProjectDragPayload, on category: ProjectCategory) {
        guard payload.isValid else { return }
        switch category {
        case .favorites: Task { await projects.change(payload.id) { $0.favorite = true } }
        case .archived:
            guard projects.project(payload.id)?.facts.archived == false else { return }
            Task { await projects.archive(payload.id) }
        case .active, .leads, .incomplete: break
        }
    }

    private func menu(_ root: URL) -> [MenuEntry] {
        [
            .row(MenuItem(id: "finder", label: appearance.text("projects.file.finder")) { NSWorkspace.shared.open(root) }),
            .row(MenuItem(id: "settings", label: appearance.text("projects.folder.settings")) { openSettings() })
        ]
    }

    static func glyph(_ category: ProjectCategory) -> Icon {
        switch category {
        case .active: .folder
        case .favorites: .flag
        case .leads: .personAdd
        case .incomplete: .alert
        case .archived: .archive
        }
    }
}

struct ProjectDeck: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let folders: FolderConnectorState
    let form: ProjectFormState
    let reveal: () -> Void
    let openSettings: () -> Void
    @State private var chosen: ProjectStart?

    private var starts: [ProjectStart] { form.form.starts }

    private var start: ProjectStart? {
        chosen.flatMap { starts.contains($0) ? $0 : nil } ?? starts.first
    }

    var body: some View {
        if !folders.connected {
            CardDeck(entries: [], help: { _, _ in "" }, pick: { _ in }) { named in
                DeckHead(glyph: .folder, label: appearance.text("projects.connect"), meta: nil, named: named) { openSettings() }
            } glyph: { open in
                StackGlyph(open: open, flap: false)
            }
        } else if let start {
            CardDeck(entries: starts.filter { $0 != start }.map(entry), help: toggleHelp, pick: pick) { named in
                DeckHead(glyph: Self.glyph(start), label: appearance.text(start.key), meta: folders.root?.lastPathComponent, named: named,
                         shortcut: KeyboardShortcut("n", modifiers: .command)) { begin(start) }
            } glyph: { open in
                StackGlyph(open: open, flap: false)
            }
        }
    }

    static func glyph(_ start: ProjectStart) -> Icon {
        switch start {
        case .project: .compose
        case .lead: .personAdd
        case .supplement: .plus
        }
    }

    private func entry(_ start: ProjectStart) -> DeckEntry {
        let name = appearance.string(start.key)
        return DeckEntry(id: start.rawValue, mark: .icon(Self.glyph(start)), name: name, help: name, alert: false, alertHint: "",
                         menuTitle: name)
    }

    private func toggleHelp(_ open: Bool, _ waiting: [DeckEntry]) -> String {
        appearance.string(open ? "projects.deck.hide" : "projects.deck.show")
    }

    private func pick(_ entry: DeckEntry) {
        guard let start = ProjectStart(rawValue: entry.id) else { return }
        chosen = start
        begin(start)
    }

    private func begin(_ start: ProjectStart) {
        projects.start(start, parent: start == .supplement ? projects.selected.flatMap { $0.lead ? nil : $0.id } : nil)
        reveal()
    }
}
