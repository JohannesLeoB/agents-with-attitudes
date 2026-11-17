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
    @State private var drafts: [String: String] = [:]

    var body: some View {
        let facts = project.facts
        VStack(alignment: .leading, spacing: 0) {
            if !project.factsLoaded {
                BlockNote(text: appearance.text(project.factsStatus == .cloud ? "projects.facts.cloud" : ProjectFailure.factsUnreadable.key))
                HStack {
                    Spacer(minLength: 0)
                    TextButton(label: appearance.text("projects.retry"), kind: .neutral) { Task { await projects.reload() } }
                }
                .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
                .padding(.bottom, CGFloat(Tokens.Spacing.step8))
            }
            FieldRow(label: appearance.text("projects.phase")) {
                pill(facts.phase, among: form.form.phases) { value in Task { await projects.change(project.id) { $0.phase = value } } }
            }
            FieldRow(label: appearance.text("projects.kind"), line: false) {
                pill(facts.kind, among: form.form.kinds) { value in Task { await projects.change(project.id) { $0.kind = value } } }
            }
            ForEach(form.form.sections) { section in
                let fields = section.fields.filter { $0.on && $0.builtin != .folders }
                if !fields.isEmpty {
                    if projects.editing { editBlock(section, fields) } else { block(section, fields) }
                }
            }
            if !facts.cart.isEmpty { cart(facts.cart) }
        }
        .onChange(of: projects.editing, initial: true) { _, on in if on { fill() } }
    }

    @ViewBuilder
    private func editBlock(_ section: ProjectFormSection, _ fields: [ProjectFormField]) -> some View {
        SectionHead(text: section.name.map { Text(verbatim: $0) } ?? appearance.text(section.key)).padding(.horizontal, Raster.listInset)
        ForEach(Array(fields.enumerated()), id: \.element.id) { index, field in
            FieldRow(label: label(field), line: index < fields.count - 1) {
                if editable(field) {
                    ValueField(text: binding(field), labelKey: field.key) { save(field) }
                } else {
                    SettingsValue(text: Text(verbatim: value(field) ?? ""))
                }
            }
        }
    }

    private func editable(_ field: ProjectFormField) -> Bool {
        switch field.builtin {
        case .title, nil: true
        case .customer: project.lead
        case .number, .supplementTo, .folders: false
        }
    }

    private func binding(_ field: ProjectFormField) -> Binding<String> {
        Binding(get: { drafts[field.id] ?? "" }, set: { drafts[field.id] = $0 })
    }

    private func fill() {
        var next: [String: String] = [:]
        for section in form.form.sections {
            for field in section.fields where editable(field) {
                next[field.id] = stored(field)
            }
        }
        drafts = next
    }

    private func stored(_ field: ProjectFormField) -> String {
        switch field.builtin {
        case .title: project.facts.title
        case .customer: project.facts.customer
        case nil: project.facts.fields[field.id] ?? ""
        case .number, .supplementTo, .folders: ""
        }
    }

    private func save(_ field: ProjectFormField) {
        let text = (drafts[field.id] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let builtin = field.builtin
        let id = field.id
        Task {
            await projects.change(project.id) { facts in
                switch builtin {
                case .title: facts.title = text
                case .customer: facts.customer = text
                case nil: facts.fields[id] = text.isEmpty ? nil : text
                case .number, .supplementTo, .folders: break
                }
            }
        }
    }

    @ViewBuilder
    private func block(_ section: ProjectFormSection, _ fields: [ProjectFormField]) -> some View {
        let filled = fields.compactMap { field in value(field).map { (field, $0) } }
        let empty = fields.filter { value($0) == nil }
        SectionHead(text: section.name.map { Text(verbatim: $0) } ?? appearance.text(section.key)).padding(.horizontal, Raster.listInset)
        if !filled.isEmpty {
            FactGrid(items: filled.map { FactGridItem(id: $0.0.id, label: label($0.0), value: Text(verbatim: $0.1)) })
        }
        if !empty.isEmpty {
            BlockNote(text: Text(verbatim: appearance.format("projects.fields.empty", empty.map(name).joined(separator: ", "))))
        }
    }

    @ViewBuilder
    private func cart(_ items: [CartItem]) -> some View {
        SectionHead(text: appearance.text("projects.cart"), detail: Text(verbatim: Format.number(items.count)))
            .padding(.horizontal, Raster.listInset)
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                if let line = projects.cartLine(item) {
                    LinkLine(glyph: .tag, title: line.title, meta: line.meta, action: line.open)
                } else {
                    LinkLine(glyph: .tag, title: appearance.format("projects.cart.unknown", Format.number(item.quantity), String(item.position)))
                }
            }
        }
        .padding(.horizontal, Raster.listInset)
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
        case .folders: text = ""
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
}
