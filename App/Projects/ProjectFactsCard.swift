import Chrome
import Core
import Design
import Project
import Shell
import SwiftUI

struct ProjectFactsCard: View {
    @Environment(\.appearance) private var appearance
    let projects: ProjectsState
    let form: ProjectFormState
    let project: Project

    var body: some View {
        let facts = project.facts
        VStack(alignment: .leading, spacing: 0) {
            CardHero(title: project.title, sub: Text(verbatim: use), mark: Initials.from(project.title))
                .padding(.top, CGFloat(Tokens.Spacing.step8))
            if !project.factsLoaded {
                BlockNote(text: appearance.text(project.factsStatus == .cloud ? "projects.facts.cloud" : ProjectFailure.factsUnreadable.key))
                HStack {
                    Spacer(minLength: 0)
                    TextButton(label: appearance.text("projects.retry"), kind: .neutral) { Task { await projects.reload() } }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            }
            SettingsRow(label: appearance.text("projects.phase")) {
                pill(facts.phase, among: form.form.phases) { value in Task { await projects.change(project.id) { $0.phase = value } } }
            }
            SettingsRow(label: appearance.text("projects.kind"), line: false) {
                pill(facts.kind, among: form.form.kinds) { value in Task { await projects.change(project.id) { $0.kind = value } } }
            }
            ForEach(form.form.sections) { section in
                let fields = section.fields.filter(\.on)
                if !fields.isEmpty { block(section, fields) }
            }
        }
    }

    private var use: String {
        let facts = project.facts
        let first = project.lead ? appearance.string("projects.card.lead") : project.number
        return [first, facts.title.isEmpty ? "" : project.customer].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private func block(_ section: ProjectFormSection, _ fields: [ProjectFormField]) -> some View {
        let filled = fields.compactMap { field in value(field).map { (field, $0) } }
        let empty = fields.filter { value($0) == nil }
        BlockHead(text: section.name.map { Text(verbatim: $0) } ?? appearance.text(section.key))
        if !filled.isEmpty {
            FactGrid(items: filled.map { FactGridItem(id: $0.0.id, label: label($0.0), value: Text(verbatim: $0.1)) })
        }
        if !empty.isEmpty {
            BlockNote(text: Text(verbatim: appearance.format("projects.fields.empty", empty.map(name).joined(separator: ", "))))
        }
    }

    private func pill(_ current: String, among values: [String], set: @escaping (String) -> Void) -> some View {
        let check = appearance.text(SettingsKeys.menuCheck)
        let choices = values.contains(current) || current.isEmpty ? values : [current] + values
        return ChoiceButton(label: current.isEmpty ? appearance.text("projects.choose") : Text(verbatim: current)) {
            choices.map { value in
                .row(MenuItem(id: value, label: Text(verbatim: value), check: value == current ? check : nil) {
                    set(value == current ? "" : value)
                })
            }
        }
    }

    private func label(_ field: ProjectFormField) -> Text {
        field.name.map { Text(verbatim: $0) } ?? appearance.text(field.key)
    }

    private func name(_ field: ProjectFormField) -> String {
        field.name ?? appearance.string(field.key)
    }

    private func value(_ field: ProjectFormField) -> String? {
        let text: String
        switch field.builtin {
        case .number: text = project.number
        case .customer: text = project.customer
        case .title: text = project.facts.title
        case .supplementTo: text = parent
        case .folders: text = folder
        case nil: text = project.facts.fields[field.id] ?? ""
        }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    private var parent: String {
        let id = project.facts.supplementTo
        guard !id.isEmpty else { return "" }
        guard let parent = projects.project(id) else { return id }
        return [parent.title, parent.number].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var folder: String {
        projects.contributions.compactMap { contribution -> String? in
            switch contribution {
            case .folder(let folder): projects.children[folder.root.id]?.filter(\.folder).map(\.name).joined(separator: " · ")
            }
        }.first ?? ""
    }
}
