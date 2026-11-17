import Chrome
import Design
import Project
import Shell
import SwiftUI

enum ProjectCreateCommand: Equatable, Sendable {
    case create
}

struct ProjectCreateCard: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let start: ProjectStart
    @State private var customer = ""
    @State private var title = ""
    @State private var code = ""
    @State private var parent = ""
    @State private var working = false

    private var draft: ProjectDraft {
        ProjectDraft(start: start, customer: customer.trimmingCharacters(in: .whitespacesAndNewlines),
                     title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                     code: code.trimmingCharacters(in: .whitespacesAndNewlines),
                     year: Calendar.current.component(.year, from: Date()), supplementTo: parent)
    }

    private var ready: Bool {
        !draft.customer.isEmpty && (start != .supplement || !parent.isEmpty)
    }

    var body: some View {
        let proposal = projects.proposal(draft)
        let possible = !working && ready && (try? proposal.get()) != nil
        VStack(spacing: 0) {
            ScrollView {
                fields(proposal)
                    .padding(.bottom, CGFloat(Tokens.Spacing.step16))
            }
            .scrollIndicators(.never)
            GeometryReader { proxy in
                foot(possible: possible, width: Double(proxy.size.width))
            }
            .frame(height: Raster.head)
        }
        .onAppear { choose(projects.parentID ?? "") }
    }

    private func foot(possible: Bool, width: Double) -> some View {
        let create = CommandSlot<ProjectCreateCommand>(id: "create", action: .create, cost: ShellValues.commandSendCost, off: !possible,
                                                       accent: true)
        let plan = CommandBarEngine.plan(main: [], tail: [create], fan: [], fold: [], staticMore: false, width: width)
        return CommandFoot(plan: plan, moreHelp: appearance.string("projects.action.more"), glyph: { _ in .check },
                           help: { _ in appearance.string("projects.new.create") }, label: { _ in appearance.text("projects.new.create") },
                           shortcut: { _ in KeyboardShortcut(.return, modifiers: .command) }, perform: { _, _ in self.create() },
                           more: { _, _ in [] }) {
            EmptyView()
        }
    }

    @ViewBuilder
    private func fields(_ proposal: Result<ProjectProposal, ProjectFailure>) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if start == .supplement {
                FieldRow(label: appearance.text("projects.new.parent")) {
                    ChoiceButton(label: parentLabel) { parents }
                }
            }
            FieldRow(label: appearance.text("projects.new.customer")) {
                ValueField(text: $customer, labelKey: "projects.new.customer", prompt: appearance.text("projects.new.customer.prompt"))
            }
            FieldRow(label: appearance.text("projects.new.title")) {
                ValueField(text: $title, labelKey: "projects.new.title", prompt: appearance.text("projects.new.title.prompt"))
            }
            FieldRow(label: appearance.text("projects.new.code"), line: false) {
                ValueField(text: $code, labelKey: "projects.new.code", prompt: appearance.text("projects.new.code.prompt"), fit: .whole)
            }
            switch proposal {
            case .success(let next):
                SectionHead(text: appearance.text("projects.new.create")).padding(.horizontal, Raster.listInset)
                FieldRow(label: appearance.text("projects.new.number")) {
                    SettingsValue(text: next.id.map { Text(verbatim: $0) } ?? appearance.text("projects.new.number.none"))
                }
                FieldRow(label: appearance.text("projects.new.name")) {
                    SettingsValue(text: Text(verbatim: next.name))
                        .monospaced()
                }
                if next.folders.isEmpty {
                    FieldRow(label: appearance.text("projects.new.tree"), line: false) {
                        SettingsValue(text: appearance.text("projects.new.tree.none"))
                    }
                } else {
                    SectionHead(text: appearance.text("projects.new.tree")).padding(.horizontal, Raster.listInset)
                    ForEach(next.folders, id: \.self) { folder in
                        TreeLine(level: 0, glyph: .folder, label: Text(verbatim: folder)) { EmptyView() }
                    }
                    .padding(.horizontal, Raster.listInset)
                }
                BlockNote(text: appearance.text(note))
            case .failure(let failure):
                BlockNotice(kind: .warning, title: appearance.text(failure.key))
            }
            if let failure = projects.failure {
                BlockNotice(kind: .failure, title: appearance.text(failure.key))
            }
        }
    }

    private var note: String {
        switch start {
        case .project: "projects.new.note"
        case .lead: "projects.new.note.lead"
        case .supplement: "projects.new.note.supplement"
        }
    }

    private var parentLabel: Text {
        guard let chosen = projects.project(parent) else { return appearance.text("projects.choose") }
        return Text(verbatim: [chosen.title, chosen.number].filter { !$0.isEmpty }.joined(separator: " · "))
    }

    private var parents: [MenuEntry] {
        let check = appearance.text(SettingsKeys.menuCheck)
        return projects.projects.filter { !$0.lead && !$0.facts.archived }.map { project in
            .row(MenuItem(id: project.id, label: Text(verbatim: project.title), meta: Text(verbatim: project.number),
                          check: project.id == parent ? check : nil) { choose(project.id) })
        }
    }

    private func choose(_ id: String) {
        parent = id
        guard let chosen = projects.project(id) else { return }
        if customer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { customer = chosen.customer }
        if code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { code = chosen.code }
    }

    private func create() {
        guard !working, ready, (try? projects.proposal(draft).get()) != nil else { return }
        working = true
        projects.dismissFailure()
        Task {
            let made = await projects.create(draft)
            working = false
            if made != nil { projects.endCreating() }
        }
    }
}
