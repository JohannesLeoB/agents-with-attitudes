import SwiftUI
import SwiftData

struct AddRelationSheet: View {
    let item: Item
    let allItems: [Item]

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var type: RelationType = .complements
    @State private var otherPosition: Int?
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Tok.Space.step12) {
            Text("Beziehung hinzufügen").font(.alfaTitle).foregroundStyle(Tok.C.ink)
            Text("#\(item.position) \(item.name)").font(.alfaSmall).foregroundStyle(Tok.C.ink3).lineLimit(1)

            Picker("Typ", selection: $type) {
                ForEach(RelationType.allCases) { Text($0.label).tag($0) }
            }
            Text("„\(item.name)“ \(type.label) …").font(.alfaSmall).foregroundStyle(Tok.C.ink3)

            ItemPickList(items: allItems, excluded: [item.position], selected: $otherPosition)

            TextField("Anmerkung (optional)", text: $note).alfaField()

            HStack {
                Spacer()
                Button("Abbrechen") { dismiss() }.buttonStyle(.alfa(.quiet)).keyboardShortcut(.cancelAction)
                Button("Hinzufügen") { add() }.buttonStyle(.alfa(.primary)).keyboardShortcut(.defaultAction).disabled(otherPosition == nil)
            }
        }
        .padding(Tok.Space.step20)
        .frame(width: 480, height: 540)
    }

    private func add() {
        guard let otherPosition else { return }
        context.insert(Relation(positionA: item.position, kind: type, positionB: otherPosition,
                                note: note.trimmingCharacters(in: .whitespacesAndNewlines)))
        context.saveLogged()
        dismiss()
    }
}
