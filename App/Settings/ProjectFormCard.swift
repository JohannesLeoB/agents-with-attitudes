import Chrome
import Design
import Project
import Shell
import SwiftUI

struct ProjectFormCard: View {
    @Environment(\.appearance) private var appearance
    let form: ProjectFormState

    var body: some View {
        let current = form.form
        VStack(spacing: 0) {
            BlockNote(text: appearance.text("projects.form.note"))
            BlockHead(key: "projects.form.order")
            SettingsRow(label: appearance.text("projects.order.sort")) {
                ChoiceButton(label: appearance.text(current.order.sort.key)) {
                    ProjectSort.allCases.map { sort in
                        row(sort.rawValue, sort.key, on: current.order.sort == sort) {
                            form.setOrder(ProjectOrder(sort: sort, group: current.order.group))
                        }
                    }
                }
            }
            SettingsRow(label: appearance.text("projects.order.group"), line: false) {
                ChoiceButton(label: appearance.text(current.order.group.key)) {
                    ProjectGrouping.allCases.map { group in
                        row(group.rawValue, group.key, on: current.order.group == group) {
                            form.setOrder(ProjectOrder(sort: current.order.sort, group: group))
                        }
                    }
                }
            }
            BlockHead(key: "projects.form.starts")
            ForEach(ProjectStart.allCases) { start in
                SettingsRow(label: appearance.text(start.key), line: start != ProjectStart.allCases.last) {
                    ToggleSwitch(isOn: Binding(get: { form.form.starts.contains(start) }, set: { form.turn(start, on: $0) }),
                                 labelKey: start.key)
                }
            }
            BlockHead(key: "projects.form.phases")
            values(current.phases, remove: { form.remove(phase: $0) })
            ProjectFormAddRow(promptKey: "projects.form.newPhase") { form.add(phase: $0) }
            BlockHead(key: "projects.form.kinds")
            values(current.kinds, remove: { form.remove(kind: $0) })
            ProjectFormAddRow(promptKey: "projects.form.newKind") { form.add(kind: $0) }
            BlockHead(key: "projects.form.form")
            ForEach(current.sections) { section in
                BlockHead(text: section.name.map { Text(verbatim: $0) } ?? appearance.text(section.key))
                ForEach(section.fields) { field in
                    SettingsRow(label: field.name.map { Text(verbatim: $0) } ?? appearance.text(field.key)) {
                        ToggleSwitch(isOn: Binding(get: { field.on }, set: { form.turn(field: field.id, in: section.id, on: $0) }),
                                     labelKey: "projects.form.field")
                    }
                }
                ProjectFormAddRow(promptKey: "projects.form.newField") { form.add(field: $0, to: section.id) }
            }
            if form.failed {
                BlockNotice(kind: .failure, title: appearance.text(SettingsKeys.failedUnknown))
            }
            SettingsRow(label: appearance.text("projects.form.preset"), line: false) {
                TextButton(label: appearance.text("projects.form.reset"), kind: .plain, disabled: !form.custom) { form.reset() }
            }
        }
    }

    @ViewBuilder
    private func values(_ names: [String], remove: @escaping (String) -> Void) -> some View {
        ForEach(names, id: \.self) { name in
            SettingsRow(label: Text(verbatim: name)) {
                SymbolButton(help: appearance.string("projects.form.remove"), glyph: .trash, side: Tokens.Spacing.step24, ringed: false,
                             hover: .fill) { remove(name) }
            }
        }
    }

    private func row(_ id: String, _ key: String, on: Bool, action: @escaping () -> Void) -> MenuEntry {
        .row(MenuItem(id: id, label: appearance.text(key), check: on ? appearance.text(SettingsKeys.menuCheck) : nil, action: action))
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
        .padding(.horizontal, CGFloat(Tokens.Spacing.step16))
        .padding(.vertical, CGFloat(Tokens.Spacing.step8))
    }
}
