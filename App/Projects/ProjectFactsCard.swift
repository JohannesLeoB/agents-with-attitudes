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
    let cartLine: CartLineResolver
    @State private var drafts: [String: String] = [:]
    @State private var note = ""

    private var factsKey: String {
        if projects.stuck.contains(project.id) { return "projects.facts.stuck" }
        return project.factsStatus == .cloud ? "projects.facts.cloud" : ProjectFailure.factsUnreadable.key
    }

    var body: some View {
        let facts = project.facts
        VStack(alignment: .leading, spacing: 0) {
            if !project.factsLoaded {
                Notice(kind: .warning, title: appearance.text(factsKey)) {
                    TextButton(label: appearance.text("shell.action.retry"), kind: .neutral) { projects.retryFacts(project.id) }
                }
            }
            FieldRow(label: appearance.text("projects.phase")) {
                pill(facts.phase, among: form.form.phases) { value in Task { await projects.change(project.id) { $0.phase = value } } }
            }
            FieldRow(label: appearance.text("projects.kind"), line: false) {
                pill(facts.kind, among: form.form.kinds) { value in Task { await projects.change(project.id) { $0.kind = value } } }
            }
            ForEach(form.form.sections) { section in
                let fields = section.fields.filter { $0.on && $0.builtin?.ownBlock != true }
                if !fields.isEmpty {
                    if projects.editing { editBlock(section, fields) } else { block(section, fields) }
                }
            }
            if projects.editing {
                BlockHead(key: "projects.note")
                FieldRow(label: appearance.text("projects.note"), line: false) {
                    ValueField(text: $note, labelKey: "projects.note") { saveNote() }
                }
            } else if !facts.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                BlockHead(key: "projects.note")
                BlockNote(text: Text(verbatim: facts.note))
            }
            if !facts.cart.isEmpty { cart(facts.cart) }
        }
        .onChange(of: projects.editing, initial: true) { _, on in if on { fill() } }
    }

    @ViewBuilder
    private func editBlock(_ section: ProjectFormSection, _ fields: [ProjectFormField]) -> some View {
        BlockHead(text: section.name.map { Text(verbatim: $0) } ?? appearance.text(section.key))
        ForEach(Array(fields.enumerated()), id: \.element.id) { index, field in
            FieldRow(label: label(field), line: index < fields.count - 1) {
                if editable(field) {
                    ValueField(text: binding(field), labelKey: field.key) { save(field) }
                } else {
                    ValueText(text: Text(verbatim: value(field) ?? ""))
                }
            }
        }
    }

    private func editable(_ field: ProjectFormField) -> Bool {
        switch field.builtin {
        case .title, nil: true
        case .customer: project.lead
        case .number, .supplementTo, .folders, .tasks, .time, .mail, .dates: false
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
        note = project.facts.note
    }

    private func stored(_ field: ProjectFormField) -> String {
        switch field.builtin {
        case .title: project.facts.title
        case .customer: project.facts.customer
        case nil: project.facts.fields[field.id] ?? ""
        case .number, .supplementTo, .folders, .tasks, .time, .mail, .dates: ""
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
                case .number, .supplementTo, .folders, .tasks, .time, .mail, .dates: break
                }
            }
        }
    }

    private func saveNote() {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { await projects.change(project.id) { $0.note = text } }
    }

    @ViewBuilder
    private func block(_ section: ProjectFormSection, _ fields: [ProjectFormField]) -> some View {
        let filled = fields.compactMap { field in value(field).map { (field, $0) } }
        let empty = fields.filter { value($0) == nil }
        BlockHead(text: section.name.map { Text(verbatim: $0) } ?? appearance.text(section.key))
        if !filled.isEmpty {
            DetailGrid(items: filled.map { DetailGridItem(id: $0.0.id, label: label($0.0), value: Text(verbatim: $0.1)) })
        }
        if !empty.isEmpty {
            BlockNote(text: Text(verbatim: appearance.format("projects.fields.empty", empty.map(name).joined(separator: ", "))))
        }
    }

    @ViewBuilder
    private func cart(_ items: [CartItem]) -> some View {
        BlockHead(key: "projects.cart", detail: Text(verbatim: Format.number(items.count)))
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                if let line = cartLine(item, appearance) {
                    LinkLine(glyph: .tag, title: line.title, meta: line.meta, action: line.open)
                } else {
                    LinkLine(glyph: .tag, title: appearance.format("projects.cart.unknown", Format.number(item.quantity), String(item.position)))
                }
            }
        }
        .padding(.horizontal, Raster.markEdge)
    }

    private func pill(_ current: String, among values: [String], set: @escaping (String) -> Void) -> some View {
        let choices = values.contains(current) || current.isEmpty ? values : [current] + values
        return ChoiceButton(label: current.isEmpty ? appearance.text("projects.choose") : Text(verbatim: current)) {
            choices.map { value in
                .row(MenuItem(id: value, label: Text(verbatim: value), checked: value == current) {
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
        case .folders, .tasks, .time, .mail, .dates: text = ""
        case nil: text = project.facts.fields[field.id] ?? ""
        }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }

    private var parent: String {
        let id = project.facts.supplementTo
        guard !id.isEmpty else { return "" }
        guard let parent = projects.project(id) else { return id }
        return ProjectText.parent(parent)
    }
}
