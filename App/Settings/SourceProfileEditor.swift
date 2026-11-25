import Chrome
import Core
import Design
import Stash
import SwiftUI

struct SourceProfileEditor: View {
    @Environment(\.appearance) private var appearance
    let shelf: DatasetShelf
    let id: String
    let close: () -> Void
    private let original: SourceMapping?
    @State private var mapping: SourceMapping?
    @State private var failure: String?

    init(shelf: DatasetShelf, id: String, close: @escaping () -> Void) {
        self.shelf = shelf
        self.id = id
        self.close = close
        original = shelf.profile(of: id)
        _mapping = State(initialValue: original)
    }

    private var name: String { shelf.datasets.first { $0.id == id }?.name ?? "" }

    var body: some View {
        DialogSheet(title: Text(verbatim: appearance.format("settings.profile.title", name)),
                    lead: mapping.map { Text(verbatim: Format.join([$0.source, $0.table])) },
                    action: appearance.text("settings.profile.save"), enabled: mapping != original, size: .medium, tall: true,
                    onClose: close, onAction: save) {
            VStack(alignment: .leading, spacing: 0) {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array((mapping?.columns ?? []).enumerated()), id: \.element.id) { index, column in
                            SourceColumnRow(column: column) { assign($0, at: index) }
                        }
                    }
                }
                .frame(maxHeight: .infinity)
                BlockNote(text: appearance.text("settings.profile.note"))
                if let failure { BlockNote(text: Text(verbatim: failure)) }
            }
        }
    }

    private func save() {
        do {
            if let mapping { try shelf.saveProfile(mapping, for: id) }
            close()
        } catch {
            failure = Format.join([appearance.string("stash.profile.unsaved"), appearance.say(Phrase(error))])
        }
    }

    private func assign(_ role: SourceRole, at index: Int) {
        mapping = mapping?.assigning(role, at: index)
    }
}
