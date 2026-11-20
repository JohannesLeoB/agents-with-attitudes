import Chrome
import Design
import Stash
import SwiftData
import SwiftUI

struct AddRelationSheet: View {
    @Environment(\.appearance) private var appearance
    let item: Item
    let allItems: [Item]

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var type: RelationType = .complements
    @State private var otherPosition: Int?
    @State private var note = ""

    var body: some View {
        DialogSheet(title: appearance.text("stash.relation.addTitle"), lead: Text(verbatim: "#\(item.position) \(item.name)"),
                    action: appearance.text("stash.sheet.add"), enabled: otherPosition != nil, tall: true,
                    onClose: { dismiss() }, onAction: add) {
            VStack(alignment: .leading, spacing: CGFloat(Tokens.Spacing.step12)) {
                FieldRow(label: appearance.text("stash.relation.type"), line: false) {
                    ChoiceButton(label: appearance.text(type.key)) {
                        RelationType.allCases.map { option in
                            .row(MenuItem(id: "relation." + option.rawValue, label: appearance.text(option.key),
                                          check: option == type ? appearance.text("lane.check") : nil) { type = option })
                        }
                    }
                }
                Text(verbatim: appearance.format("stash.relation.preview", item.name, appearance.string(type.key)))
                    .designText(\.inkTertiary, size: Tokens.TextSize.small)
                ItemPickList(items: allItems, excluded: [item.position], selected: $otherPosition)
                InputField(text: $note, placeholder: appearance.text("stash.field.remark"), labelKey: "stash.field.remark")
            }
        }
    }

    private func add() {
        guard let otherPosition else { return }
        context.insert(Relation(positionA: item.position, kind: type, positionB: otherPosition,
                                note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
        context.saveLogged()
        dismiss()
    }
}
