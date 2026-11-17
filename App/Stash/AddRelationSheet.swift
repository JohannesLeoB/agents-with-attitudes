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
        VStack(alignment: .leading, spacing: Tokens.Spacing.step12) {
            Text("Beziehung hinzufügen").font(.face(Tokens.TextSize.title, weight: Tokens.Weight.medium)).foregroundStyle(appearance.color(\.ink))
            Text("#\(item.position) \(item.name)").font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary)).lineLimit(1)

            Picker("Typ", selection: $type) {
                ForEach(RelationType.allCases) { Text($0.label).tag($0) }
            }
            Text("„\(item.name)“ \(type.label) …").font(.face(Tokens.TextSize.small)).foregroundStyle(appearance.color(\.inkTertiary))

            ItemPickList(items: allItems, excluded: [item.position], selected: $otherPosition)

            InputField(text: $note, placeholder: appearance.text("stash.field.remark"), labelKey: "stash.field.remark")

            HStack {
                Spacer()
                TextButton(label: appearance.text("text.common.cancel"), kind: .quiet) { dismiss() }.keyboardShortcut(.cancelAction)
                TextButton(label: appearance.text("stash.sheet.add"), kind: .accent) { add() }.keyboardShortcut(.defaultAction).disabled(otherPosition == nil)
            }
        }
        .padding(Tokens.Spacing.step20)
        .frame(width: CGFloat(Tokens.Size.sheetWidth), height: CGFloat(Tokens.Size.sheetHeight))
    }

    private func add() {
        guard let otherPosition else { return }
        context.insert(Relation(positionA: item.position, kind: type, positionB: otherPosition,
                                note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
        context.saveLogged()
        dismiss()
    }
}
