import Chrome
import Core
import Design
import Hub
import Project
import Shell
import SwiftUI

enum ProjectFormPart: Equatable {
    case starts
    case phases
    case kinds
    case complete
    case section(String)
}

struct ProjectFormCard: View {
    @Environment(\.appearance) private var appearance
    let form: ProjectFormState
    let part: ProjectFormPart

    var body: some View {
        let current = form.form
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("projects.form.note"))
            switch part {
            case .starts:
                ForEach(ProjectStart.allCases) { start in
                    FieldRow(label: appearance.text(start.key), line: start != ProjectStart.allCases.last) {
                        ToggleSwitch(isOn: Binding(get: { form.form.starts.contains(start) }, set: { form.turn(start, on: $0) }),
                                     labelKey: start.key)
                    }
                }
            case .phases:
                values(current.phases, remove: { form.remove(phase: $0) })
                ProjectFormAddRow(promptKey: "projects.form.newPhase") { form.add(phase: $0) }
            case .kinds:
                values(current.kinds, remove: { form.remove(kind: $0) })
                ProjectFormAddRow(promptKey: "projects.form.newKind") { form.add(kind: $0) }
            case .complete:
                let choices = Self.required(current, appearance: appearance)
                ForEach(choices, id: \.id) { choice in
                    FieldRow(label: Text(verbatim: choice.label), line: choice.id != choices.last?.id) {
                        ToggleSwitch(isOn: Binding(get: { form.form.complete.contains(choice.id) }, set: { form.require(choice.id, on: $0) }),
                                     labelKey: "projects.form.complete")
                    }
                }
            case .section(let id):
                if let section = current.sections.first(where: { $0.id == id }) {
                    ForEach(section.fields) { field in
                        FieldRow(label: field.name.map { Text(verbatim: $0) } ?? appearance.text(field.key)) {
                            HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
                                ToggleSwitch(isOn: Binding(get: { field.on }, set: { form.turn(field: field.id, in: section.id, on: $0) }),
                                             labelKey: "projects.form.field")
                                if field.name != nil {
                                    trash { form.remove(field: field.id, in: section.id) }
                                }
                            }
                        }
                    }
                    ProjectFormAddRow(promptKey: "projects.form.newField") { form.add(field: $0, to: section.id) }
                }
            }
            if form.unreadable {
                Notice(kind: .failure, title: appearance.text(SettingsState.unreadableKey))
            } else if form.failed {
                Notice(kind: .failure, title: appearance.text(SettingsState.notDoneKey))
            }
        }
    }

    @ViewBuilder
    private func values(_ names: [String], remove: @escaping (String) -> Void) -> some View {
        ForEach(names, id: \.self) { name in
            FieldRow(label: Text(verbatim: name)) {
                trash { remove(name) }
            }
        }
    }

    private func trash(_ action: @escaping () -> Void) -> some View {
        RowAction(help: appearance.string("shell.action.remove"), glyph: .trash, action: action)
    }

    static func required(_ form: ProjectForm, appearance: Appearance) -> [(id: String, label: String)] {
        let fields = form.sections.flatMap(\.fields).filter { field in
            field.builtin == nil || field.builtin == .customer || field.builtin == .title
        }
        return [("phase", appearance.string("projects.phase")), ("kind", appearance.string("projects.kind"))]
            + fields.map { ($0.id, $0.name ?? appearance.string($0.key)) }
    }

    static func title(_ section: ProjectFormSection, appearance: Appearance) -> String {
        section.name ?? appearance.string(section.key)
    }

    static func on(_ count: Int, of total: Int, appearance: Appearance) -> String {
        appearance.format("settings.form.on", Format.number(count), Format.number(total))
    }

    static func names(_ fields: [ProjectFormField], appearance: Appearance) -> String {
        fields.filter(\.on).map { $0.name ?? appearance.string($0.key) }.joined(separator: ", ")
    }
}

private struct ProjectFormAddRow: View {
    @Environment(\.appearance) private var appearance
    let promptKey: String
    let add: (String) -> Void
    @State private var text = ""

    var body: some View {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        HStack(spacing: CGFloat(Tokens.Spacing.step8)) {
            InputField(text: $text, placeholder: appearance.text(promptKey), labelKey: promptKey)
            TextButton(label: appearance.text("projects.form.add"), kind: .neutral, size: .compact, disabled: clean.isEmpty) {
                add(clean)
                text = ""
            }
        }
        .padding(.horizontal, Raster.markEdge)
        .padding(.vertical, Raster.contentTop)
    }
}
