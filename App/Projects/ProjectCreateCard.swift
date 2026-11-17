import Chrome
import Design
import Project
import SwiftUI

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
        VStack(alignment: .leading, spacing: 0) {
            appearance.text(start.key)
                .typeStyle(Tokens.TextStyle.title)
                .foregroundStyle(appearance.color(\.ink))
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.top, CGFloat(Tokens.Spacing.step16))
                .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            if start == .supplement {
                SettingsRow(label: appearance.text("projects.new.parent")) {
                    ChoiceButton(label: parentLabel) { parents }
                }
            }
            SettingsRow(label: appearance.text("projects.new.customer")) {
                ValueField(text: $customer, labelKey: "projects.new.customer", prompt: appearance.text("projects.new.customer.prompt"))
            }
            SettingsRow(label: appearance.text("projects.new.title")) {
                ValueField(text: $title, labelKey: "projects.new.title", prompt: appearance.text("projects.new.title.prompt"))
            }
            SettingsRow(label: appearance.text("projects.new.code"), line: false) {
                ValueField(text: $code, labelKey: "projects.new.code", prompt: appearance.text("projects.new.code.prompt"))
            }
            switch proposal {
            case .success(let next):
                BlockHead(key: "projects.new.create")
                SettingsRow(label: appearance.text("projects.new.number")) {
                    SettingsValue(text: next.id.map { Text(verbatim: $0) } ?? appearance.text("projects.new.number.none"))
                }
                SettingsRow(label: appearance.text("projects.new.name")) {
                    SettingsValue(text: Text(verbatim: next.name))
                        .monospaced()
                }
                SettingsRow(label: appearance.text("projects.new.tree"), line: false) {
                    SettingsValue(text: next.folders.isEmpty ? appearance.text("projects.new.tree.none")
                                  : Text(verbatim: next.folders.joined(separator: " · ")))
                }
                BlockNote(text: appearance.text(note))
            case .failure(let failure):
                BlockNotice(kind: .warning, title: appearance.text(failure.key))
            }
            if let failure = projects.failure {
                BlockNotice(kind: .failure, title: appearance.text(failure.key))
            }
            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                Spacer(minLength: 0)
                TextButton(label: appearance.text("projects.new.cancel"), kind: .plain) { projects.endCreating() }
                TextButton(label: appearance.text("projects.new.create"), kind: .accent,
                           disabled: working || !ready || (try? proposal.get()) == nil) { create() }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
            .padding(.top, CGFloat(Tokens.Spacing.step12))
        }
        .onAppear { choose(projects.parentID ?? "") }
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
        working = true
        projects.dismissFailure()
        Task {
            let made = await projects.create(draft)
            working = false
            if made != nil { projects.endCreating() }
        }
    }
}
